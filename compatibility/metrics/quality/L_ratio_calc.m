function [L_ratio,L_ratio_accepted] = L_ratio_calc(features,cluster_index,cluster_ids)
% L_ratio_calc
% By Peter Petersen (petersen.peter@gmail.com)
% Calculates the L_ratio for specified cluster

% Inputs:
% features: feature matrix with dim: (nbspikes,nb features)
% cluster_index: vector with cluster indexes
% cluster_id: -1=all clusters, otherwise specify cluster for the analysis
% If cluster_id is not specified the L_ratio is calculated for all clusters

% Output:
% L_ratio: scores
% L_ratio_accepted: acceptance meausure (L_ratio < 0.05)
% Compatibility entry point. Implementation: ce.metrics.quality.computeLRatios.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = features; end
if nargin >= 2, ceArgs{end+1} = cluster_index; end
if nargin >= 3, ceArgs{end+1} = cluster_ids; end
if nargout == 0
    ce.metrics.quality.computeLRatios(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.metrics.quality.computeLRatios(ceArgs{:});
    if nargout >= 1, L_ratio = ceOutputs{1}; end
    if nargout >= 2, L_ratio_accepted = ceOutputs{2}; end
end
end
