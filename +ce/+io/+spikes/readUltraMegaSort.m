function spikes = readUltraMegaSort(clusteringpath_full)
% Extracted from loadSpikes (Peter Petersen); legacy format/units are preserved.
spikes = [];
% From the Neurophysics Lab at UCSD (Daniel N. Hill, Samar B. Mehta, David Kleinfeld)
fileList = dir(fullfile(clusteringpath_full,['times_raw_elec_CH*.mat']));
fileList = {fileList.name};
UID = 1;
for i_channel = 1:numel(fileList)
    ums2k_spikes = load(fullfile(clusteringpath_full,fileList{i_channel}),'spikes');
    ums2k_spikes = ums2k_spikes.spikes;
    for i = 1:size(ums2k_spikes.labels,1)
        if ums2k_spikes.labels(i,2) == 2 % Only good clusters are imported (labels == 2)
            spikes.cluID(UID) = ums2k_spikes.labels(i,1);
            idx = ums2k_spikes.assigns == spikes.cluID(UID);
            spikes.times{UID} = double(ums2k_spikes.spiketimes(idx))';
            if isfield(ums2k_spikes,'trials')
                spikes.trials{UID} = double(ums2k_spikes.trials(idx))';
            end
            spikes.filtWaveform{UID} = double(1000000*mean(ums2k_spikes.waveforms(idx,:)));
            spikes.filtWaveform_std{UID} = 1000000*std(ums2k_spikes.waveforms(idx,:));
            spikes.timeWaveform{UID} = [0:size(ums2k_spikes.waveforms,2)-1]/ums2k_spikes.params.Fs*1000 - ums2k_spikes.params.cross_time;
            spikes.peakVoltage(UID) = double(range(spikes.filtWaveform{UID}));
            spikes.maxWaveformCh(UID) = str2double(fileList{i_channel}(18:end-4))-1; % max waveform channel (index-0)
            spikes.maxWaveformCh1(UID) = str2double(fileList{i_channel}(18:end-4)); % max waveform channel (index-1)
            spikes.total(UID) = length(spikes.times{UID});
            spikes.shankID(UID) = spikes.maxWaveformCh1(UID); % Assigning shankID to the unit
            UID = UID+1;
        end
    end
end
spikes.processinginfo.params.WaveformsSource = 'ultramegasort2000';
end
