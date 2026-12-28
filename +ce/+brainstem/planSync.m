function plan = planSync(session,varargin)
%PLANSYNC Compare a session with BrainSTEM and propose changes. Writes nothing.
%
%   plan = ce.brainstem.planSync(session,Name,Value)
%
%   'api'              handle from ce.brainstem.connect (default: connect)
%   'direction'        'both' (default), 'pull' (BrainSTEM to session) or 'push'
%   'resolve'          for 'both', fields changed on both sides: 'skip' (default),
%                      'local', 'remote' or 'merge'. 'merge' merges what can be merged
%                      (data storages, channel tags, session notes) and skips the rest.
%                      One-way directions resolve toward their source.
%   'sessionId'        BrainSTEM session id, when the name alone does not identify it
%   'relink'           true to link a session that is linked to another BrainSTEM
%                      server to this one. Without it such a session is refused.
%   'project'          project name for records that must be created
%   'createSubject'    true to create the animal when BrainSTEM has none of that name
%   'createInterface'  interface type of a minimal probe record to create when the
%                      animal has no probe in BrainSTEM. Without it, one probe is
%                      created per probe implant of the session file that names a
%                      BrainSTEM probe design (animal.probeImplants, chosen from
%                      the BrainSTEM catalog), of that design
%   'interfacePersistence'  'chronic' | 'session' | 'transient' for a created interface
%   'interfaces'       names or ids of the animal's probes used by this recording.
%                      Without it, the animal's one probe is used; of several, the
%                      ones of the designs the session file names
%   'timeZone'         time zone of session.general.date/time. Default: the zone the
%                      session was last synchronized in, which its link remembers,
%                      so that another computer reads the same date and time;
%                      'local' for a session that is not linked yet
%   'nUnits'           number of single units kept after spike sorting and curation.
%                      The session struct does not hold it; given here it is compared
%                      with the BrainSTEM standard field nUnits of the recording.
%
% plan.items lists every compared field with its state, its owner and a proposed
% action (push, pull, merge, skip, none). Where both sides hold a list with
% entries the other lacks (data storages, channel tags), the item can be merged:
% both sides then hold everything, and nothing is removed. Sending or getting such
% a list can replace the other side's; item.effects says what each action changes. The session file owns what the data files say
% (recording details, epoch times): those are sent, never replaced from BrainSTEM.
% BrainSTEM owns the animal and the session's projects: an existing animal and the
% projects of an existing session are never changed from here. Sending data
% storages links the ones named in general.repositories that BrainSTEM has under
% that name; no link is removed and no data storage is created. Other actions
% may be edited before applyPlan. plan.missing
% lists what still has to be decided before anything can be sent, plan.creates the
% records that would be created, plan.notes what was left out and why.
%
% See also ce.brainstem.applyPlan, ce.brainstem.sync.
p = inputParser;
addParameter(p,'api',[],@(x) isempty(x) || isstruct(x));
addParameter(p,'direction','both',@(x) any(strcmp(x,{'both','pull','push'})));
addParameter(p,'resolve','skip',@(x) any(strcmp(x,{'skip','local','remote','merge'})));
addParameter(p,'sessionId','',@ischar);
addParameter(p,'relink',false,@(x) islogical(x) && isscalar(x));
addParameter(p,'project','',@ischar);
addParameter(p,'createSubject',false,@(x) islogical(x) && isscalar(x));
addParameter(p,'createInterface','',@ischar);
addParameter(p,'interfacePersistence','',@(x) any(strcmp(x,{'','chronic','session','transient'})));
addParameter(p,'interfaces',{},@iscellstr);
addParameter(p,'timeZone','',@ischar);
addParameter(p,'nUnits',[],@(x) isempty(x) || (isnumeric(x) && isscalar(x) && isfinite(x) && x >= 0 && x == fix(x)));
parse(p,varargin{:});
options = rmfield(p.Results,'api'); api = p.Results.api;
if isempty(api), api = ce.brainstem.connect; end

local = ce.brainstem.localDocument(session);
local.ephys.nUnits = double(options.nUnits);
if isempty(local.session.name)
    error('ce:brainstem:InvalidSession','session.general.name is required to find the session in BrainSTEM.');
end
link = currentLink(session,api.url);
if isempty(options.timeZone), options.timeZone = link.timeZone; end
if isempty(options.timeZone), options.timeZone = 'local'; end
if ~isempty(link.otherServer) && ~options.relink
    error('ce:brainstem:OtherServer', ...
        ['Nothing was read or sent. This session is linked to another BrainSTEM server (%s) and you are ', ...
        'connected to %s. Connect to that server, or pass ''relink'',true to link the session to this one.'], ...
        link.otherServer,api.url);
end
remote = readRemote(api,local,link,options,projectNames(session,options));
remoteDoc = remoteDocument(remote,options.timeZone,local);
items = compareDocuments(local,remoteDoc,link.base,options.direction,options.resolve);

notes = remote.notes;
if ~isempty(link.otherServer)
    notes{end+1} = sprintf('The link to another BrainSTEM server (%s) is replaced when this plan is applied.',link.otherServer);
