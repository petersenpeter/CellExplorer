function plotNeurosuiteWaveforms(data)
SpikeWaveforms=data.filtWaveform;
figure, plot(SpikeWaveforms'), title('Waveforms')
