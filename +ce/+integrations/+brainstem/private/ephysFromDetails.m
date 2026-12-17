function ephys = ephysFromDetails(details)
%EPHYSFROMDETAILS Document form of a decoded ExtracellularEphys 'details' object.
% Inverse of ephysDetails: zero-based channels become one-based, quantities are
% converted to Hz and microvolts. Decoded JSON collapses one-element lists and
% uniform object lists, so every shape MATLAB can return is accepted.
ephys = struct('fileName','','format','','type','','nChannels',[],'nSamples',[],'sr',[],'lsb',[], ...
    'electrodeGroups',struct('channels',{},'label',{}),'channelTags',struct('tag',{},'channels',{},'groups',{}));
if ~isstruct(details) || ~isscalar(details), return; end
ephys.fileName = textValue(details,'fileName');
ephys.format = textValue(details,'format');
ephys.type = textValue(details,'type');
ephys.nChannels = numberValue(details,'nChannels');
ephys.nSamples = numberValue(details,'nSamples');
ephys.sr = quantity(details,'sr',{'Hz','kHz','MHz','GHz'},[1 1e3 1e6 1e9]);
ephys.lsb = quantity(details,'lsb',{[char(181),'V'],[char(956),'V'],'uV','nV','mV','V'},[1 1 1 1e-3 1e3 1e6]);
if isfield(details,'electrodeGroups')
    groups = objects(details.electrodeGroups);
    for index = 1:numel(groups)
        ephys.electrodeGroups(end+1) = struct('channels',numbers(groups{index},'channels')+1, ...
            'label',textValue(groups{index},'label'));
    end
end
if isfield(details,'channelTags')
    tags = objects(details.channelTags);
    for index = 1:numel(tags)
        if isempty(textValue(tags{index},'tag')), continue; end
        ephys.channelTags(end+1) = struct('tag',textValue(tags{index},'tag'), ...
            'channels',numbers(tags{index},'channels')+1,'groups',numbers(tags{index},'groups'));
    end
    [~,order] = sort({ephys.channelTags.tag}); ephys.channelTags = ephys.channelTags(order);
end
end

function value = quantity(details,name,units,factors)
value = [];
if ~isfield(details,name), return; end
raw = details.(name);
if isstruct(raw) && isscalar(raw)
    value = numberValue(raw,'value');
    if isempty(value), return; end
    unit = textValue(raw,'unit');
    if ~isempty(unit)
        match = strcmp(unit,units);
        if ~any(match)
            error('ce:integrations:brainstem:UnknownUnit','BrainSTEM %s uses an unknown unit: %s',name,unit);
        end
        value = value*factors(find(match,1));
    end
end
end

function list = objects(value)
if isstruct(value), list = reshape(num2cell(value),1,[]);
elseif iscell(value), list = reshape(value(cellfun(@(item) isstruct(item) && isscalar(item),value)),1,[]);
else, list = {};
end
end

function row = numbers(item,name)
row = zeros(1,0);
if ~isfield(item,name), return; end
raw = item.(name);
if iscell(raw), raw = cell2mat(raw(cellfun(@(x) isnumeric(x) && isscalar(x),raw))); end
if isnumeric(raw) && ~isempty(raw), row = reshape(double(raw),1,[]); end
end
