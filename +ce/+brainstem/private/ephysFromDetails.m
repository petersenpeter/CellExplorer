function ephys = ephysFromDetails(details,localEphys)
%EPHYSFROMDETAILS Document form of a decoded ExtracellularEphys 'details' object.
% Inverse of ephysDetails: zero-based channels become one-based, quantities are
% converted to Hz and microvolts. Decoded JSON collapses one-element lists and
% uniform object lists, so every shape MATLAB can return is accepted.
%
% BrainSTEM counts channels from 0. A record may hold them counted from 1: one
% entered before that was decided, or typed in by hand from a session. Such a
% record is recognized (see numberedFromOne) and its numbers are taken as they
% are, so that its lists are not all read one too high. channelNumbering says
% which it is: 'Counted from 0', or 'Counted from 1'. localEphys, the recording
% part of the session's document, is used to recognize it and may be left out.
ephys = struct('fileName','','format','','type','','nChannels',[],'nSamples',[],'sr',[],'lsb',[], ...
    'electrodeGroups',struct('channels',{},'label',{}),'channelTags',struct('tag',{},'channels',{},'groups',{}), ...
    'channelNumbering','Counted from 0');
if nargin < 2, localEphys = []; end
if ~isstruct(details) || ~isscalar(details), return; end
ephys.fileName = textValue(details,'fileName');
ephys.format = textValue(details,'format');
ephys.type = textValue(details,'type');
ephys.nChannels = numberValue(details,'nChannels');
ephys.nSamples = numberValue(details,'nSamples');
ephys.sr = quantity(details,'sr',{'Hz','kHz','MHz','GHz'},[1 1e3 1e6 1e9]);
ephys.lsb = quantity(details,'lsb',{[char(181),'V'],[char(956),'V'],'uV','nV','mV','V'},[1 1 1 1e-3 1e3 1e6]);
% The lists as BrainSTEM holds them
if isfield(details,'electrodeGroups')
    groups = objects(details.electrodeGroups);
    for index = 1:numel(groups)
        ephys.electrodeGroups(end+1) = struct('channels',numbers(groups{index},'channels'), ...
            'label',textValue(groups{index},'label'));
    end
end
if isfield(details,'channelTags')
    tags = objects(details.channelTags);
    for index = 1:numel(tags)
        if isempty(textValue(tags{index},'tag')), continue; end
        ephys.channelTags(end+1) = struct('tag',textValue(tags{index},'tag'), ...
            'channels',numbers(tags{index},'channels'),'groups',numbers(tags{index},'groups'));
    end
    [~,order] = sort({ephys.channelTags.tag}); ephys.channelTags = ephys.channelTags(order);
end
% Channels as CellExplorer counts them, from 1: one higher, unless they are so already
shift = 1;
if numberedFromOne(ephys,localEphys)
    shift = 0;
    ephys.channelNumbering = 'Counted from 1';
end
for index = 1:numel(ephys.electrodeGroups)
    ephys.electrodeGroups(index).channels = ephys.electrodeGroups(index).channels + shift;
end
for index = 1:numel(ephys.channelTags)
    ephys.channelTags(index).channels = ephys.channelTags(index).channels + shift;
end
end

function fromOne = numberedFromOne(ephys,localEphys)
% Whether the channel numbers of a record, as BrainSTEM holds them, are counted
% from 1. Two ways to tell:
%   - A number equals the number of channels and none is 0. Counted from 0 the
%     highest channel is one less, so this cannot be a record counted from 0.
%   - Every list is, number for number, a list of the session: the electrode
%     groups in their order, and each channel tag by its name, with two lists at
%     least. Counted from 0 every one of them would differ by exactly one.
% Otherwise the record is taken as counted from 0, as BrainSTEM defines it.
fromOne = false;
lists = [{ephys.electrodeGroups.channels},{ephys.channelTags.channels}];
all = [lists{:}];
if isempty(all) || min(all) < 1, return; end
count = ephys.nChannels;
haveLocal = isstruct(localEphys) && isscalar(localEphys);
if isempty(count) && haveLocal, count = localEphys.nChannels; end
if ~isempty(count) && max(all) == count
    fromOne = true;
    return
end
if ~haveLocal, return; end
matched = 0;
if ~isempty(ephys.electrodeGroups)
    if numel(ephys.electrodeGroups) ~= numel(localEphys.electrodeGroups), return; end
    for index = 1:numel(ephys.electrodeGroups)
        if ~isequal(sort(ephys.electrodeGroups(index).channels),sort(localEphys.electrodeGroups(index).channels)), return; end
        matched = matched + ~isempty(ephys.electrodeGroups(index).channels);
    end
end
for index = 1:numel(ephys.channelTags)
    if isempty(ephys.channelTags(index).channels), continue; end
    mine = localEphys.channelTags(strcmp({localEphys.channelTags.tag},ephys.channelTags(index).tag));
    if isempty(mine) || ~isequal(sort(ephys.channelTags(index).channels),sort(mine(1).channels)), return; end
    matched = matched + 1;
end
fromOne = matched >= 2;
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
            error('ce:brainstem:UnknownUnit','BrainSTEM %s uses an unknown unit: %s',name,unit);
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
