function spikes = readSpykingCircus(session,clusteringpath_full,basename)
% Extracted from loadSpikes (Peter Petersen); legacy format/units are preserved.
spikes = [];
disp('loadSpikes: Loading SpyKING CIRCUS data')
% Required file: basename.result.hdf5
% Extracts spike times and amplitudes

nwb_file1 = fullfile(clusteringpath_full,[basename '.result-merged.hdf5']);
nwb_file2 = fullfile(clusteringpath_full,[basename '.result.hdf5']);
if exist(nwb_file1,'file')
    nwb_file = nwb_file1;
else
    nwb_file = nwb_file2;
end
info = h5info(nwb_file);
template_names = {info.Groups(1).Datasets.Name};
nCells = numel(template_names);
for i = 1:nCells
    spikes_times = h5read(nwb_file,['/spiketimes/',template_names{i}]);
    spikes.times{i} = double(spikes_times(1,:)')/session.extracellular.sr;
    amplitudes = h5read(nwb_file,['/amplitudes/',template_names{i}]);
    spikes.amplitudes{i} = double(amplitudes(1,:)');
    spikes.cluID(i) = i;
    spikes.total(i) = length(spikes.times{i});
end
end
