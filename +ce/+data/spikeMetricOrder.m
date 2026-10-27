function [metricToSpike,spikeToMetric]=spikeMetricOrder(spikes,metrics)
%SPIKEMETRICORDER Explicit row mapping without modifying either source.
% Internal spindices indices are rows, not external UIDs or sorter cluster IDs.
if ~isfield(spikes,'UID') || ~isfield(metrics,'UID')
    error('ce:data:SpikeMetricIdentity','Spikes and metrics must both identify their UIDs.');
end
metricToSpike=ce.data.cellIdentityOrder(spikes,metrics,'Spikes and metrics');
% Check fields supplied only by metrics too, rather than silently ignoring them.
spikeToMetric=ce.data.cellIdentityOrder(metrics,spikes,'Metrics and spikes');
if numel(spikes.times)~=numel(metricToSpike) || ...
        spikes.numcells~=numel(metricToSpike) || metrics.general.cellCount~=numel(metricToSpike)
    error('ce:data:SpikeMetricIdentity','Cell arrays and declared counts disagree with identity.');
end
end
