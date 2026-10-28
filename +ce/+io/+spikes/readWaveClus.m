function spikes = readWaveClus(clusteringpath_full)
% Extracted from loadSpikes (Peter Petersen); legacy format/units are preserved.
spikes = [];
UID = 1;
fileList = dir(fullfile(clusteringpath_full,'times_*.mat'));
fileList = {fileList.name};
for i = 1:numel(fileList)
    spike_data = load(fileList{i});
    spikes.sr = spike_data.par.sr;
    clusters = unique(spike_data.cluster_class(:,1));
    clusters = clusters(clusters>0);
    for j = 1:numel(clusters)
        idx = spike_data.cluster_class(:,1) == clusters(j);
        spikes.times{UID} = spike_data.cluster_class(idx,2)/1000;
        spikes.total(UID) = length(spikes.times{UID});
        spikes.cluID(UID) = clusters(j);
        spikes.filtWaveform{UID} = mean(spike_data.spikes(idx,:));
        spikes.filtWaveform_std{UID} = std(spike_data.spikes(idx,:));
        spikes.timeWaveform{UID} = -1000*spike_data.par.w_pre/spikes.sr+1000/spikes.sr:1000/spikes.sr:spike_data.par.w_post/spikes.sr*1000;
        spikes.peakVoltage(UID) = range(spikes.filtWaveform{UID}); % UNITS ?
        spikes.maxWaveformCh1(UID) = i;
        spikes.maxWaveformCh(UID) = i-1;
        spikes.shankID(UID) = 1;
        UID = UID + 1;
    end
end
end
