function [session,report] = fillNewSession(session,varargin)
%FILLNEWSESSION Fill a session that has no file yet from the BrainSTEM session of its name.
%
%   [session,report] = ce.brainstem.fillNewSession(session,Name,Value)
%
% For ce.brainstem.loadSession, which calls it for a session that has no file yet
% (one that sessionTemplate built). BrainSTEM is looked up by the session's name, as its name
% in data storage first and then as its name. When exactly one session is found,
% the values the new session does not have are taken from it: the animal (sex,
% species, strain, genetic line, birth date), the projects, the date and time, the
% notes, the data storages, the channel tags and the epochs. The session is then
% linked to that BrainSTEM session, as after a synchronization, so the automatic
% updates of the pipeline apply to it from then on (see ce.brainstem.autoSync).
%
% Nothing is replaced. A value the session already has, from the data files or
% their metadata, stays; where it differs from BrainSTEM's, the difference is left
% to a reviewed synchronization (BrainSTEM menu, Synchronize with BrainSTEM).
% What the data files say (recording details, epoch times) is never taken from
% BrainSTEM, and epochs are taken only when the session has none of its own.
% Nothing is sent to BrainSTEM. The login saved on this computer is used; no
% browser or dialog is opened, and no error is raised: the session is returned as
% it was when BrainSTEM cannot be read.
%
%   'defaults'  parts of the session that hold only a template's placeholder, which
%               BrainSTEM's values take the place of: 'animal.name' (a name guessed
%               from the folder) and 'epochs' (one epoch made up for the whole
%               recording)
%   'api'       handle from ce.brainstem.connect (default: the saved login)
%   'verbose'   true (default) to print one line when a session was found, or
%               when BrainSTEM could not be read
%
%   report.status   'off' | 'linked' | 'noClient' | 'notSignedIn' | 'notFound' |
%                   'filled' | 'failed'
%                   'linked': the session is linked already, so it is not new
%   report.filled   what was taken from BrainSTEM
%   report.differs  what differs from BrainSTEM and was left as it is
%   report.message  one or two sentences for the user
%
% Switched off together with the automatic updates: ce.brainstem.autoSyncSetting(false).
% See also ce.brainstem.sync, ce.brainstem.autoSync.
report = struct('status','off','filled',{{}},'differs',{{}},'message','');
verbose = true; contacted = '';
try
    p = inputParser;
    addParameter(p,'defaults',{},@(x) iscellstr(x) && all(ismember(x,{'animal.name','epochs'}))); %#ok<ISCLSTR>
    addParameter(p,'api',[],@(x) isempty(x) || isstruct(x));
    addParameter(p,'verbose',true,@(x) islogical(x) && isscalar(x));
    parse(p,varargin{:});
    api = p.Results.api; defaults = p.Results.defaults; verbose = p.Results.verbose;
    if ~ce.brainstem.autoSyncSetting, return; end
    status = ce.brainstem.linkStatus(session);
    if status.linked, report.status = 'linked'; return; end
    if isempty(api)
        if isempty(which('brainstem.load')) || isempty(which('brainstem.save'))
            report.status = 'noClient'; return
        end
        try
            api = ce.brainstem.connect('interactive',false);
        catch exception
            if ~strcmp(exception.identifier,'ce:brainstem:NotAuthenticated'), rethrow(exception); end
            report.status = 'notSignedIn'; return
        end
    end
    api.save = @refuse;   % nothing is sent from here, whatever the plan says
    contacted = api.url;
    if serverPause(api.url) > 0
        report.status = 'failed';
        report.message = sprintf('The session was not filled from BrainSTEM: %s could not be reached a moment ago.',api.url);
        return
    end

    % A placeholder epoch is not the session's own: BrainSTEM's epochs replace it.
    draft = session;
    if any(strcmp(defaults,'epochs')) && isfield(draft,'epochs'), draft.epochs = {}; end
    plan = ce.brainstem.planSync(draft,'api',api,'direction','pull');
    serverPause(api.url,[]);
    if isempty(plan.remote.session), report.status = 'notFound'; return; end

    % Only what the session lacks is taken. Everything else is left as it is.
    isEpoch = strncmp({plan.items.key},'epoch:',6);
    take = strcmp({plan.items.state},'remoteOnly') & strcmp({plan.items.action},'pull') ...
        & ~(isEpoch & ~isempty(plan.local.epochs));
    for index = find(~take & ~strcmp({plan.items.action},'none')), plan.items(index).action = 'skip'; end
    % A value that does not fit this session is left out with the reason, and the
    % rest is still taken: a channel tag on a channel the recording does not have.
    [take,unfit] = fittingPulls(draft,plan.items,take);
    for index = find(~take & strcmp({plan.items.action},'pull')), plan.items(index).action = 'skip'; end
    epochs = 0; waiting = {};
    for index = 1:numel(plan.items)
        entry = plan.items(index);
        if take(index)
            if isEpoch(index), epochs = epochs + 1; else, report.filled{end+1} = lower(entry.label); end
        elseif ~isempty(unfit{index})
            report.differs{end+1} = sprintf('%s (does not fit this session: %s)',lower(entry.label),unfit{index});
            waiting{end+1} = entry.label; %#ok<AGROW>
        elseif strcmp(entry.state,'conflict') || (isEpoch(index) && strcmp(entry.state,'remoteOnly'))
            report.differs{end+1} = lower(entry.label);
            waiting{end+1} = entry.label; %#ok<AGROW>
        end
    end
    if epochs == 1, report.filled{end+1} = '1 epoch'; elseif epochs > 1, report.filled{end+1} = sprintf('%d epochs',epochs); end
    result = ce.brainstem.applyPlan(draft,plan,'api',api,'reviewed',false);
    filled = reviewNote(result.session,[],unique(waiting,'stable'));
    if isfield(session,'epochs') && (~isfield(filled,'epochs') || isempty(filled.epochs)), filled.epochs = session.epochs; end
    % The animal's name: BrainSTEM's, where the session only has a guess.
    name = textValue(plan.remote.subject,'name');
    if any(strcmp(defaults,'animal.name')) && ~isempty(name) && ~strcmp(name,plan.local.subject.name)
        filled.animal.name = name; report.filled = [{'animal name'},report.filled];
    end
    session = filled;
    report.status = 'filled';
    report.message = sprintf('Session "%s" was found in BrainSTEM and is linked to it.',plan.local.session.name);
    if ~isempty(report.filled)
        report.message = sprintf('%s Taken from BrainSTEM: %s.',report.message,strjoin(report.filled,', '));
    end
    if ~isempty(report.differs)
        report.message = sprintf(['%s Different in BrainSTEM and left as it is: %s. Review with Synchronize with ', ...
            'BrainSTEM in a BrainSTEM menu.'],report.message,strjoin(report.differs,', '));
    end
    if verbose, fprintf('%s\n',report.message); end
catch exception
    % Building a session never fails because of BrainSTEM.
    serverPause(contacted,exception);
    report.status = 'failed'; report.filled = {}; report.differs = {};
    reason = strtrim(strsplit(exception.message,newline));
    report.message = sprintf('The session was not filled from BrainSTEM: %s',strjoin(reason(1:min(2,end)),' '));
    if verbose, fprintf('%s\n',report.message); end
end
end

function output = refuse(varargin) %#ok<STOUT>
error('ce:brainstem:ReadOnly','A new session is filled from BrainSTEM. Nothing is sent.');
end
