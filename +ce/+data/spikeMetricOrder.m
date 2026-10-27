function [metricToSpike,spikeToMetric]=spikeMetricOrder(spikes,metrics)
%SPIKEMETRICORDER Explicit row mapping without modifying either source.
% Internal spindices indices are rows, not external UIDs or sorter cluster IDs.
if ~isfield(spikes,'UID') || ~isfield(metrics,'UID')
    error('ce:data:SpikeMetricIdentity','Spikes and metrics must both identify their UIDs.');
end
metricToSpike=ce.data.cellIdentityOrder(struct('UID',spikes.UID),struct('UID',metrics.UID),'Spikes and metrics');
[~,spikeToMetric]=sort(metricToSpike);
n=numel(metricToSpike);
if numel(spikes.times)~=n || spikes.numcells~=n || metrics.general.cellCount~=n
    error('ce:data:SpikeMetricIdentity','Cell arrays and declared counts disagree with identity.');
end
if isfield(spikes,'cluID') || isfield(metrics,'cluID')
    check('cluID');
    % Neurosuite can repeat cluster numbers across shanks. UID maps the rows;
    % (shankID,cluID) verifies their namespace rather than assuming global IDs.
    if isfield(spikes,'shankID') && isfield(metrics,'shankID')
        check('shankID');
        pairs=[spikes.shankID(:),spikes.cluID(:)];
    else
        pairs=spikes.cluID(:);
    end
    if size(unique(pairs,'rows'),1)~=n
        error('ce:pipeline:CellImportIdentity','Duplicate cluster IDs need matching, unambiguous shank identities.');
    end
end
if ~strcmp(ce.pipeline.spikeSortingRevision(spikes),ce.data.metricSortingRevision(metrics))
    error('ce:data:SpikeMetricRevision','Spikes and metrics have different sorting revisions; reload matching sources.');
end
    function check(key)
        if ~isfield(spikes,key) || ~isfield(metrics,key)
            error('ce:pipeline:CellImportIdentity','Both sources must supply %s.',key);
        end
        a=spikes.(key); b=metrics.(key);
        if ~isnumeric(a) || ~isnumeric(b) || ~isreal(a) || ~isreal(b) || ...
                ~isvector(a) || ~isvector(b) || numel(a)~=n || numel(b)~=n || ...
                any(~isfinite(a)) || any(~isfinite(b)) || ~isequal(reshape(a(metricToSpike),[],1),b(:))
            error('ce:pipeline:CellImportIdentity','%s disagrees with the UID mapping.',key);
        end
    end
end
