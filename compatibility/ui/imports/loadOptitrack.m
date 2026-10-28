function optitrack = loadOptitrack(varargin)
% Loads position tracking data from Optitrack (csv files) to CellExplorer behavior data container
% https://cellexplorer.org/datastructure/data-structure-and-format/#behavior
%
% Example calls
% optitrack = loadOptitrack('session',session)
% optitrack = loadOptitrack('basepath',basepath,'basename',basename,'filenames',filenames)
% theta_maze = loadOptitrack('session',session,'dataName','theta_maze')
% linear_track = loadOptitrack('session',session,'dataName','linear_track')
% open_field = loadOptitrack('session',session,'trackingEntry',2,'dataName','open_field') % files of session.behavioralTracking{2}
% Compatibility entry point. Implementation: ce.ui.imports.importOptitrack.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.ui.imports.importOptitrack(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.ui.imports.importOptitrack(ceArgs{:});
    if nargout >= 1, optitrack = ceOutputs{1}; end
end
end
