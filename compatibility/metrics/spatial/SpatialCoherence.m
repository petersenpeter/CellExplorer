function [SpatialCoh,SpatialCohP] = SpatialCoherence(counts)
% Spatial Coherence
% Compatibility entry point. Implementation: ce.metrics.spatial.computeCoherence.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = counts; end
if nargout == 0
    ce.metrics.spatial.computeCoherence(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.metrics.spatial.computeCoherence(ceArgs{:});
    if nargout >= 1, SpatialCoh = ceOutputs{1}; end
    if nargout >= 2, SpatialCohP = ceOutputs{2}; end
end
end
