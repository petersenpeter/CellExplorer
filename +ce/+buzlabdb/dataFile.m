function file = dataFile(name)
%DATAFILE Full path of a data file kept with the Buzsaki lab database tools.
%   file = ce.buzlabdb.dataFile('db_metadata_model.mat')
% db_metadata_model.mat holds the probe and optic fiber lists the session editor
% falls back to when the BrainSTEM catalog has never been read on this computer
% (see ce.brainstem.catalog); db_cell_metrics_session_list.mat the list of sessions
% with reference cell metrics. Both are snapshots of the database.
file = fullfile(fileparts(mfilename('fullpath')),name);
end
