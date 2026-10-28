function tSNE_metrics = tSNE_from_CellMetrics(cell_metrics,preferences,ce_waitbar,subset)
% Default preferences
    % tSNE representation
% Compatibility entry point. Implementation: ce.ui.computeMetricEmbedding.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = cell_metrics; end
if nargin >= 2, ceArgs{end+1} = preferences; end
if nargin >= 3, ceArgs{end+1} = ce_waitbar; end
if nargin >= 4, ceArgs{end+1} = subset; end
if nargout == 0
    ce.ui.computeMetricEmbedding(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.ui.computeMetricEmbedding(ceArgs{:});
    if nargout >= 1, tSNE_metrics = ceOutputs{1}; end
end
end
