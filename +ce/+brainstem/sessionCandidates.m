function candidates = sessionCandidates(session,varargin)
%SESSIONCANDIDATES BrainSTEM sessions that a session without a link could be linked to.
%
%   candidates = ce.brainstem.sessionCandidates(session,'api',api)
%
% For the windows. A session is found in BrainSTEM by its name; when no BrainSTEM
% session has that name, or several have, the user chooses instead of a new
% session being created beside the one that exists. Listed are the sessions whose
% name, or name in data storage, is the session's name, and then the other
% sessions of its animal (found by animal.name), newest first. Reads only.
%
%   candidates(k).id            BrainSTEM session id, for the 'sessionId' option
%   candidates(k).name          name in BrainSTEM
%   candidates(k).storageName   name in data storage
%   candidates(k).date          'yyyy-mm-dd HH:MM' in this computer's time zone, or ''
%   candidates(k).matches       true when the name or the name in data storage is
%                               the session's name
%   candidates(k).text          one line for a list
%
%   'api'       handle from ce.brainstem.connect (default: connect)
%   'timeZone'  time zone the dates are shown in (default 'local')
p = inputParser;
addParameter(p,'api',[],@(x) isempty(x) || isstruct(x));
addParameter(p,'timeZone','local',@ischar);
parse(p,varargin{:});
api = p.Results.api;
if isempty(api), api = ce.brainstem.connect; end
local = ce.brainstem.localDocument(session);
candidates = struct('id',{},'name',{},'storageName',{},'date',{},'matches',{},'text',{});

% Lists hide planned sessions unless a status filter is sent.
status = {'status.in','planned','status.in','performed','status.in','cancelled'};
found = {};
if ~isempty(local.session.name)
    found = [listRecords(api,'session',[{'name_used_in_storage',local.session.name},status]), ...
        listRecords(api,'session',[{'name',local.session.name},status])];
end
exact = numel(found);
if ~isempty(local.subject.name)
    animals = listRecords(api,'subject',{'name',local.subject.name});
    if numel(animals) == 1
        found = [found,listRecords(api,'session',[{'subjects',animals{1}.id},status])];
    end
end
seen = {};
for index = 1:numel(found)
    record = found{index};
    if any(strcmp(seen,record.id)), continue; end
    seen{end+1} = record.id; %#ok<AGROW>
    entry = struct('id',record.id,'name',textValue(record,'name'),'storageName',textValue(record,'name_used_in_storage'), ...
        'date','','matches',index <= exact,'text','');
    moment = textValue(record,'date_time');
    if ~isempty(moment)
        try
            shown = wallClockFromIso(moment,p.Results.timeZone); entry.date = shown(1:min(16,end));
        catch
        end
    end
    parts = {entry.name};
    if ~isempty(entry.date), parts{end+1} = entry.date; end %#ok<AGROW>
    if ~isempty(entry.storageName) && ~strcmp(entry.storageName,entry.name)
        parts{end+1} = ['in data storage: ',entry.storageName]; %#ok<AGROW>
    end
    entry.text = strjoin(parts,'   ');
    candidates(end+1) = entry; %#ok<AGROW>
end
% The ones with the name first; the animal's other sessions newest first.
others = candidates(~[candidates.matches]);
[~,order] = sort({others.date}); others = others(flip(order));
candidates = [candidates([candidates.matches]),others];
end
