function nwb = saveCellMetrics2nwb(cell_metrics,nwb_file)
% Saves cell_metrics to a nwb file from a cell_metrics JSON file. Output is compatible with CellExplorer
% The format is described here:https://cellexplorer.org/datastructure/standard-cell-metrics/
%
% Learn more about CellExplorer at https://CellExplorer.org/
%
% Example call:
% nwb = saveCellMetrics2nwb(cell_metrics,'filename.nwb');

% By Peter Petersen
% petersen.peter@gmail.com
% Last updated: 06-07-2021
% Original script by Ben Dichter

% nwb_file = [cell_metrics.general.basename,'.cellmetrics.nwb'];

% Generating a nwb extension from a yaml file for handling a subset of the metadata (located in +ce/+io/+nwb/resources)
% Compatibility entry point. Implementation: ce.io.nwb.writeCellMetrics.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = cell_metrics; end
if nargin >= 2, ceArgs{end+1} = nwb_file; end
if nargout == 0
    ce.io.nwb.writeCellMetrics(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.io.nwb.writeCellMetrics(ceArgs{:});
    if nargout >= 1, nwb = ceOutputs{1}; end
end
end
