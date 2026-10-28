function cell_metrics = loadJsonCellMetrics(json_file)
% Loads cell_metrics to a Matlab struct from a cell_metrics JSON file. Output is compatible with CellExplorer
    % The format is described here:https://cellexplorer.org/datastructure/standard-cell-metrics/
    %
    % Learn more about CellExplorer at https://CellExplorer.org/
    %
    % Example call:
    % cell_metrics = loadJsonCellMetrics('cell_metrics.json');
    %
    % Now you can run CellExplorer:
    % cell_metrics = CellExplorer('metrics',cell_metrics);

    % By Peter Petersen
    % petersen.peter@gmail.com
    % Last updated: 18-06-2021

    % Load and decode json content
    % json_file = 'cell_metrics.json';
% Compatibility entry point. Implementation: ce.io.readJsonCellMetrics.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = json_file; end
if nargout == 0
    ce.io.readJsonCellMetrics(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.io.readJsonCellMetrics(ceArgs{:});
    if nargout >= 1, cell_metrics = ceOutputs{1}; end
end
end
