function [spikes,electrodeGroups] = readKlustaViewa(session,clusteringpath_full,basename,electrodeGroups)
% Extracted from loadSpikes (Peter Petersen); legacy format/units are preserved.
spikes = [];
disp('loadSpikes: Loading KlustaViewa data')
kwik_file = fullfile(clusteringpath_full, [basename, '.kwik']);
kwx_file = fullfile(clusteringpath_full, [basename, '.kwx']);
UID = 1;

if isnan(electrodeGroups)
    kwik_hdf5info = hdf5info(kwik_file);
    nElectrodeGroups = length(kwik_hdf5info.GroupHierarchy.Groups(2).Groups);
    electrodeGroups = 1:nElectrodeGroups;
end
for k = 1:length(electrodeGroups)
    electrodeGroup = electrodeGroups(k);
    spike_times   = double(hdf5read(kwik_file, ['/channel_groups/' num2str(electrodeGroup-1) '/spikes/time_samples']));
    recording_nb  = double(hdf5read(kwik_file, ['/channel_groups/' num2str(electrodeGroup-1) '/spikes/recording']));
    cluster_index = double(hdf5read(kwik_file, ['/channel_groups/' num2str(electrodeGroup-1) '/spikes/clusters/main']));
    if exist(fullfile(clusteringpath_full, [basename, '.kwx']),'file')
        waveforms = double(hdf5read(kwik_file, ['/channel_groups/' num2str(electrodeGroup-1) '/waveforms_filtered']));
    end
    clusters = unique(cluster_index);
    tol_samples = session.extracellular.sr*5e-4; % 0.5 ms tolerance in timestamp units
    for i = 1:length(clusters(:))
        cluster_type = double(hdf5read(kwik_file, ['/channel_groups/' num2str(electrodeGroup-1) '/clusters/main/' num2str(clusters(i)),'/'],'cluster_group'));
        if cluster_type == 2
            indexes{UID} = UID*ones(sum(cluster_index == clusters(i)),1);
            spikes.ts{UID} = spike_times(cluster_index == clusters(i))+recording_nb(cluster_index == clusters(i))*40*40000;
            [spikes.ts{UID},~] = uniquetol(spikes.ts{UID},tol_samples,'DataScale',1); % unique values within tol (<= 0.8ms)
            spikes.times{UID} = spikes.ts{UID}/session.extracellular.sr;
            spikes.total(UID) = sum(cluster_index == clusters(i));
            spikes.shankID(UID) = electrodeGroup;
            spikes.cluID(UID) = clusters(i);
            if exist(kwx_file,'file')
                spikes.filtWaveform_all{UID} = mean(waveforms(:,:,cluster_index == clusters(i)),3);
                spikes.filtWaveform_all_std{UID} = permute(std(permute(waveforms(:,:,cluster_index == clusters(i)),[3,1,2])),[2,3,1]);
            end
            UID = UID+1;
        end
    end
end

% Loading sebastienroyer's data format
end
