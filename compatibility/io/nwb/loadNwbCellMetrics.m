function cell_metrics = loadNwbCellMetrics(nwb_file)
% Generate cell_metrics from a nwb file (NeurodataWithoutBorder). Output is compatible with CellExplorer
% The nwb file should be generated from the cell_metrics using saveCellMetrics2nwb.m
%
% The format is described here:https://cellexplorer.org/datastructure/standard-cell-metrics/
%
% Example call:
% cell_metrics = loadNwbCellMetrics('file.nwb');
%
% Now you may run CellExplorer:
% cell_metrics = CellExplorer('metrics',cell_metrics);

% By Peter Petersen
% petersen.peter@gmail.com
% Last updated: 05-07-2021

% TODO
% nwb3.general_experimenter?
% Compatibility entry point. Implementation: ce.io.nwb.readCellMetrics.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = nwb_file; end
if nargout == 0
    ce.io.nwb.readCellMetrics(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.io.nwb.readCellMetrics(ceArgs{:});
    if nargout >= 1, cell_metrics = ceOutputs{1}; end
end
end
