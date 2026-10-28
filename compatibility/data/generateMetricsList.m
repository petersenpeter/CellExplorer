function [list_metrics,ia] = generateMetricsList(cell_metrics,fieldType,preselectedList)

% Compatibility entry point. Implementation: ce.data.listMetrics.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = cell_metrics; end
if nargin >= 2, ceArgs{end+1} = fieldType; end
if nargin >= 3, ceArgs{end+1} = preselectedList; end
if nargout == 0
    ce.data.listMetrics(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.data.listMetrics(ceArgs{:});
    if nargout >= 1, list_metrics = ceOutputs{1}; end
    if nargout >= 2, ia = ceOutputs{2}; end
end
end
