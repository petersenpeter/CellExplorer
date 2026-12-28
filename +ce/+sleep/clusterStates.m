function [labels,model] = clusterStates(features,nClusters,varargin)
%CLUSTERSTATES Group the seconds of a recording by clustering their features.
%
%   labels = ce.sleep.clusterStates(features,nClusters)
%   [labels,model] = ce.sleep.clusterStates(features,nClusters,<options>)
%
% An unsupervised alternative to thresholds: the seconds are grouped by where
% they lie in a space of features, such as the slow wave, theta and EMG signals
% of scoreSleepStates, or components of a spectrogram and a motion signal. The
% clusters have no names: which of them is wake, NREM or REM is decided
% afterwards, by looking at them (SleepScope does this in its State space
% window).
%
%INPUTS
%   features    [seconds x features]. Each feature is brought to mean 0 and
%               standard deviation 1. Seconds with a value that is not finite
%               get no cluster.
%   nClusters   number of clusters
%
%   (options)
%   'method'    'gmm' (default) a mixture of Gaussians, which lets clusters
%               differ in size and shape, or 'kmeans'
%   'smooth'    (default: 0) seconds over which the clusters are smoothed in
%               time: each second gets the cluster that most of the seconds
%               around it have, which removes single seconds that flicker
%   'seed'      (default: 1) seed of the random start, so that the same data
%               give the same clusters. The random number generator of MATLAB
%               is left as it was.
%
%OUTPUTS
%   labels      [seconds x 1] cluster of each second, 1 to nClusters, ordered
%               by size (1 has the most seconds); 0 for seconds without one
%   model       .centers  [nClusters x features] means of the clusters, in
%                         the units of the features
%               .counts   seconds in each cluster
%               .method, .seed
%
% Needs the Statistics and Machine Learning Toolbox (fitgmdist, kmeans).
%
% See also scoreSleepStates, SleepScope, ce.sleep.compareStates

p = inputParser;
addParameter(p,'method','gmm',@(x) any(strcmpi(x,{'gmm','kmeans'})));
addParameter(p,'smooth',0,@(x) isnumeric(x) && isscalar(x) && x >= 0);
addParameter(p,'seed',1,@(x) isnumeric(x) && isscalar(x));
parse(p,varargin{:});

features = double(features);
labels = zeros(size(features,1),1);
complete = all(isfinite(features),2);
if nnz(complete) <= nClusters
    error('ce:sleep:clusterStates:tooFew','There are %d seconds with all features, too few for %d clusters.',nnz(complete),nClusters)
end
scaled = features(complete,:);
spread = std(scaled,0,1);
spread(spread == 0) = 1; %a feature that never changes says nothing
scaled = (scaled - mean(scaled,1))./spread;

generator = rng; %the clusters of the same data are the same each time
restore = onCleanup(@() rng(generator));
rng(p.Results.seed);
switch lower(p.Results.method)
    case 'gmm'
        mixture = fitgmdist(scaled,nClusters,'Replicates',3,'RegularizationValue',1e-4, ...
            'Options',statset('MaxIter',500));
        found = cluster(mixture,scaled);
    case 'kmeans'
        found = kmeans(scaled,nClusters,'Replicates',5);
end

% The largest cluster is 1
counts = accumarray(found,1,[nClusters 1]);
[~,order] = sort(counts,'descend');
rank = zeros(nClusters,1);
rank(order) = 1:nClusters;
labels(complete) = rank(found);

% Each second takes the cluster that most seconds around it have
window = round(p.Results.smooth);
if window > 1
    votes = zeros(numel(labels),nClusters);
    for k = 1:nClusters
        votes(:,k) = movmean(double(labels == k),window);
    end
    [most,winner] = max(votes,[],2);
    labels(most > 0 & labels > 0) = winner(most > 0 & labels > 0);
end

model.centers = zeros(nClusters,size(features,2));
model.counts = zeros(nClusters,1);
for k = 1:nClusters
    model.centers(k,:) = mean(features(labels == k,:),1);
    model.counts(k) = nnz(labels == k);
end
model.method = lower(p.Results.method);
model.seed = p.Results.seed;

end
