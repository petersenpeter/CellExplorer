function IsolDist = IsolationDistance(Fet, ClusterSpikes, m)
% IsolDist = IsolationDistance(Fet, ClusterSpikes, m)
%
% Isolation Distance
% Measure of cluster quality
%add
% Inputs:   Fet:           N by D array of feature vectors (N spikes, D dimensional feature space)
%           ClusterSpikes: Index into Fet which lists spikes from the cell whose quality is to be evaluated.
%           m:             squared mahalanobis distances, default is to
%                          calculate them directly
%
% Created by Ken Harris (Schmitzer-Torbert et al., 2005)
% edited by David Tingley 2017 to calculate IsoDist for clusters with > 1/2
% of all spikes


% find # of spikes in this cluster
% Compatibility entry point. Implementation: ce.metrics.quality.computeIsolationDistance.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = Fet; end
if nargin >= 2, ceArgs{end+1} = ClusterSpikes; end
if nargin >= 3, ceArgs{end+1} = m; end
if nargout == 0
    ce.metrics.quality.computeIsolationDistance(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.metrics.quality.computeIsolationDistance(ceArgs{:});
    if nargout >= 1, IsolDist = ceOutputs{1}; end
end
end
