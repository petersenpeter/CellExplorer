function waveforms_out = importNeurosuiteWaveforms(spikes,session,timeRestriction)
waveforms_out = ce.io.neurosuite.readWaveforms(spikes,session,timeRestriction);
ce.plotting.plotNeurosuiteWaveforms(waveforms_out);
end
