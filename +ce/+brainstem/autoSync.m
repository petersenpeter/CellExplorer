function [session,report] = autoSync(session,varargin)
%AUTOSYNC Send what a processing step measured to BrainSTEM, without questions.
%
%   [session,report] = ce.brainstem.autoSync(session,Name,Value)
%
% For the processing pipeline (loadSpikes, ProcessCellMetrics). It acts only on a
% session that is already linked to BrainSTEM (session.general.brainstem, written
% by a synchronization from a BrainSTEM menu or ce.brainstem.sync)
% and only with a login saved on this computer. It never opens a browser or a
% dialog, never creates or deletes a BrainSTEM record, never copies a value from
% BrainSTEM to the session, and never raises an error: a problem is one warning
% (ce:brainstem:AutoSync) and the pipeline goes on.
%
%   'nUnits'   number of single units kept after spike sorting and curation; sent
%              to the BrainSTEM standard field nUnits of the recording
%   'scope'    'recording' (default): the unit count, the recording details and the
%              times of epochs BrainSTEM already has, which the session file owns.
%              'units': the unit count only.
%   'api'      handle from ce.brainstem.connect (default: the saved login
%              for the server the session is linked to)
%   'verbose'  true (default) to print one line when something was sent
%
% Values edited on both sides (notes, date, channel tags, epoch names, data
% storages) are left to a reviewed synchronization.
%
% session is returned with the updated link block when something was sent. It is
% not saved here: the caller saves it where it saves the session anyway.
%
%   report.status   'off' | 'notLinked' | 'noClient' | 'notSignedIn' | 'inSync' |
%                   'sent' | 'needsReview' | 'failed'
%   report.written  descriptions of the BrainSTEM writes
%   report.message  one sentence for the user
%
% Switch it off or on for this computer with
%   ce.brainstem.autoSyncSetting(false)
% See also ce.brainstem.sync, ce.brainstem.autoSyncSetting.
report = struct('status','off','written',{{}},'message','');
try
    p = inputParser;
    addParameter(p,'nUnits',[],@(x) isempty(x) || (isnumeric(x) && isscalar(x)));
    addParameter(p,'scope','recording',@(x) any(strcmp(x,{'recording','units'})));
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
    options = {};
    if ~isempty(p.Results.nUnits), options = {'nUnits',double(p.Results.nUnits)}; end
    plan = ce.brainstem.planSync(session,'api',api,'direction','push',options{:});

    % Only what the session file owns, and only on records BrainSTEM already has.
    left = {};
    units = plan.items(strcmp({plan.items.key},'ephys.nUnits'));
    if ~isempty(units) && strcmp(units.action,'skip') && strcmp(units.forbidden,'push') && ~strcmp(units.state,'same')
        left{end+1} = units.rule;
    end
    for index = 1:numel(plan.items)
        entry = plan.items(index);
        if ~strcmp(entry.action,'push')
            % Nothing but measured values is ever sent or taken here.
            if ~any(strcmp(entry.action,{'none','skip'})), plan.items(index).action = 'skip'; end
            continue
        end
        measured = strcmp(entry.owner,'local') && ~strncmp(entry.key,'epoch:local:',12);
        if strcmp(p.Results.scope,'units'), measured = strcmp(entry.key,'ephys.nUnits'); end
        if strncmp(entry.key,'ephys.',6) && isempty(plan.remote.acquisition)
            measured = false;
            left{end+1} = 'BrainSTEM has no extracellular recording for this session yet. Synchronize once from a BrainSTEM menu.'; %#ok<AGROW>
        end
        if ~measured, plan.items(index).action = 'skip'; end
    end
    if ~any(strcmp({plan.items.action},'push'))
        report.status = 'inSync';
        if ~isempty(left)
            report.status = 'needsReview';
            report.message = ['BrainSTEM was not updated. ',left{1}];
            if p.Results.verbose, fprintf('%s\n',report.message); end
        end
        return
    end
    [missing,creates] = ce.brainstem.requirements(plan);
    if ~isempty(missing) || ~isempty(creates)
        report.status = 'needsReview';
        report.message = 'BrainSTEM was not updated: records would have to be created. Synchronize once from a BrainSTEM menu.';
        if p.Results.verbose, fprintf('%s\n',report.message); end
        return
    end
    result = ce.brainstem.applyPlan(session,plan,'api',api);
    report.written = result.written;
    if result.changed, session = result.session; end
    unsent = [left(contains(left,'nUnits')),result.notes(contains(result.notes,'number of units was not sent'))];
    if isempty(result.written)
        report.status = 'needsReview';
        report.message = 'BrainSTEM was not updated.';
    else
        report.status = 'sent';
        report.message = sprintf('BrainSTEM updated for session "%s": %s.',plan.local.session.name,lower(strjoin(result.written,'; ')));
    end
    if ~isempty(unsent), report.message = [report.message,' ',unsent{1}]; end
    if p.Results.verbose, fprintf('%s\n',report.message); end
catch exception
    report.status = 'failed';
    report.message = sprintf('BrainSTEM was not updated: %s',exception.message);
    warning('ce:brainstem:AutoSync','%s',report.message);
end
end
