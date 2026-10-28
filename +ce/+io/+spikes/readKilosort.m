function spikes = readKilosort(session,clusteringpath_full)
% Extracted from loadSpikes (Peter Petersen); legacy format/units are preserved.
spikes = [];
disp('loadSpikes: Loading KiloSort data (the rez.mat file)')
if exist(fullfile(clusteringpath_full, 'rez.mat'),'file')
    load(fullfile(clusteringpath_full, 'rez.mat'))
%                 temp = find(rez.connected);
%                 peak_channel = temp(peak_channel);
%                 clear temp
else
    error('rez.mat file does not exist')
end

if size(rez.st3,2)>4
    spikeClusters = uint32(1+rez.st3(:,5));
    spike_cluster_index = uint32(spikeClusters-1); % -1 for zero indexing
else
    spikeTemplates = uint32(rez.st3(:,2));
    spike_cluster_index = uint32(spikeTemplates-1); % -1 for zero indexing
end

spike_times = uint64(rez.st3(:,1));
spike_amplitudes = rez.st3(:,3);
spike_clusters = unique(spike_cluster_index);

UID = 1;
tol_ms = session.extracellular.sr/1100; % 1 ms tolerance in timestamp units
for i = 1:length(spike_clusters)
    spikes.ids{UID} = find(spike_cluster_index == spike_clusters(i));
    tol = tol_ms/max(double(spike_times(spikes.ids{UID}))); % unique values within tol (=within 1 ms)
    [spikes.ts{UID},ind_unique] = uniquetol(double(spike_times(spikes.ids{UID})),tol);
    spikes.ids{UID} = spikes.ids{UID}(ind_unique);
    spikes.times{UID} = spikes.ts{UID}/session.extracellular.sr;
    spikes.cluID(UID) = spike_clusters(i);
    spikes.total(UID) = length(spikes.ts{UID});
    spikes.amplitudes{UID} = double(spike_amplitudes(spikes.ids{UID}));
    [~,spikes.maxWaveformCh1(UID)] = max(abs(rez.U(:,rez.iNeigh(1,spike_clusters(i)),1)));
    UID = UID+1;
end
end
