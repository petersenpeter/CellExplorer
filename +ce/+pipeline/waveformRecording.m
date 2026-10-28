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

recording = struct('basepath',basepath,'basename',basename,'LSB',LSB, ...
    'nChannels',nChannels,'sr',sr,'electrodeGroups',{electrodeGroups}, ...
    'nElectrodeGroups',nElectrodeGroups,'fileNameRaw',fileNameRaw,'precision',precision);
end
