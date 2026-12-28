function doc = localDocument(session)
%LOCALDOCUMENT The part of a session struct that is synchronized with BrainSTEM.
%
%   doc = ce.brainstem.localDocument(session)
%
% Pure: no files, network or UI. Values keep CellExplorer conventions (seconds, Hz,
% microvolts, one-based channels and groups, wall-clock date/time text); conversion
% to the BrainSTEM wire format happens when a payload is built. Unknown values
% ('Unknown', NaN, text that cannot be read as an ISO date) are empty, so they are
% never sent and never overwrite a value held in BrainSTEM. planSync keeps a date
% that cannot be read from being replaced unseen.
%
%   doc.session   name, description, date_time ('yyyy-MM-dd HH:mm:ss'), projects and
%                 datastorage (cell rows of names, from general.projects and
%                 general.repositories; text is split at commas and semicolons)
%   doc.subject   name, sex ('Male'|'Female'), species, strain, genetic_line, birth_date
%   doc.ephys     fileName, format, type, nChannels, nSamples, sr, lsb,
%                 electrodeGroups (channels, label), channelTags (tag, channels, groups),
%                 nUnits (empty: the session struct holds no unit count; planSync
%                 takes it from its 'nUnits' option)
%   doc.epochs    id (BrainSTEM id or ''), name, start, stop, index (position in session.epochs).
%                 An id names one epoch: where a later epoch carries the id of an
%                 earlier one (a copy), its id is ''
%   doc.probes    the probe implants of the animal (animal.probeImplants): name,
%                 designId (id of the BrainSTEM probe design, when the probe was
%                 chosen from the BrainSTEM catalog), nChannels, nShanks. Not
%                 compared: used to find or create the probe a new recording needs.
assert(isstruct(session) && isscalar(session),'ce:brainstem:InvalidSession','Session must be a scalar struct.');
general = part(session,'general'); animal = part(session,'animal'); recording = part(session,'extracellular');

doc.session.name = textValue(general,'name');
doc.session.description = textValue(general,'notes');
doc.session.date_time = wallClockText(textValue(general,'date'),textValue(general,'time'));
doc.session.projects = nameList(general,'projects');
doc.session.datastorage = nameList(general,'repositories');

doc.subject.name = textValue(animal,'name');
doc.subject.sex = known(textValue(animal,'sex'));
if ~any(strcmp(doc.subject.sex,{'Male','Female'})), doc.subject.sex = ''; end
doc.subject.species = known(textValue(animal,'species'));
doc.subject.strain = known(textValue(animal,'strain'));
doc.subject.genetic_line = known(textValue(animal,'geneticLine'));
birth = wallClockText(textValue(animal,'birthDate'),'');
doc.subject.birth_date = birth(1:min(10,end));

doc.ephys.fileName = textValue(recording,'fileName');
doc.ephys.format = textValue(recording,'fileFormat');
doc.ephys.type = textValue(recording,'precision');
doc.ephys.nChannels = numberValue(recording,'nChannels');
doc.ephys.nSamples = numberValue(recording,'nSamples');
doc.ephys.sr = numberValue(recording,'sr');
doc.ephys.lsb = numberValue(recording,'leastSignificantBit');
doc.ephys.electrodeGroups = electrodeGroups(recording);
doc.ephys.channelTags = channelTags(session);
doc.ephys.channelNumbering = 'Counted from 0'; % how the channels are sent to BrainSTEM, whatever a record there holds
doc.ephys.nUnits = [];

doc.probes = struct('name',{},'designId',{},'nChannels',{},'nShanks',{});
if isfield(animal,'probeImplants') && iscell(animal.probeImplants)
    for index = 1:numel(animal.probeImplants)
        implant = animal.probeImplants{index};
        if ~isstruct(implant) || ~isscalar(implant) || isempty(textValue(implant,'probe')), continue; end
        doc.probes(end+1) = struct('name',textValue(implant,'probe'),'designId',textValue(implant,'brainstemDesignID'), ...
            'nChannels',numberValue(implant,'nChannels'),'nShanks',numberValue(implant,'nShanks'));
    end
end

doc.epochs = struct('id',{},'name',{},'start',{},'stop',{},'index',{});
if isfield(session,'epochs') && iscell(session.epochs)
    for index = 1:numel(session.epochs)
        epoch = session.epochs{index};
        if ~isstruct(epoch) || ~isscalar(epoch) || isempty(textValue(epoch,'name')), continue; end
        id = textValue(epoch,'brainstemID');
        if any(strcmp({doc.epochs.id},id)), id = ''; end
        doc.epochs(end+1) = struct('id',id,'name',textValue(epoch,'name'), ...
            'start',roundTime(numberValue(epoch,'startTime')),'stop',roundTime(numberValue(epoch,'stopTime')),'index',index);
    end
end
end

function value = part(session,name)
value = struct;
if isfield(session,name) && isstruct(session.(name)) && isscalar(session.(name)), value = session.(name); end
end

function value = known(value)
if strcmpi(value,'unknown'), value = ''; end
end

function value = roundTime(value)
if ~isempty(value), value = round(value*1e6)/1e6; end
end

function groups = electrodeGroups(recording)
groups = struct('channels',{},'label',{});
if ~isfield(recording,'electrodeGroups') || ~isstruct(recording.electrodeGroups) ...
        || ~isfield(recording.electrodeGroups,'channels')
    return
end
channels = recording.electrodeGroups.channels;
if isnumeric(channels), channels = num2cell(channels,2)'; end
if ~iscell(channels), return; end
labels = {};
if isfield(recording.electrodeGroups,'label') && iscell(recording.electrodeGroups.label)
    labels = recording.electrodeGroups.label;
end
for index = 1:numel(channels)
    label = '';
    if index <= numel(labels) && (ischar(labels{index}) || isstring(labels{index})), label = strtrim(char(labels{index})); end
    groups(end+1) = struct('channels',indexRow(channels{index}),'label',label); %#ok<AGROW>
end
end

function tags = channelTags(session)
tags = struct('tag',{},'channels',{},'groups',{});
if ~isfield(session,'channelTags') || ~isstruct(session.channelTags) || ~isscalar(session.channelTags), return; end
names = sort(fieldnames(session.channelTags));
for index = 1:numel(names)
    entry = session.channelTags.(names{index});
    if ~isstruct(entry) || ~isscalar(entry), continue; end
    channels = []; groups = [];
    if isfield(entry,'channels'), channels = indexRow(entry.channels); end
    if isfield(entry,'electrodeGroups'), groups = indexRow(entry.electrodeGroups); end
    if isempty(channels) && isempty(groups), continue; end
    tags(end+1) = struct('tag',names{index},'channels',channels,'groups',groups); %#ok<AGROW>
end
end

function names = nameList(container,field)
% Names held as text or as a cell array of text; '' and 'Unknown' are no name.
names = cell(1,0);
if ~isfield(container,field), return; end
raw = container.(field);
if isstring(raw), raw = cellstr(raw); end
if ischar(raw), raw = strsplit(reshape(raw,1,[]),{',',';'}); end
if ~iscellstr(raw), return; end %#ok<ISCLSTR>
names = strtrim(reshape(raw,1,[]));
names = names(~cellfun(@isempty,names) & ~strcmpi(names,'Unknown'));
end

function row = indexRow(value)
row = zeros(1,0);
if isnumeric(value) && ~isempty(value), row = reshape(double(value),1,[]); end
end
