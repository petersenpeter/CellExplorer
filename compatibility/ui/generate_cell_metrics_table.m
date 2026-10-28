function generate_cell_metrics_table(cell_metrics,UIDs)
% Generates a table with the full list of metrics (rows=cells, columns=metrics). Function is part of CellExplorer (https://cellexplorer.org/)
% Compatibility entry point. Implementation: ce.ui.showMetricTable.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = cell_metrics; end
if nargin >= 2, ceArgs{end+1} = UIDs; end
ce.ui.showMetricTable(ceArgs{:});
end
