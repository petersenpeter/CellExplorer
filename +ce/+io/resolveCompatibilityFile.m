function file = resolveCompatibilityFile(name,repositoryRoot)
%RESOLVECOMPATIBILITYFILE Locate state/resources across the folder rename.
% Prefer compatibility; retain access to untracked files left in calc_CellMetrics
% by an existing installation. Resolving a path never creates or moves files.
if nargin < 2
    repositoryRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
end
if ~ismember(name,{'last_preferences_CellExplorer.mat','data_NeuroScope2.mat','ce_ProbSynMat.mat'})
    error('ce:io:UnknownCompatibilityFile','Unsupported compatibility file: %s',name);
end
file = fullfile(repositoryRoot,'compatibility',name);
previous = fullfile(repositoryRoot,'calc_CellMetrics',name);
if ~isfile(file) && isfile(previous)
    file = previous;
end
end
