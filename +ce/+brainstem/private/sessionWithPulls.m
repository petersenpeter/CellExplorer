function [candidate,notes] = sessionWithPulls(session,items)
%SESSIONWITHPULLS Session candidate with the plan's pulled and merged values. Pure.
% Only the listed fields change; other and custom fields are kept. Epochs that
% were matched to a BrainSTEM epoch receive its id whatever their action. A merged
% field takes the list with everything from both sides.
candidate = session; notes = {};
for index = 1:numel(items)
    entry = items(index); value = entry.remote;
    if strncmp(entry.key,'epoch:',6)
        candidate = epoch(candidate,entry);
        continue
    end
    if strcmp(entry.action,'merge'), value = entry.merged; end
    if ~any(strcmp(entry.action,{'pull','merge'})), continue; end
    switch entry.key
        case 'session.description', candidate.general.notes = value;
        case 'session.date_time', candidate.general.date = value(1:10); candidate.general.time = value(12:19);
        case 'session.projects', candidate.general.projects = namesAs(candidate.general,'projects',value);
        case 'session.datastorage', candidate.general.repositories = namesAs(candidate.general,'repositories',value);
        case 'subject.sex', candidate.animal.sex = value;
        case 'subject.species', candidate.animal.species = value;
        case 'subject.strain', candidate.animal.strain = value;
        case 'subject.genetic_line', candidate.animal.geneticLine = value;
        case 'subject.birth_date', candidate.animal.birthDate = value;
        case 'ephys.fileName', candidate.extracellular.fileName = value;
        case 'ephys.format', candidate.extracellular.fileFormat = value;
        case 'ephys.type', candidate.extracellular.precision = value;
        case 'ephys.nChannels', candidate.extracellular.nChannels = value;
        case 'ephys.nSamples', candidate.extracellular.nSamples = value;
        case 'ephys.sr', candidate.extracellular.sr = value;
        case 'ephys.lsb', candidate.extracellular.leastSignificantBit = value;
        case 'ephys.electrodeGroups'
            candidate.extracellular.electrodeGroups.channels = {value.channels};
            candidate.extracellular.electrodeGroups.label = {value.label};
            candidate.extracellular.nElectrodeGroups = numel(value);
        case 'ephys.channelTags'
            for tag = 1:numel(value)
                name = value(tag).tag;
                if ~isvarname(name)
                    notes{end+1} = sprintf('Channel tag "%s" cannot be a session field name and was not copied.',name); %#ok<AGROW>
                    continue
                end
                candidate.channelTags.(name).channels = value(tag).channels;
                if ~isempty(value(tag).groups) || (isfield(candidate.channelTags.(name),'electrodeGroups') ...
                        && ~isempty(candidate.channelTags.(name).electrodeGroups))
                    candidate.channelTags.(name).electrodeGroups = value(tag).groups;
                end
            end
        otherwise
            error('ce:brainstem:UnknownField','Unknown synchronized field: %s',entry.key);
    end
end
end

function value = namesAs(general,field,names)
% In the form the session already uses: a cell array stays one, otherwise text.
if isfield(general,field) && iscell(general.(field)), value = reshape(names,1,[]);
else, value = strjoin(names,', ');
end
end

function candidate = epoch(candidate,entry)
if isempty(entry.epochId), return; end
if entry.epochIndex > 0
    if ~isempty(entry.remote), candidate.epochs{entry.epochIndex}.brainstemID = entry.epochId; end
    if strcmp(entry.action,'pull'), candidate.epochs{entry.epochIndex} = values(candidate.epochs{entry.epochIndex},entry.remote); end
elseif strcmp(entry.action,'pull')
    if ~isfield(candidate,'epochs') || ~iscell(candidate.epochs), candidate.epochs = {}; end
    candidate.epochs{end+1} = values(struct('brainstemID',entry.epochId),entry.remote);
end
end

function record = values(record,value)
record.name = value.name;
if ~isempty(value.start), record.startTime = value.start; end
if ~isempty(value.stop), record.stopTime = value.stop; end
end