end
% Sending data storages adds links and never removes one. With nothing to add,
% sending is ruled out for this plan.
storage = strcmp({items.key},'session.datastorage');
if isempty(remote.storageIds)
    items(storage).forbidden = 'push';
    items(storage).rule = ['No data storage named in the session file is left to link in BrainSTEM. ', ...
        'Links are added from here, never removed.'];
    if strcmp(items(storage).action,'push'), items(storage).action = 'skip'; items(storage).note = items(storage).rule; end
end
if isempty(remote.acquisition) && remote.acquisitionCount > 1
    items = items(~strncmp({items.key},'ephys.',6));
end
% Channel numbers that the record holds counted from 1 (see ephysFromDetails)
% It is listed only then: a record counted from 0 has nothing to say here.
numbering = strcmp({items.key},'ephys.channelNumbering');
if any(numbering) && strcmp(items(numbering).remote,'Counted from 1')
    notes{end+1} = ['The recording in BrainSTEM holds its channel numbers counted from 1; BrainSTEM counts from 0. ', ...
        'They are read as they are. They are corrected in BrainSTEM when the recording is sent.'];
else
    items = items(~numbering);
end
% Without a unit count there is nothing to compare; what was stored at the last
% synchronization stays.
if isempty(local.ephys.nUnits), items = items(~strcmp({items.key},'ephys.nUnits')); end
units = strcmp({items.key},'ephys.nUnits');
if any(units) && ~isempty(remote.unitsProblem)
    % The project does not use the standard field: the count is not sent.
    items(units).forbidden = 'push'; items(units).rule = remote.unitsProblem;
    if strcmp(items(units).action,'push'), items(units).action = 'skip'; items(units).note = remote.unitsProblem; end
end
% What BrainSTEM gave only in part is not compared: taking such a list would drop
% names from the session file, and sending it could add what is already there.
for index = 1:numel(remote.unreadable)
    items = items(~strncmp({items.key},remote.unreadable{index},numel(remote.unreadable{index})));
end
if isempty(remote.session) && strcmp(options.direction,'pull')
    notes{end+1} = sprintf('BrainSTEM has no session with the name or storage name "%s" that you can read.',local.session.name);
end
% A date or time the session holds in a spelling that cannot be read is not an
% empty value: it is not sent, and BrainSTEM's value does not take its place
% unless a review says so.
general = part(session,'general');
unreadable = {'session.date_time',local.session.date_time,strtrim([textValue(general,'date'),' ',textValue(general,'time')]), ...
    'an ISO date (yyyy-mm-dd) with a time (HH:mm or HH:mm:ss)'; ...
    'subject.birth_date',local.subject.birth_date,textValue(part(session,'animal'),'birthDate'),'an ISO date (yyyy-mm-dd)'};
for row = 1:size(unreadable,1)
    if isempty(unreadable{row,3}) || ~isempty(unreadable{row,2}), continue; end
    notes{end+1} = sprintf('"%s" is not %s and is not sent.',unreadable{row,3},unreadable{row,4}); %#ok<AGROW>
    held = strcmp({items.key},unreadable{row,1});
    if any(held) && ~strcmp(items(held).state,'same')
        % Taken only where that was asked for: a one-way 'pull', or 'resolve','remote'.
        asked = strcmp(options.direction,'pull') || (strcmp(options.direction,'both') && strcmp(options.resolve,'remote'));
        items(held).state = 'conflict';
        items(held).action = 'skip';
        if asked && ~isempty(items(held).remote) && ~strcmp(items(held).forbidden,'pull'), items(held).action = 'pull'; end
        items(held).note = sprintf(['The session file holds "%s", which is not %s, so the two cannot be compared. ', ...
            'Correct it in the session, or get BrainSTEM''s value.'],unreadable{row,3},unreadable{row,4});
    end
end

plan = struct('url',api.url,'direction',options.direction,'options',options,'local',local, ...
    'remote',remote,'remoteDoc',remoteDoc,'link',link,'items',items,'missing',[],'creates',{{}},'notes',{notes});
plan.sessionType = textValue(part(session,'general'),'sessionType');
[plan.missing,plan.creates] = planRequirements(plan);
end

function value = part(session,name)
value = struct;
if isfield(session,name) && isstruct(session.(name)) && isscalar(session.(name)), value = session.(name); end
end

function names = projectNames(session,options)
% The explicit option, else the session's project text: whole, then split at , or ;
names = {};
if ~isempty(options.project), names = {options.project}; return; end
if ~isfield(session,'general') || ~isfield(session.general,'projects'), return; end
raw = session.general.projects;
if isstring(raw), raw = cellstr(raw); end
if iscellstr(raw), names = reshape(strtrim(raw),1,[]); %#ok<ISCLSTR>
elseif ischar(raw) && ~isempty(strtrim(raw))
    names = unique([{strtrim(raw)},strtrim(strsplit(raw,{',',';'}))],'stable');
end
names = names(~cellfun(@isempty,names));
end
