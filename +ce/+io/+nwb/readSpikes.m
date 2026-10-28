function spikes = readSpikes(session)
% Extracted from loadSpikes (Peter Petersen); legacy format/units are preserved.
spikes = [];
disp('loadSpikes: Loading NWB data')
nwb_file = fullfile(session.general.basePath,[session.general.name,'.nwb']);
info = h5info(nwb_file);
fieldsToExtract = {'PT_ratio','amplitude','amplitude_cutoff','cluster_id','cumulative_drift','d_prime','firing_rate','id','isi_violations','isolation_distance','l_ratio','local_index','max_drift','nn_hit_rate','nn_miss_rate', ...
    'peak_channel_id','presence_ratio','quality','recovery_slope','repolarization_slope','silhouette_score','snr','spike_amplitudes','spike_amplitudes_index','spike_times','spike_times_index','spread','velocity_above',...
    'velocity_below','waveform_duration','waveform_halfwidth','waveform_mean','waveform_mean_index'};

for i = 1:numel(fieldsToExtract)
    disp(['Loading ' fieldsToExtract{i},' (',num2str(i),'/',num2str(numel(fieldsToExtract)),')'])
    if strcmp(fieldsToExtract{i},'spike_times')
        spike_data = h5read(nwb_file,['/units/','spike_times']);
        spike_data_index = h5read(nwb_file,['/units/','spike_times_index']);
        spikes.total = double([spike_data_index(1);diff(spike_data_index)]);
        index = [0;spike_data_index];
        for j = 1:numel(spike_data_index)
            spikes.times{j} = spike_data(index(j)+1:index(j+1));
        end
    elseif strcmp(fieldsToExtract{i},'spike_amplitudes')
        spike_data = h5read(nwb_file,['/units/','spike_amplitudes']);
        spike_data_index = h5read(nwb_file,['/units/','spike_amplitudes_index']);
        index = [0;spike_data_index];
        for j = 1:numel(spike_data_index)
            spikes.amplitudes{j} = spike_data(index(j)+1:index(j+1));
        end
    elseif strcmp(fieldsToExtract{i},'waveform_mean')
        spike_data = h5read(nwb_file,['/units/','waveform_mean']);
        spike_data_index = h5read(nwb_file,['/units/','waveform_mean_index']);
        index = [0;spike_data_index];
        for j = 1:numel(spike_data_index)
            spikes.waveform_mean{j} = spike_data(:,index(j)+1:index(j+1));
            spikes.waveform_mean_filt{j} = spikes.waveform_mean{j};
        end
    elseif any(strcmp(fieldsToExtract{i},{'spike_times_index','waveform_mean_index','spike_amplitudes_index'}))
        % disp('Not imported')
    elseif strcmp(fieldsToExtract{i},'cluster_id')
        spikes.cluID = double(h5read(nwb_file,['/units/',fieldsToExtract{i}]))';
    elseif  strcmp(fieldsToExtract{i},'amplitude')
        spikes.peakVoltage = h5read(nwb_file,['/units/',fieldsToExtract{i}]);
    elseif strcmp(fieldsToExtract{i},'peak_channel_id')
        % maxWaveformCh
        electrode_channel_id = double(h5read(nwb_file,'/general/extracellular_ephys/electrodes/id'));
        peak_channel_id = double(h5read(nwb_file,['/units/','peak_channel_id']));
        for j = 1:numel(peak_channel_id)
            spikes.maxWaveformCh1(j) = find(peak_channel_id(j) == electrode_channel_id);
        end
        spikes.maxWaveformCh = spikes.maxWaveformCh1-1;
        spikes.peak_channel_id = peak_channel_id';
    else
        fieldData =  h5read(nwb_file,['/units/',fieldsToExtract{i}]);
        if isnumeric(fieldData)
            spikes.(fieldsToExtract{i}) = fieldData';
        else
            spikes.(fieldsToExtract{i}) = fieldData;
        end
    end
end

spikes.numcells = numel(spikes.times);

spikes.processinginfo.params.WaveformsSource = 'nwb';

% Flipping dimensions on fields if necessary
spikesFields = fieldnames(spikes);
for j = 1:numel(spikesFields)
    if size(spikes.(spikesFields{j})) == [spikes.numcells,1]
        spikes.(spikesFields{j}) = spikes.(spikesFields{j})';
    end
end
end
