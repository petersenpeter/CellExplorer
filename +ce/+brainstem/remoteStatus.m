function status = remoteStatus(session,varargin)
%REMOTESTATUS Whether BrainSTEM changed since a session was last synchronized. Writes nothing.
%
%   status = ce.brainstem.remoteStatus(session,Name,Value)
%
% For ce.brainstem.loadSession, which asks it before it compares a linked session
% with BrainSTEM in full. It acts only on a session that is linked to BrainSTEM and
% only with a login saved on this computer. It never opens a browser or a dialog
% and never raises an error.
%
% It reads the linked session, its animal, its extracellular recording and its
% epochs (four requests) and compares the time BrainSTEM last changed any of them
% with the time kept at the last synchronization (session.general.brainstem.updated_at).
% Values are not compared: a change to a field that is not synchronized counts as
% well. A synchronization from a BrainSTEM menu shows what differs and settles it.
%
%   'api'      handle from ce.brainstem.connect (default: the saved login for the
%              server the session is linked to)
%   'verbose'  true (default) to print one line when BrainSTEM has changes, or when
%              the linked session is not found
%   'maxAge'   minutes during which the same session is not asked about again in
%              this MATLAB session (default 10). 0 always asks.
%
%   status.state    'off' | 'notLinked' | 'noClient' | 'notSignedIn' | 'unknown' |
%                   'unchanged' | 'changed' | 'missing' | 'failed'
%                   'unknown': the link holds no time yet, or belongs to another
%                   server. The next synchronization stores the time.
%   status.changed  what changed: 'session', 'animal', 'recording', 'epochs'
%   status.since    the time kept at the last synchronization, as BrainSTEM wrote it
%   status.message  one sentence for the user
%   status.asked    true when BrainSTEM was asked in this call
%
% Switched off together with the automatic updates: ce.brainstem.autoSyncSetting(false).
% See also ce.brainstem.linkStatus, ce.brainstem.autoSync.
persistent answers
status = struct('state','off','changed',{{}},'since','','message','','asked',false);
contacted = '';
try
    p = inputParser;
    addParameter(p,'api',[],@(x) isempty(x) || isstruct(x));
    addParameter(p,'verbose',true,@(x) islogical(x) && isscalar(x));
    addParameter(p,'maxAge',10,@(x) isnumeric(x) && isscalar(x) && x >= 0);
    parse(p,varargin{:});
    api = p.Results.api;
    if ~ce.brainstem.autoSyncSetting, return; end
    [stored,server] = storedLink(session);
    id = textValue(stored,'session_id');
    if isempty(id), status.state = 'notLinked'; return; end
    status.state = 'unknown';
    status.since = textValue(stored,'updated_at');
    known = instantOf(status.since);
    if isnan(known), return; end
    if ~isempty(api) && ~strcmp(api.url,server), return; end

    % The same answer is not asked for twice within maxAge. A synchronization
    % changes the kept time, and with it the key.
    key = [server,id,'|',status.since];
    if isempty(answers), answers = containers.Map('KeyType','char','ValueType','any'); end
    if answers.isKey(key)
        kept = answers(key);
        if (now - kept.at)*24*60 < p.Results.maxAge, status = kept.status; status.asked = false; return; end
    end
    if isempty(api)
        if isempty(which('brainstem.load')), status.state = 'noClient'; return; end
        try
            api = ce.brainstem.connect('url',server,'interactive',false);
        catch exception
            if ~strcmp(exception.identifier,'ce:brainstem:NotAuthenticated'), rethrow(exception); end
            status.state = 'notSignedIn'; return
        end
    end
    % A server that could not be reached is not tried again for ten minutes.
    contacted = api.url;
    if serverPause(api.url) > 0
        status.state = 'failed'; status.message = sprintf('%s could not be reached a moment ago and was not asked.',api.url);
        return
    end
    status.asked = true;
    name = textValue(part(session,'general'),'name');
    [record,gone] = fetch(api,'session',id);
    if gone
        status.state = 'missing';
        status.message = sprintf(['The BrainSTEM session that "%s" is linked to was not found: it was removed, ', ...
            'or is no longer shared with you.'],name);
    else
        groups = {'session',{record}};
        [animal,gone] = fetch(api,'subject',textValue(stored,'subject_id'));
        if gone, status.changed{end+1} = 'animal'; else, groups(end+1,:) = {'animal',{animal}}; end
        [recording,gone] = fetch(api,'dataacquisition',textValue(stored,'data_acquisition_id'));
        if gone, status.changed{end+1} = 'recording'; else, groups(end+1,:) = {'recording',{recording}}; end
        groups(end+1,:) = {'epochs',listRecords(api,'epoch',{'session',id})};
        for row = 1:size(groups,1)
            [~,latest] = latestUpdate(groups{row,2});
            if latest > known, status.changed{end+1} = groups{row,1}; end
        end
        order = {'session','animal','recording','epochs'};
        status.changed = order(ismember(order,status.changed));
        status.state = 'unchanged';
        if ~isempty(status.changed)
            status.state = 'changed';
            since = wallClockFromIso(status.since,'local');
            status.message = sprintf(['BrainSTEM has changes to session "%s" since it was last synchronized (%s): %s. ', ...
                'Review them with Synchronize with BrainSTEM in a BrainSTEM menu.'],name,since(1:16),strjoin(status.changed,', '));
        end
    end
    serverPause(api.url,[]);
    answers(key) = struct('at',now,'status',status);
    if p.Results.verbose && ~isempty(status.message), fprintf('%s\n',status.message); end
catch exception
    % Loading a session never fails or warns because of BrainSTEM.
    serverPause(contacted,exception);
    status.state = 'failed';
    status.message = sprintf('BrainSTEM was not asked for changes: %s',exception.message);
end
end

function [record,gone] = fetch(api,model,id)
% One record by id; [] when the link names none. gone is true when BrainSTEM has
% no such record that this login can read.
record = []; gone = false;
if isempty(id), return; end
try
    record = getRecord(api,model,id);
catch exception
    % The status 404 or the server's "Not found"; never digits inside the record's id.
    if isempty(regexpi(exception.message,'(?<![\w-])404(?![\w-])|not found','once')), rethrow(exception); end
    gone = true;
end
end

function value = part(session,name)
value = struct;
if isstruct(session) && isscalar(session) && isfield(session,name) && isstruct(session.(name)) && isscalar(session.(name))
    value = session.(name);
end
end
