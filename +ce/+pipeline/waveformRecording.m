function recording = waveformRecording(session)
%WAVEFORMRECORDING Resolve metadata shared by waveform and noise extraction.
% Direct APIs retain the historical int16 default when precision is absent.
% Loading session struct into separate parameters
basepath = session.general.basePath;
basename = session.general.name;
LSB = session.extracellular.leastSignificantBit;
nChannels = session.extracellular.nChannels;
sr = session.extracellular.sr;
electrodeGroups = session.extracellular.electrodeGroups.channels;
nElectrodeGroups = session.extracellular.nElectrodeGroups;
if isfield(session.extracellular,'fileName') && ~isempty(session.extracellular.fileName)
    fileNameRaw = session.extracellular.fileName;
else
    fileNameRaw = [basename '.dat'];
end
try
    precision = session.extracellular.precision;
catch
    precision = 'int16';
end

if ~positiveScalar(nChannels) || nChannels ~= fix(nChannels) || ~positiveScalar(sr) || ...
        ~isnumeric(LSB) || ~isreal(LSB) || ~isscalar(LSB) || ~isfinite(LSB)
    error('ce:waveforms:InvalidRecording','Invalid channel count, sample rate or LSB.');
end
if ~iscell(electrodeGroups) || ~isscalar(nElectrodeGroups) || ...
        nElectrodeGroups ~= numel(electrodeGroups) || nElectrodeGroups < 1
    error('ce:waveforms:InvalidChannels','Electrode groups must match nElectrodeGroups.');
end
for index = 1:numel(electrodeGroups), validateChannels(electrodeGroups{index},nChannels); end
if isfield(session.extracellular,'spikeGroups')
    groups = session.extracellular.spikeGroups.channels;
    for index = 1:numel(groups), validateChannels(groups{index},nChannels); end
end
if isfield(session,'channelTags') && isfield(session.channelTags,'Bad')
    tags = session.channelTags.Bad;
    if isfield(tags,'channels'), validateChannels(tags.channels,nChannels); end
    if isfield(tags,'electrodeGroups'), validateChannels(tags.electrodeGroups,nElectrodeGroups); end
end
file = fullfile(basepath,fileNameRaw);
info = dir(file);
if isempty(info) || ~isscalar(info) || info.isdir
    error('ce:waveforms:MissingRecording','Binary file missing: %s',file);
end
if info.bytes == 0 || (strcmp(precision,'int16') && mod(info.bytes,2*nChannels) ~= 0)
    error('ce:waveforms:InvalidRecordingSize','Recording must contain complete interleaved channel frames.');
end
% Preserve the historical two-byte duration assumption. Other direct-call
% precisions are not reinterpreted here; managed extraction requires int16.
duration = info.bytes/(2*nChannels*sr);
recording = struct('file',file,'duration',duration,'basepath',basepath,'basename',basename,'LSB',LSB, ...
    'nChannels',nChannels,'sr',sr,'electrodeGroups',{electrodeGroups}, ...
    'nElectrodeGroups',nElectrodeGroups,'fileNameRaw',fileNameRaw,'precision',precision);
end

function yes = positiveScalar(value)
yes = isnumeric(value) && isreal(value) && isscalar(value) && isfinite(value) && value > 0;
end

function validateChannels(channels, count)
if ~isnumeric(channels) || ~isreal(channels) || ...
        (~isempty(channels) && ~isvector(channels)) || ...
        any(~isfinite(channels) | channels ~= fix(channels) | channels < 1 | channels > count)
    error('ce:waveforms:InvalidChannels','Channel/group selections must be one-based indices within the recording.');
end
end
