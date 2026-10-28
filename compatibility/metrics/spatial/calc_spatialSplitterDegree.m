function spatialSplitterDegree = calc_spatialSplitterDegree(a,b)
% By Peter Petersen
% Compatibility entry point; implementation: ce.metrics.calc_spatialSplitterDegree.
% Compatibility entry point. Implementation: ce.metrics.spatial.computeSplitterDegree.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = a; end
if nargin >= 2, ceArgs{end+1} = b; end
if nargout == 0
    ce.metrics.spatial.computeSplitterDegree(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.metrics.spatial.computeSplitterDegree(ceArgs{:});
    if nargout >= 1, spatialSplitterDegree = ceOutputs{1}; end
end
end
