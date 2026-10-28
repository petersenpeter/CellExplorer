function spikes = extractFromDat(spikes, session, varargin)
%EXTRACTFROMDAT Compatibility alias for ce.pipeline.extractWaveforms.
spikes = ce.pipeline.extractWaveforms(spikes,session,varargin{:});
end
