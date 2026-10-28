function [tableData,columnname] = buildMetricsTable(cell_metrics,fields,rowIndices)
%BUILDMETRICSTABLE Build table data from explicit positional cell rows.
% rowIndices are file-order indices, not session UIDs.
labels = ce.data.getMetricLabels(fields);
    columnname = {};
    tableData = {};
    if nargin < 3
        rowIndices = 1:cell_metrics.general.cellCount;
    end
    k = 1;

    for i = 1:numel(fields)
        if isnumeric(cell_metrics.(fields{i})) && ~all(isnan(cell_metrics.(fields{i})))
            tableData.(fields{i}) = cell_metrics.(fields{i})(rowIndices)';
            columnname{k} = labels.(fields{i});
            k = k + 1;
        elseif  iscell(cell_metrics.(fields{i}))
            tableData.(fields{i}) = cell_metrics.(fields{i})(rowIndices)';
            columnname{k} = labels.(fields{i});
            k = k + 1;
        end
    end
    if ~isempty(tableData)
        tableData = struct2table(tableData);
    end
end
