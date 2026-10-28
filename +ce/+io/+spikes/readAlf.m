function spikes = readAlf(session)
% Extracted from loadSpikes (Peter Petersen); legacy format/units are preserved.
spikes = [];
disp('loadSpikes: Loading ALF npy data')
% Format described here: https://github.com/nsteinme/steinmetz-et-al-2019/wiki/data-files
clusters_phy_annotation = readNPY(fullfile(session.general.basePath,'clusters._phy_annotation.npy')); % 0:noise,1:mua,2:good,3:other. all units >1 are accepted
clusters_depths = readNPY(fullfile(session.general.basePath,'clusters.depths.npy')); % What is this?
clusters_peakChannel = readNPY(fullfile(session.general.basePath,'clusters.peakChannel.npy')); % 1-indexed?
clusters_probes = readNPY(fullfile(session.general.basePath,'clusters.probes.npy'));
clusters_originalIDs = readNPY(fullfile(session.general.basePath,'clusters.originalIDs.npy'));
clusters_templateWaveforms = 200*readNPY(fullfile(session.general.basePath,'clusters.templateWaveforms.npy')); % units?  % Channels sorted by amplitude
clusters_templateWaveformChans = readNPY(fullfile(session.general.basePath,'clusters.templateWaveformChans.npy'));   % Channel sorting

spikes_amps = readNPY(fullfile(session.general.basePath,'spikes.amps.npy'));
spikes_clusters = readNPY(fullfile(session.general.basePath,'spikes.clusters.npy'));
spikes_depths = readNPY(fullfile(session.general.basePath,'spikes.depths.npy'));
spikes_times = readNPY('spikes.times.npy');

clusters = unique(spikes_clusters);
for iCluster = 1:numel(clusters)
    idx = spikes_clusters == clusters(iCluster);
    spikes.times{iCluster} = spikes_times(idx);
    spikes.amplitudes{iCluster} = spikes_amps(idx);
    spikes.depths{iCluster} = spikes_depths(idx);
    spikes.total(iCluster) = sum(idx);
end
spikes.cluID = clusters_originalIDs';
spikes.phy_annotation = clusters_phy_annotation';
spikes.shankID = clusters_probes'+1;
spikes.maxWaveformCh1 = clusters_peakChannel';
spikes.maxWaveformCh = clusters_peakChannel'-1;

spikes.filtWaveform_all = permute(num2cell(permute(clusters_templateWaveforms,[3,2,1]),[1,2]),[3,2,1])';
spikes.probe = clusters_probes+1;
probes = unique(clusters_probes+1);
nChannelsPerProbe = cellfun(@numel, session.extracellular.electrodeGroups.channels);
nChannelsPerProbe = cumsum([0,nChannelsPerProbe]);
if any(clusters_templateWaveformChans(:) > nChannelsPerProbe(2))
    warning('loadSpikes: ALF npy data: Some waveform channels are not aligned correctly')
end
clusters_templateWaveformChans = rem(clusters_templateWaveformChans,nChannelsPerProbe(2));
for i = 1:length(probes)
    clusters_templateWaveformChans(spikes.probe==probes(i),:) = clusters_templateWaveformChans(spikes.probe==probes(i),:) + nChannelsPerProbe(probes(i));
end
spikes.channels_all = num2cell(clusters_templateWaveformChans+1,2);
spikes.filtWaveform = cellfun(@(X) X(1,:),spikes.filtWaveform_all,'UniformOutput', false);
spikes.timeWaveform = cellfun(@(X) ([1:length(X)]-length(X)/2)*1000/session.extracellular.sr,spikes.filtWaveform,'UniformOutput', false);
spikes.timeWaveform_all = spikes.timeWaveform;
spikes.peakVoltage = cell2mat(cellfun(@(X) range(X(1,:)) ,spikes.filtWaveform_all,'UniformOutput', false))';
spikes.maxWaveform_all = spikes.channels_all;

spikesFields = fieldnames(spikes);
badCells = clusters_phy_annotation<2;
spikes.numcells = numel(spikes.times);
for j = 1:numel(spikesFields)
    % Flipping dimensions on fields if necessary
    if size(spikes.(spikesFields{j})) == [spikes.numcells,1]
        spikes.(spikesFields{j}) = spikes.(spikesFields{j})';
    end
    % Taking out bad units
    if size(spikes.(spikesFields{j})) == [1,spikes.numcells]
        spikes.(spikesFields{j})(badCells) = [];
    end
end

% No waveforms are extracted from the raw file at this point
spikes.processinginfo.params.WaveformsSource = 'kilosort template';
spikes.processinginfo.params.WaveformsFiltFreq = 500;
end
