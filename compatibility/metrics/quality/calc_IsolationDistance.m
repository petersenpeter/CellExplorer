function [isolation_distance,isolation_distance_accepted] = calc_IsolationDistance(features,cluster_index,cluster_ids)
% IsolationDistance_calc
% By Peter Petersen (petersen.peter@gmail.com)
% Calculates the L_ratio

% Inputs:
% features: feature matrix with dim: (nbspikes,nb features)
% cluster_index: vector with cluster indexes
% cluster_id: -1=all clusters, otherwise specify cluster for the analysis
% If cluster_id is not specified the L_ratio is calculated for all clusters

% Output:
% isolation_distance: scores
% IsolationDistance_accepted: acceptance meausure (isolation_distance > 50)
% Compatibility entry point. Implementation: ce.metrics.quality.computeIsolationDistances.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = features; end
if nargin >= 2, ceArgs{end+1} = cluster_index; end
if nargin >= 3, ceArgs{end+1} = cluster_ids; end
if nargout == 0
    ce.metrics.quality.computeIsolationDistances(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.metrics.quality.computeIsolationDistances(ceArgs{:});
    if nargout >= 1, isolation_distance = ceOutputs{1}; end
    if nargout >= 2, isolation_distance_accepted = ceOutputs{2}; end
end
end
