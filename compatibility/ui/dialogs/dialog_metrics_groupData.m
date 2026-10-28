function [cell_metrics,UI,ClickedCells] = dialog_metrics_groupData(cell_metrics,UI)

% Compatibility entry point. Implementation: ce.ui.dialogs.editMetricGroups.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = cell_metrics; end
if nargin >= 2, ceArgs{end+1} = UI; end
if nargout == 0
    ce.ui.dialogs.editMetricGroups(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.ui.dialogs.editMetricGroups(ceArgs{:});
    if nargout >= 1, cell_metrics = ceOutputs{1}; end
    if nargout >= 2, UI = ceOutputs{2}; end
    if nargout >= 3, ClickedCells = ceOutputs{3}; end
end
end
