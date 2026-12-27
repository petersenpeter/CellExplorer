function [session,report] = autoSync(session,varargin)
%AUTOSYNC Send what changed in a linked session to BrainSTEM, without questions.
%
%   [session,report] = ce.brainstem.autoSync(session,Name,Value)
%
% The work behind ce.brainstem.update, which the processing pipeline, the session
% editor and NeuroScope2 call. It acts only on a session that is already linked to
% BrainSTEM (session.general.brainstem) and only with a login saved on this
% computer. It never opens a browser or a dialog, never creates or deletes a
% BrainSTEM record, never copies a value from BrainSTEM to the session, and never
% raises an error: a problem is one warning (ce:brainstem:AutoSync).
%
% Sent:
%   what the session file owns: the unit count, the recording details and the
%   times of epochs BrainSTEM already has
%   every value that was changed only in the session since the last
%   synchronization: notes, date and time, channel tags, epoch names
%
% Left to a reviewed synchronization: whatever both sides changed, whatever would
% create a record (a new epoch, a data storage link), and a value that differs
% from BrainSTEM's and has never been synchronized. Those are named in the report
% and kept in the session's link, where ce.brainstem.linkStatus reads them.
% An epoch that was renamed in BrainSTEM keeps that name: only its times are sent,
% and ce.brainstem.loadSession takes the name the next time the session is loaded.
%
%   'nUnits'   number of single units kept after spike sorting and curation; sent
%              to the BrainSTEM standard field nUnits of the recording
%   'api'      handle from ce.brainstem.connect (default: the saved login
%              for the server the session is linked to)
%   'verbose'  true (default) to print one line when something was sent
%
% session is returned with the updated link block. It is not saved here: the
% caller saves it where it saves the session anyway.
%
%   report.status   'off' | 'notLinked' | 'noClient' | 'notSignedIn' | 'inSync' |
%                   'sent' | 'needsReview' | 'failed' | 'paused'
%                   'paused': BrainSTEM could not be reached less than ten minutes
%                   ago and was not tried again
%   report.written  descriptions of the BrainSTEM writes
%   report.waiting  labels of what was left to a reviewed synchronization
%   report.message  one sentence for the user
%
% Switch it off or on for this computer with ce.brainstem.autoSyncSetting(false).
% See also ce.brainstem.update, ce.brainstem.sync, ce.brainstem.autoSyncSetting.
report = struct('status','off','written',{{}},'waiting',{{}},'message','');
contacted = ''; given = session;
try
    p = inputParser;
    addParameter(p,'nUnits',[],@(x) isempty(x) || (isnumeric(x) && isscalar(x)));
    addParameter(p,'api',[],@(x) isempty(x) || isstruct(x));
    addParameter(p,'verbose',true,@(x) islogical(x) && isscalar(x));
    parse(p,varargin{:});
    api = p.Results.api;
    if ~ce.brainstem.autoSyncSetting, return; end
    status = ce.brainstem.linkStatus(session);
    if ~status.linked, report.status = 'notLinked'; return; end
    if isempty(api)
        if isempty(which('brainstem.load')) || isempty(which('brainstem.save'))
            report.status = 'noClient'; return
        end
        try
            api = ce.brainstem.connect('url',status.server,'interactive',false);
        catch exception
            if ~strcmp(exception.identifier,'ce:brainstem:NotAuthenticated'), rethrow(exception); end
            report.status = 'notSignedIn';
            report.message = sprintf(['BrainSTEM was not updated: this session is linked to %s and you are not signed in ', ...
                'there on this computer. Sign in from a BrainSTEM menu.'],status.server);
            if p.Results.verbose, fprintf('%s\n',report.message); end
            return
        end
    end
    % A server that could not be reached is not tried again for ten minutes: a
    % processing run does not wait for it at every step.
    contacted = api.url;
    if serverPause(api.url) > 0
        report.status = 'paused';
        report.message = sprintf(['BrainSTEM was not updated: %s could not be reached a moment ago. Nothing is lost: ', ...
            'the next update sends what differs then.'],api.url);
        if p.Results.verbose, fprintf('%s\n',report.message); end
        return
    end
    options = {};
    if ~isempty(p.Results.nUnits), options = {'nUnits',double(p.Results.nUnits)}; end
    % Both ways, to tell what changed only in the session.
    plan = ce.brainstem.planSync(session,'api',api,'direction','both',options{:});
    serverPause(api.url,[]);

    % Only on records BrainSTEM already has.
    left = {}; renamed = struct('key',{},'local',{},'remote',{}); bothRenamed = {};
    units = plan.items(strcmp({plan.items.key},'ephys.nUnits'));
    if ~isempty(units) && strcmp(units.action,'skip') && strcmp(units.forbidden,'push') && ~strcmp(units.state,'same')
        left{end+1} = units.rule;
    end
    for index = 1:numel(plan.items)
        entry = plan.items(index);
        % What the session file measures is sent also where BrainSTEM holds another
        % value; anything else only when it changed here alone.
        measured = strcmp(entry.owner,'local') && ~strcmp(entry.forbidden,'push');
        send = (strcmp(entry.action,'push') || (measured && ~isempty(entry.local) && ~any(strcmp(entry.state,{'same','remoteDeleted'})))) ...
            && ~strcmp(entry.key,'session.datastorage') && ~strncmp(entry.key,'epoch:local:',12);
        % A value that differs from BrainSTEM's and was never synchronized is not
        % overwritten unseen: the session may hold a default where BrainSTEM holds
        % the real value (a new session that was filled from BrainSTEM, built without
        % the recording's metadata files). Once reviewed, it is kept current from here.
        if send && strcmp(entry.state,'conflict') && ~any(strcmp({plan.link.base.key},entry.key)), send = false; end
        if send && strncmp(entry.key,'ephys.',6) && isempty(plan.remote.acquisition)
            send = false;
            left{end+1} = 'BrainSTEM has no extracellular recording for this session yet. Synchronize once from a BrainSTEM menu.'; %#ok<AGROW>
        end
        % The times of an epoch are the session file's, its name is not: a name that
        % BrainSTEM changed since the last synchronization is not written over. The
        % epoch is sent under BrainSTEM's name, and the names kept at the last
        % synchronization stay (below), so that the rename still reads as a change.
        if send && strncmp(entry.key,'epoch:',6) && ~isempty(entry.remote)
            previous = plan.link.base(strcmp({plan.link.base.key},entry.key));
            if ~isempty(previous) && isstruct(previous(1).local) && isstruct(previous(1).remote) ...
                    && ~strcmp(entry.remote.name,previous(1).remote.name) && ~strcmp(entry.local.name,entry.remote.name)
                renamed(end+1) = struct('key',entry.key,'local',previous(1).local.name,'remote',previous(1).remote.name); %#ok<AGROW>
                if ~strcmp(entry.local.name,previous(1).local.name), bothRenamed{end+1} = entry.label; end %#ok<AGROW>
                plan.items(index).local.name = entry.remote.name;
            end
        end
        % Nothing is ever taken from BrainSTEM here, and nothing merged.
        if send, plan.items(index).action = 'push';
        elseif ~strcmp(entry.action,'none'), plan.items(index).action = 'skip';
        end
    end
    % What differs in the session and is not sent is named, and kept in the link,
    % so that an edit is never silently left behind.
    % An epoch that was renamed on both sides is sent with its times only.
    waiting = unique([reviewWaiting(plan.items),bothRenamed],'stable');
    report.waiting = waiting;
    review = '';
    if ~isempty(waiting)
        shown = waiting(1:min(3,end)); more = '';
        if numel(waiting) > 3, more = sprintf(' and %d more',numel(waiting)-3); end
        review = sprintf('Not sent, because they need a review (BrainSTEM menu, Synchronize with BrainSTEM): %s%s.',strjoin(shown,', '),more);
    end
    if ~any(strcmp({plan.items.action},'push'))
        session = reviewNote(session,waiting,[]);
        report.status = 'inSync';
        if ~isempty(left) || ~isempty(review)
            report.status = 'needsReview';
            parts = [{'BrainSTEM was not updated.'},left(1:min(1,end)),{review}];
            report.message = strjoin(parts(~cellfun(@isempty,parts)),' ');
            if p.Results.verbose, fprintf('%s\n',report.message); end
        end
        return
    end
    [missing,creates] = ce.brainstem.requirements(plan);
    if ~isempty(missing) || ~isempty(creates)
        session = reviewNote(session,waiting,[]);
        report.status = 'needsReview';
        report.message = 'BrainSTEM was not updated: records would have to be created. Synchronize once from a BrainSTEM menu.';
        if p.Results.verbose, fprintf('%s\n',report.message); end
        return
    end
    % What BrainSTEM changed before this update has not been reviewed by anyone.
    % The time kept at the last synchronization then stays, so that loading the
    % session still says that BrainSTEM has changes (ce.brainstem.remoteStatus).
    since = textValue(storedLink(session),'updated_at');
    [~,latest] = latestUpdate([{plan.remote.session,plan.remote.subject,plan.remote.acquisition},reshape(plan.remote.epochs,1,[])]);
    unseen = latest > instantOf(since);
    result = ce.brainstem.applyPlan(session,plan,'api',api,'reviewed',false);
    report.written = result.written;
    if result.changed
        session = result.session;
        if unseen, session.general.brainstem.updated_at = since; end
        for index = 1:numel(renamed)
            kept = find(strcmp({session.general.brainstem.base.key},renamed(index).key),1);
            if isempty(kept), continue; end
            session.general.brainstem.base(kept).local.name = renamed(index).local;
            session.general.brainstem.base(kept).remote.name = renamed(index).remote;
        end
    end
    session = reviewNote(session,waiting,[]);
    unsent = [left(contains(left,'nUnits')),result.notes(contains(result.notes,'number of units was not sent'))];
    if isempty(result.written)
        report.status = 'needsReview';
        report.message = 'BrainSTEM was not updated.';
    else
        report.status = 'sent';
        report.message = sprintf('BrainSTEM updated for session "%s": %s.',plan.local.session.name,lower(strjoin(result.written,'; ')));
    end
    if ~isempty(unsent), report.message = [report.message,' ',unsent{1}]; end
    if ~isempty(review), report.message = [report.message,' ',review]; end
    if p.Results.verbose, fprintf('%s\n',report.message); end
catch exception
    serverPause(contacted,exception);
    session = given;
    report.status = 'failed'; report.waiting = {};
    report.message = sprintf('BrainSTEM was not updated: %s',exception.message);
    warning('ce:brainstem:AutoSync','%s',report.message);
end
end
