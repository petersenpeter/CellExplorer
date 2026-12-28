function [session,report] = loadSession(source,varargin)
%LOADSESSION Load a session and bring it up to date with BrainSTEM, before processing.
%
%   [session,report] = ce.brainstem.loadSession(basepath,Name,Value)
%   [session,report] = ce.brainstem.loadSession(session,Name,Value)
%
% The BrainSTEM-aware form of loadSession, for the start of a processing run. With
% ce.brainstem.update at the end of the run it keeps a session and BrainSTEM the
% same, without a question and without stopping the processing:
%
%   session = ce.brainstem.loadSession(basepath);
%   % ... processing ...
%   ce.brainstem.update(basepath);
%
% ProcessCellMetrics calls both itself. loadSession, sessionTemplate and the other
% CellExplorer functions never contact BrainSTEM.
%
% From a basepath, the session file is loaded, or the session is built with
% sessionTemplate when the folder has none, as loadSession does. Then:
%
%   A session that has no file yet takes what BrainSTEM holds for a session of its
%   name and is linked to it: only what the new session lacks, and nothing is sent.
%   The session editor does the same when it opens on such a folder.
%
%   A session that is linked to BrainSTEM takes the values that were changed only
%   in BrainSTEM since the last synchronization: notes, date and time, projects,
%   data storages, channel tags, the animal's details, epoch names, and epochs
%   where the session has none. A value that was changed in the session as well,
%   or that was never synchronized, is left as it is and named: it needs a review
%   (BrainSTEM menu, Synchronize with BrainSTEM). What the data files say
%   (recording details, epoch times) is never taken from BrainSTEM.
%
% Nothing is sent to BrainSTEM here. A session that is not linked, a computer
% without the BrainSTEM client or without a saved BrainSTEM login, and a BrainSTEM
% that cannot be reached all give the session as plain loadSession would: no
% browser, no dialog, no error.
%
%   'basename'  name of the session, when it is not the folder's name
%   'isNew'     for a session given as a struct: whether it has no file yet (one
%               that sessionTemplate built), as the caller that loaded or built
%               it knows. Without it, the session is taken for new only when its
%               folder holds no session file (*.session.mat or session.mat)
%   'save'      true (default) to save the session file when values were taken
%               from BrainSTEM. The save keeps a copy of the previous file in
%               revisions_session. A session without a file, and a session given
%               as a struct, is returned and not saved.
%   'api'       handle from ce.brainstem.connect (default: the saved login)
%   'verbose'   true (default) to print one line when something was taken or
%               still differs
%
%   report.status   'off' | 'noClient' | 'notSignedIn' | 'notLinked' | 'notFound' |
%                   'filled' | 'unchanged' | 'updated' | 'differs' | 'missing' |
%                   'failed' | 'paused'
%                   'paused': BrainSTEM could not be reached less than ten minutes
%                   ago and was not tried again
%   report.taken    what was taken from BrainSTEM
%   report.differs  what differs in BrainSTEM and was left for a review. It is also
%                   kept in the session's link, where the windows show it
%                   (ce.brainstem.linkStatus)
%   report.saved    the session file, when it was saved here
%   report.message  one or two sentences for the user
%
% Switched off with ce.brainstem.autoSyncSetting(false).
% See also ce.brainstem.update, ce.brainstem.sync, loadSession.
p = inputParser;
addParameter(p,'basename','',@(x) ischar(x) || (isstring(x) && isscalar(x)));
addParameter(p,'isNew',[],@(x) isempty(x) || (islogical(x) && isscalar(x)));
addParameter(p,'save',true,@(x) islogical(x) && isscalar(x));
addParameter(p,'api',[],@(x) isempty(x) || isstruct(x));
addParameter(p,'verbose',true,@(x) islogical(x) && isscalar(x));
parse(p,varargin{:});
report = struct('status','off','taken',{{}},'differs',{{}},'saved','','message','');
if nargin < 1 || isempty(source), source = pwd; end

% The session, as loadSession gives it. A problem here is the caller's to see.
file = ''; revision = '';
if isstruct(source)
    session = source;
    isNew = p.Results.isNew;
    if isempty(isNew), isNew = ~hasFile(session); end
else
    basepath = char(source); basename = char(p.Results.basename);
    if isempty(basename), basename = basenameFromBasepath(basepath); end
    file = fullfile(basepath,[basename,'.session.mat']);
    isNew = ~isfile(file);
    if isNew
        session = sessionTemplate(basepath,'basename',basename); file = '';
    else
        [session,file,revision] = ce.brainstem.readSessionFile(file);
    end
    session.general.basePath = basepath;
end
loaded = session; contacted = '';

try
    if ~ce.brainstem.autoSyncSetting, return; end
    link = ce.brainstem.linkStatus(session);
    if ~link.linked && ~isNew, report.status = 'notLinked'; return; end
    api = p.Results.api;
    if isempty(api)
        if isempty(which('brainstem.load')) || isempty(which('brainstem.save'))
            report.status = 'noClient'; return
        end
        try
            if link.linked, api = ce.brainstem.connect('url',link.server,'interactive',false);
            else, api = ce.brainstem.connect('interactive',false);
            end
        catch exception
            if ~strcmp(exception.identifier,'ce:brainstem:NotAuthenticated'), rethrow(exception); end
            report.status = 'notSignedIn'; return
        end
    end
    contacted = api.url;
    if serverPause(api.url) > 0
        report.status = 'paused';
        report.message = sprintf(['The session was not compared with BrainSTEM: %s could not be reached a moment ago. ', ...
            'It is tried again in a few minutes.'],api.url);
    elseif ~link.linked
        [session,filled] = ce.brainstem.fillNewSession(session,'defaults',placeholders(session),'api',api,'verbose',false);
        report.status = filled.status; report.taken = filled.filled; report.differs = filled.differs;
        report.message = filled.message;
    else
        % The cheap question first: has BrainSTEM changed anything since the last
        % synchronization? Only then are the two compared in full.
        status = ce.brainstem.remoteStatus(session,'api',api,'verbose',false,'maxAge',0);
        if any(strcmp(status.state,{'unchanged','missing','failed'}))
            report.status = status.state; report.message = status.message;
        else
            [session,report] = takeChanges(session,api,report);
        end
    end
    if p.Results.save && ~isempty(revision) && ~isequaln(session,loaded)
        receipt = ce.brainstem.saveSessionFile(session,file,revision);
        report.saved = receipt.file; report.message = [report.message,' The session file was saved.'];
    end
    if p.Results.verbose && ~isempty(report.message), fprintf('%s\n',report.message); end
