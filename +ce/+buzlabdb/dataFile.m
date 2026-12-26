function file = dataFile(name)
%DATAFILE Full path of a data file kept with the Buzsaki lab database tools.
%   file = ce.buzlabdb.dataFile('db_metadata_model.mat')
% db_metadata_model.mat holds the pick lists of the session editor (probes, optic
% fibers, suppliers, species, strains); db_cell_metrics_session_list.mat the list
% of sessions with reference cell metrics. Both are snapshots of the database.
file = fullfile(fileparts(mfilename('fullpath')),name);
end
