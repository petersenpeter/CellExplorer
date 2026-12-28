function report = validateSession(session)
%VALIDATESESSION Check the session fields that BrainSTEM synchronization reads and writes.
%
%   report = ce.brainstem.validateSession(session)
%
% No dialogs, no file access. A session is refused only for a value that this
% integration would store or send in a form the rest of CellExplorer cannot use;
% missing optional metadata is not an error.
%
%   report.valid     true when there is no error
%   report.errors    struct array with path and message
errors = struct('path',{},'message',{});
if ~isstruct(session) || ~isscalar(session)
    add('session','Provide a scalar session struct.');
    report = struct('valid',false,'errors',errors);
    return
end
name = get('general.name');
if ~isText(name)
    add('general.name','Define the session name.');
elseif any(ismember(char(name),'/\')) || any(strcmp(char(name),{'.','..'}))
    add('general.name','Use a session name without directory separators.');
end
for field = {'general.notes','general.date','general.time','animal.name','animal.sex','animal.species', ...
        'animal.strain','animal.geneticLine','extracellular.fileName','extracellular.fileFormat','extracellular.precision'}
    value = get(field{1});
    if ~isempty(value) && ~(ischar(value) || (isstring(value) && isscalar(value)))
        add(field{1},'Use text.');
    end
end
for field = {'extracellular.nChannels','extracellular.nSamples','extracellular.sr','extracellular.leastSignificantBit'}
    value = get(field{1});
    if ~isempty(value) && ~(finiteScalar(value) && value >= 0)
        add(field{1},'Use a finite, non-negative number.');
    end
end
nChannels = get('extracellular.nChannels');
channels = get('extracellular.electrodeGroups.channels');
nGroups = [];
if ~isempty(channels)
    if isnumeric(channels), channels = num2cell(channels,2); end
    if ~iscell(channels)
        add('extracellular.electrodeGroups.channels','Provide a cell array of channel lists.');
    else
        nGroups = numel(channels);
        for group = 1:numel(channels)
            if ~validIndices(channels{group},nChannels)
                add(sprintf('extracellular.electrodeGroups.channels{%d}',group), ...
                    'Channels must be unique whole numbers between 1 and extracellular.nChannels.');
            end
        end
    end
end
tags = get('channelTags');
if ~isempty(tags)
    if ~isstruct(tags) || ~isscalar(tags)
        add('channelTags','Provide a struct of named channel tags.');
    else
        names = fieldnames(tags);
        for index = 1:numel(names)
            entry = tags.(names{index}); path = ['channelTags.',names{index}];
            if ~isstruct(entry) || ~isscalar(entry)
                add(path,'Provide a struct with channels or electrodeGroups.');
                continue
            end
            if isfield(entry,'channels') && ~isempty(entry.channels) && ~validIndices(entry.channels,nChannels)
                add([path,'.channels'],'Channels must be unique whole numbers between 1 and extracellular.nChannels.');
            end
            if isfield(entry,'electrodeGroups') && ~isempty(entry.electrodeGroups) && ~validIndices(entry.electrodeGroups,nGroups)
                add([path,'.electrodeGroups'],'Groups must be unique whole numbers within the electrode groups.');
            end
        end
    end
end
epochs = get('epochs');
if ~isempty(epochs)
    if ~iscell(epochs) || ~isvector(epochs)
        add('epochs','Provide a cell array of epoch structs.');
    else
        for index = 1:numel(epochs)
            epoch = epochs{index}; path = sprintf('epochs{%d}',index);
            if ~isstruct(epoch) || ~isscalar(epoch)
                add(path,'Each epoch must be a scalar struct.');
                continue
            end
            if ~isfield(epoch,'name') || ~isText(epoch.name), add([path,'.name'],'Define an epoch name.'); end
            if all(isfield(epoch,{'startTime','stopTime'})) && ~isempty(epoch.startTime) && ~isempty(epoch.stopTime) ...
                    && ~(finiteScalar(epoch.startTime) && finiteScalar(epoch.stopTime) ...
                    && epoch.startTime >= 0 && epoch.stopTime > epoch.startTime)
                add(path,'Epoch times must be finite seconds with 0 <= startTime < stopTime.');
            end
        end
    end
end
report = struct('valid',isempty(errors),'errors',errors);

    function value = get(path)
        value = session;
        for part = strsplit(path,'.')
            if ~isstruct(value) || ~isscalar(value) || ~isfield(value,part{1}), value = []; return; end
            value = value.(part{1});
        end
    end
    function add(path,message)
        errors(end+1) = struct('path',path,'message',message);
    end
end

function valid = isText(value)
valid = ((ischar(value) && isrow(value)) || (isstring(value) && isscalar(value) && ~ismissing(value))) ...
    && strlength(strtrim(string(value))) > 0;
end

function valid = finiteScalar(value)
valid = isnumeric(value) && isreal(value) && isscalar(value) && isfinite(value);
end

function valid = validIndices(value,limit)
% Without a known limit (no channel count in the session) only the form is checked.
valid = isnumeric(value) && isreal(value) && (isempty(value) || isvector(value)) ...
    && all(isfinite(value(:)) & value(:) >= 1 & value(:) == fix(value(:))) && numel(unique(value)) == numel(value);
if valid && finiteScalar(limit) && limit > 0, valid = all(value(:) <= limit); end
end
