function file = resourceFile(name)
%RESOURCEFILE Resolve bundled atlas data independently of cwd and MATLAB path.
if ~ismember(name,{'brainGridData.npy','brainRegions_relational_tree.mat'})
    error('ce:data:UnknownAtlasResource','Unknown atlas resource: %s.',name);
end
file = fullfile(fileparts(mfilename('fullpath')),'resources',name);
end
