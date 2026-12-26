function file = catalogFile
%CATALOGFILE Where the copy of the BrainSTEM catalog is saved: the MATLAB preferences folder.
% CELLEXPLORER_BRAINSTEM_CATALOG_FILE names another file, for a shared computer or for tests.
file = getenv('CELLEXPLORER_BRAINSTEM_CATALOG_FILE');
if isempty(file), file = fullfile(prefdir,'cellexplorer_brainstem_catalog.mat'); end
end