catch exception
    % Loading a session never fails because of BrainSTEM: it is returned as loaded.
    serverPause(contacted,exception);
    session = loaded;
    reason = strtrim(strsplit(exception.message,newline));
    report.status = 'failed'; report.taken = {}; report.differs = {}; report.saved = '';
    report.message = sprintf('The session was not brought up to date with BrainSTEM: %s',strjoin(reason(1:min(2,end)),' '));
    if p.Results.verbose, fprintf('%s\n',report.message); end
end
end

function [session,report] = takeChanges(session,api,report)
% What changed only in BrainSTEM since the last synchronization is taken. What
% changed on both sides, and what was never synchronized, is named and left.
readOnly = api; readOnly.save = @refuse;
plan = ce.brainstem.planSync(session,'api',readOnly,'direction','both');
serverPause(api.url,[]);
states = {plan.items.state}; isEpoch = strncmp({plan.items.key},'epoch:',6);
take = ismember(states,{'remoteChanged','remoteOnly'}) & strcmp({plan.items.action},'pull') ...
    & ~(isEpoch & strcmp(states,'remoteOnly') & ~isempty(plan.local.epochs));
[take,unfit] = fittingPulls(session,plan.items,take);
for index = find(~take & ~strcmp({plan.items.action},'none')), plan.items(index).action = 'skip'; end
% Left on BrainSTEM's side. What the session file owns is the update's to send, and
% is not a difference to take here.
left = ~take & ismember(states,{'remoteChanged','remoteOnly','conflict'}) & ~strcmp({plan.items.owner},'local');
for index = find(take), report.taken{end+1} = lower(plan.items(index).label); end
for index = find(left)
    label = lower(plan.items(index).label);
    if ~isempty(unfit{index}), label = sprintf('%s (does not fit this session: %s)',label,unfit{index}); end
    report.differs{end+1} = label;
end
if any(take) || ~any(left)
    since = textValue(storedLink(session),'updated_at');
    result = ce.brainstem.applyPlan(session,plan,'api',readOnly,'reviewed',false);
    session = result.session;
    % While something of BrainSTEM's still waits for a review, the time of the last
    % synchronization stays: the next load compares in full again.
    if any(left), session.general.brainstem.updated_at = since; end
end
% Kept in the link, where the windows show it (ce.brainstem.linkStatus)
session = reviewNote(session,[],{plan.items(left).label});
name = plan.local.session.name;
report.status = 'unchanged';
if any(left), report.status = 'differs'; end
if any(take), report.status = 'updated'; end
parts = {};
if any(take), parts{end+1} = sprintf('Taken from BrainSTEM, where only BrainSTEM had changed: %s.',strjoin(report.taken,', ')); end
if any(left)
    parts{end+1} = sprintf(['Different in BrainSTEM and left as it is: %s. Review with Synchronize with BrainSTEM ', ...
        'in a BrainSTEM menu.'],strjoin(report.differs,', '));
end
if ~isempty(parts), report.message = sprintf('Session "%s". %s',name,strjoin(parts,' ')); end
end

function defaults = placeholders(session)
% What sessionTemplate made up for a session without a file: an animal name guessed
% from the folder above the session's, and one epoch for the whole recording.
defaults = {};
general = part(session,'general'); folder = textValue(general,'basePath');
if ~isempty(folder)
    folder = regexprep(folder,'[\\/]+$','');
    [~,above] = fileparts(fileparts(folder));
    if ~isempty(above) && strcmp(textValue(part(session,'animal'),'name'),above), defaults{end+1} = 'animal.name'; end
end
if isfield(session,'epochs') && iscell(session.epochs) && isscalar(session.epochs) && isstruct(session.epochs{1}) ...
        && isscalar(session.epochs{1}) && strcmp(textValue(session.epochs{1},'name'),textValue(general,'name')) ...
        && isequal(numberValue(session.epochs{1},'startTime'),0) && isempty(numberValue(session.epochs{1},'stopTime'))
    defaults{end+1} = 'epochs';
end
end

function tf = hasFile(session)
% Whether the session's folder holds a session file: any *.session.mat, since the
% file need not carry the session's name (a folder renamed after the file was made
% keeps the old general.name), or the older session.mat.
general = part(session,'general');
folder = textValue(general,'basePath'); name = textValue(general,'name');
% Without a folder there is no telling: the session is then not taken for new.
tf = isempty(folder) || isempty(name) || ~isempty(dir(fullfile(folder,'*.session.mat'))) ...
    || isfile(fullfile(folder,'session.mat'));
end

function value = part(session,name)
value = struct;
if isstruct(session) && isscalar(session) && isfield(session,name) && isstruct(session.(name)) && isscalar(session.(name))
    value = session.(name);
end
end

function output = refuse(varargin) %#ok<STOUT>
error('ce:brainstem:ReadOnly','Loading a session takes from BrainSTEM. Nothing is sent.');
end
