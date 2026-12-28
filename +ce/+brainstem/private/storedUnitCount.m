function count = storedUnitCount(session)
%STOREDUNITCOUNT Number of units of a session, read from the files a processing run saved.
% The cell metrics file first (cell_metrics.general.cellCount), then the spikes
% file (spikes.numcells), where that one holds the units labelled good of every
% electrode group and no raw clusters. [] when neither file says. A file saved in the HDF5 format is read
% without loading its data.
count = [];
general = struct; if isfield(session,'general') && isstruct(session.general), general = session.general; end
folder = textValue(general,'basePath'); name = textValue(general,'name');
if isempty(folder) || isempty(name), return; end
try
    file = fullfile(folder,[name,'.cell_metrics.cellinfo.mat']);
    if isfile(file)
        count = quick(file,'/cell_metrics/general/cellCount');
        if isempty(count)
            loaded = load(file,'cell_metrics');
            count = loaded.cell_metrics.general.cellCount;
        end
    end
    file = fullfile(folder,[name,'.spikes.cellinfo.mat']);
    if isempty(count) && isfile(file)
        loaded = load(file,'spikes'); spikes = loaded.spikes;
        whole = true;
        if isfield(spikes,'processinginfo') && isfield(spikes.processinginfo,'params')
            params = spikes.processinginfo.params;
            whole = ~(isfield(params,'raw_clusters') && any(params.raw_clusters)) ...
                && ~(isfield(params,'electrodeGroups') && ~all(isnan(params.electrodeGroups(:)))) ...
                && ~(isfield(params,'labelsToRead') && ~isequal(params.labelsToRead,{'good'}));
        end
        if whole, count = spikes.numcells; end
    end
catch
    count = [];
end
if ~(isnumeric(count) && isscalar(count) && isfinite(count) && count >= 0 && count == fix(count)), count = []; else, count = double(count); end
end

function value = quick(file,location)
value = [];
try
    value = double(h5read(file,location));
catch
end
end
