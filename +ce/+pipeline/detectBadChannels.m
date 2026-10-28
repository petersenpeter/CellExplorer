function [session,noiseLevel] = detectBadChannels(session,varargin)
%DETECTBADCHANNELS Coordinate noise sampling, channel tags and optional output.
% Original getBadChannelsFromDat options and two outputs remain supported.

p = inputParser;
addParameter(p,'nPull',1000, @isnumeric); % number of sample windows to pull out (default: 1000)
addParameter(p,'wfWin_sec', 0.005, @isnumeric); % Larger size of waveform windows for filterning. total width in seconds (default: 0.004)
addParameter(p,'filtFreq',[500,8000], @isnumeric); % Band pass filter (default: 500Hz - 8000Hz)
addParameter(p,'showFig', false, @islogical); % Show figure
addParameter(p,'saveFig', false, @islogical); % Save figure with data
addParameter(p,'extraLabel', '', @ischar); % Extra labels for the figures
addParameter(p,'noiseStdThreshold', 70, @isnumeric); % Noise threshold in uV. Default: 70uV
addParameter(p,'noiseRangeThreshold', 10, @isnumeric); % Noise threshold in uV. Default: 10uV
addParameter(p,'saveMat',true,@islogical);
parse(p,varargin{:})

params = p.Results;

recording = ce.pipeline.waveformRecording(session);
ce.pipeline.validateWaveformSampling(params,recording);
LSB = recording.LSB;
nChannels = recording.nChannels;
sr = recording.sr;
electrodeGroups = recording.electrodeGroups;
precision = recording.precision;

badChannels = [];

% Removing channels marked as Bad in session struct
if ~isempty(session) && isfield(session,'channelTags') && isfield(session.channelTags,'Bad')
    if isfield(session.channelTags.Bad,'channels') && ~isempty(session.channelTags.Bad.channels)
        badChannels = [badChannels,session.channelTags.Bad.channels];
    end
    if isfield(session.channelTags.Bad,'electrodeGroups') && ~isempty(session.channelTags.Bad.electrodeGroups)
        badChannels = [badChannels,electrodeGroups{session.channelTags.Bad.electrodeGroups}];
    end
    badChannels = unique(badChannels);
end

[b1, a1] = butter(3, params.filtFreq/sr*2, 'bandpass');

wfWin = round((params.wfWin_sec * sr)/2);
duration = recording.duration;
rawData = memmapfile(recording.file,'Format',precision,'writable',false);

spkTmp = params.wfWin_sec/1.8 + rand(params.nPull,1)*(duration-2*params.wfWin_sec/1.8);

spkTmp = round(sr * spkTmp(:));
windows = ce.io.binary.readWaveformWindows(rawData,spkTmp,wfWin,nChannels);
config = struct('LSB',LSB,'b1',b1,'a1',a1, ...
    'noiseStdThreshold',params.noiseStdThreshold,'noiseRangeThreshold',params.noiseRangeThreshold);
[noiseLevel,newBadChannels,view] = ce.processing.waveforms.computeNoiseLevels(windows,config);
session.channelTags.Bad.channels = unique([badChannels,newBadChannels]);
time = ([-ceil(params.wfWin_sec/2*sr)*(1/sr):1/sr:(ceil(params.wfWin_sec/2*sr)-1)*(1/sr)])*1000;
clear windows

noiseFigure = [];
try
    if params.showFig
        view.time = time;
        noiseFigure = ce.ui.waveforms.plotNoiseLevels(noiseLevel,badChannels,newBadChannels,view,session,params);
    end
    if params.saveMat, noiseLevel = ce.io.saveNoiseLevel(noiseLevel,session); end
    clear rawData
catch exception
    if ~isempty(noiseFigure) && isgraphics(noiseFigure), delete(noiseFigure); end
    rethrow(exception);
end
end
