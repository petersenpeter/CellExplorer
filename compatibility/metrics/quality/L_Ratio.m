function [L, Lratio, df] = L_Ratio(Fet, ClusterSpikes, m)
% [L, Lratio] = L_Ratio(Fet, ClusterSpikes)
%
% L-ratio
% Measure of cluster quality
%
% Inputs:   Fet:           N by D array of feature vectors (N spikes, D dimensional feature space)
%           ClusterSpikes: Index into Fet which lists spikes from the cell whose quality is to be evaluated.
%           m:             squared mahalanobis distances, default is to
%                          calculate them directly

% find # of spikes in this cluster
% Compatibility entry point. Implementation: ce.metrics.quality.computeLRatio.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = Fet; end
if nargin >= 2, ceArgs{end+1} = ClusterSpikes; end
if nargin >= 3, ceArgs{end+1} = m; end
if nargout == 0
    ce.metrics.quality.computeLRatio(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.metrics.quality.computeLRatio(ceArgs{:});
    if nargout >= 1, L = ceOutputs{1}; end
    if nargout >= 2, Lratio = ceOutputs{2}; end
    if nargout >= 3, df = ceOutputs{3}; end
end
end
