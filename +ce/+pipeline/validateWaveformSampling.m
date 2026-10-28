function validateWaveformSampling(params, recording)
%VALIDATEWAVEFORMSAMPLING Reject impossible requests before sampling or output.
if ~positiveScalar(params.nPull) || params.nPull ~= fix(params.nPull)
    error('ce:waveforms:InvalidSampleCount','nPull must be a positive integer.');
end
if ~positiveScalar(params.wfWin_sec) || round(params.wfWin_sec*recording.sr/2) < 1
    error('ce:waveforms:InvalidWindow','wfWin_sec must define a positive sample window.');
end
if recording.duration <= 2*params.wfWin_sec/1.8
    error('ce:waveforms:RecordingTooShort','Recording is too short for the requested window and edge margin.');
end
if ~isnumeric(params.filtFreq) || ~isreal(params.filtFreq) || numel(params.filtFreq) ~= 2
    error('ce:waveforms:InvalidFilter','filtFreq must contain two real cutoff values.');
end
if isfield(params,'wfWinKeep')
    halfWidth = round(params.wfWin_sec*recording.sr/2);
    if ~positiveScalar(params.wfWinKeep) || ceil(1.5*params.wfWinKeep*recording.sr) >= halfWidth
        error('ce:waveforms:InvalidWindow','The retained waveform windows must fit inside the extraction window.');
    end
end
end

function yes = positiveScalar(value)
yes = isnumeric(value) && isreal(value) && isscalar(value) && isfinite(value) && value > 0;
end
