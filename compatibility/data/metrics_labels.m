function labels = metrics_labels(list_metrics)
% Name and units of standard cell metrics
% Compatibility entry point. Implementation: ce.data.getMetricLabels.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = list_metrics; end
if nargout == 0
    ce.data.getMetricLabels(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.data.getMetricLabels(ceArgs{:});
    if nargout >= 1, labels = ceOutputs{1}; end
end
end
