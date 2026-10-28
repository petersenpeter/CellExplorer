function spikes = readRoyer(session,clusteringpath_full,basename)
% Extracted from loadSpikes (Peter Petersen); legacy format/units are preserved.
spikes = [];
temp = load(fullfile(clusteringpath_full,[basename,'.mat']));
cluster_index = temp.spk.g;
cluster_timestamps = temp.spk.t;
clusters = unique(cluster_index);
for i = 1:length(clusters)
    spikes.ts{i} = cluster_timestamps(find(cluster_index == clusters(i)));
    spikes.times{i} = spikes.ts{i}/session.extracellular.sr;
    spikes.total(i) = length(spikes.times{i});
    spikes.cluID(i) = clusters(i);
    spikes.filtWaveform_all{i}  = temp.spkinfo.waveform(:,:,i);
end
end
