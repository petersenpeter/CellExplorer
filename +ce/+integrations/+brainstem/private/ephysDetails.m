function details = ephysDetails(ephys)
%EPHYSDETAILS BrainSTEM ExtracellularEphys 'details' payload from a document.
% Wire contract: channels are zero-based (CellExplorer is one-based), group numbers
% stay one-based, quantities carry units (Hz, microvolt). Lists are cell arrays so a
% single group or channel is still encoded as a JSON array. Empty values are left out.
details = struct;
if ~isempty(ephys.fileName), details.fileName = ephys.fileName; end
if ~isempty(ephys.format), details.format = ephys.format; end
if ~isempty(ephys.type), details.type = ephys.type; end
if ~isempty(ephys.nChannels), details.nChannels = wholeNumber(ephys.nChannels,'nChannels'); end
if ~isempty(ephys.nSamples), details.nSamples = wholeNumber(ephys.nSamples,'nSamples'); end
if ~isempty(ephys.sr), details.sr = struct('value',ephys.sr,'unit','Hz'); end
if ~isempty(ephys.lsb), details.lsb = struct('value',ephys.lsb,'unit',[char(181),'V']); end
if ~isempty(ephys.electrodeGroups)
    groups = cell(1,numel(ephys.electrodeGroups));
    for index = 1:numel(groups)
        groups{index} = struct('channels',{zeroBased(ephys.electrodeGroups(index).channels)}, ...
            'label',ephys.electrodeGroups(index).label);
    end
    details.electrodeGroups = groups;
end
if ~isempty(ephys.channelTags)
    tags = cell(1,numel(ephys.channelTags));
    for index = 1:numel(tags)
        tags{index} = struct('tag',ephys.channelTags(index).tag, ...
            'channels',{zeroBased(ephys.channelTags(index).channels)}, ...
            'groups',{num2cell(ephys.channelTags(index).groups)});
    end
    details.channelTags = tags;
end
end

function value = wholeNumber(value,name)
if value < 0 || value ~= round(value)
    error('ce:integrations:brainstem:InvalidValue','%s must be a nonnegative whole number.',name);
end
end

function list = zeroBased(channels)
if any(channels < 1 | channels ~= round(channels))
    error('ce:integrations:brainstem:InvalidValue','Channels must be one-based whole numbers.');
end
list = num2cell(channels-1);
end
