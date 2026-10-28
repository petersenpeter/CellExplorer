function spikes = readMclust(session,clusteringpath_full)
% Extracted from loadSpikes (Peter Petersen); legacy format/units are preserved.
spikes = [];
disp('loadSpikes: Loading MClust data')
UID = 0;
fileList = dir(fullfile(clusteringpath_full,'TT*.mat'));
fileList = {fileList.name};
fileList(contains(fileList,'_')) = [];
if exist(fullfile(clusteringpath_full,'timestamps.npy'),'file')
    % This is specific for open ephys system where time zero does not occur with the recording start
    % The timestamps.npy must be located with the spike sorted data
    open_ephys_timestamps = readNPY(fullfile(clusteringpath_full,'timestamps.npy'));
end
for iTetrode = 1:numel(fileList)
    disp(['Loading tetrode ' num2str(iTetrode) '/' num2str(numel(fileList)) ])
    tetrodeData = load(fullfile(clusteringpath_full,fileList{iTetrode}));
    if exist(fullfile(clusteringpath_full,[fileList{iTetrode}(1:end-4),'.clusters']),'file')
        clusterData = load(fullfile(clusteringpath_full,[fileList{iTetrode}(1:end-4),'.clusters']),'-mat');
        timeStampData = load(fullfile(clusteringpath_full,[fileList{iTetrode}(1:end-4),'_Time.fd']),'-mat');
        energyData = load(fullfile(clusteringpath_full,[fileList{iTetrode}(1:end-4),'_Energy.fd']),'-mat');
        amplitudeData = load(fullfile(clusteringpath_full,[fileList{iTetrode}(1:end-4),'_Amplitude.fd']),'-mat');

        for i = 1:numel(clusterData.MClust_Clusters)
            UID = UID +1;
            if exist('open_ephys_timestamps','var')
                % Again, specific to open ephys
                spikes.ts{UID} = round(tetrodeData.TimeStamps(clusterData.MClust_Clusters{i}.myPoints)*session.extracellular.sr)-double(open_ephys_timestamps(1));
            end
            spikes.times{UID} = tetrodeData.TimeStamps(clusterData.MClust_Clusters{i}.myPoints);
            spikes.shankID(UID) = iTetrode;
            spikes.cluID(UID) = i;
            spikes.total(UID) = length(spikes.times{UID});
            spikes.filtWaveform_all{UID} = permute(mean(tetrodeData.WaveForms(clusterData.MClust_Clusters{i}.myPoints,:,:)),[3,2,1])';
            spikes.channels_all{UID} = session.extracellular.electrodeGroups.channels{iTetrode};
            [~,index1] = max(max(spikes.filtWaveform_all{UID}') - min(spikes.filtWaveform_all{UID}'));
            spikes.maxWaveformCh(UID) = session.extracellular.electrodeGroups.channels{iTetrode}(index1)-1; % index 0;
            spikes.maxWaveformCh1(UID) = session.extracellular.electrodeGroups.channels{iTetrode}(index1); % index 1;
            spikes.filtWaveform{UID} = spikes.filtWaveform_all{UID}(index1,:);
            spikes.peakVoltage(UID) = max(spikes.filtWaveform{UID}) - min(spikes.filtWaveform{UID});

            % Incorporating extra fields from MClust from the channel with largest amplitude
            spikes.energy{UID} = energyData.FeatureData(clusterData.MClust_Clusters{i}.myPoints,index1);
            spikes.amplitude{UID} = amplitudeData.FeatureData(clusterData.MClust_Clusters{i}.myPoints,index1);
        end
    end
end
spikes.processinginfo.params.WaveformsSource = 'spk files';
end
