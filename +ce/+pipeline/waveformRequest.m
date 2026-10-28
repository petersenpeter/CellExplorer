function [params, recording] = waveformRequest(spikes, session, varargin)
%WAVEFORMREQUEST Resolve direct-call defaults and waveform extraction options.
% Positional unit rows, seconds and physical channel indices retain the public
% API contract. Resolution does not draw samples, create figures or write files.
% Loading preferences
preferences = preferences_ProcessCellMetrics(session);

p = inputParser;
addParameter(p,'unitsToProcess',1:size(spikes.times,2), @isnumeric);
addParameter(p,'nPull',preferences.waveform.nPull, @isnumeric); % number of spikes to pull out (default: 600)
addParameter(p,'wfWin_sec', preferences.waveform.wfWin_sec, @isnumeric); % Larger size of waveform windows for filterning. total width in seconds (default: 0.004)
addParameter(p,'wfWinKeep', preferences.waveform.wfWinKeep, @isnumeric); % half width in seconds (default: 0.0008)
addParameter(p,'showWaveforms', true, @islogical);
addParameter(p,'filtFreq',[500,8000], @isnumeric); % Band pass filter (default: 500Hz - 8000Hz)
addParameter(p,'keepWaveforms_filt', false, @islogical); % Keep all extracted filtered waveforms
addParameter(p,'keepWaveforms_raw', false, @islogical); % Keep all extracted raw waveforms
addParameter(p,'saveSummaryFigure',true,@islogical); % Interactive summary export
addParameter(p,'strictBadChannels',false,@islogical); % Propagate detector failures in managed stages
addParameter(p,'saveFig', false, @islogical); % Save figure with data
addParameter(p,'saveMat', true, @islogical); % Save estimated noise levels (not spikes)
addParameter(p,'extraLabel', '', @ischar); % Extra labels in figures
addParameter(p,'getBadChannelsFromDat', true, @islogical); % Determining any extra bad channels from noiselevel of .dat file

parse(p,varargin{:})

params = p.Results;
recording = ce.pipeline.waveformRecording(session);
ce.pipeline.validateWaveformSampling(params,recording);
rows = params.unitsToProcess;
if ~isvector(rows) || isempty(rows) || ~isreal(rows) || ...
        any(~isfinite(rows) | rows ~= fix(rows) | rows < 1 | rows > numel(spikes.times))
    error('ce:waveforms:InvalidUnits','unitsToProcess must contain positional indices into spikes.times.');
end
for row = reshape(rows,1,[])
    times = spikes.times{row};
    if isfield(spikes,'ts')
        if numel(spikes.ts) < row
            error('ce:waveforms:InvalidTimestamps','spikes.ts must contain each selected positional row.');
        end
        times = spikes.ts{row};
        if any(times ~= fix(times))
            error('ce:waveforms:InvalidTimestamps','spikes.ts must contain integer sample offsets.');
        end
        times = times./recording.sr;
    end
    if ~isnumeric(times) || ~isreal(times) || (~isempty(times) && ~isvector(times)) || any(~isfinite(times))
        error('ce:waveforms:InvalidTimestamps','Selected timestamps must be finite real vectors.');
    end
    if ~any(times > params.wfWin_sec/1.8 & times < recording.duration-params.wfWin_sec/1.8)
        error('ce:waveforms:NoEligibleSpikes','Unit row %d has no spikes inside the extraction margins.',row);
    end
end
if params.filtFreq(2) > recording.sr/2
    params.filtFreq(2) = recording.sr/2-1;
end
end
