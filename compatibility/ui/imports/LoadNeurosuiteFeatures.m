function PCA_features = LoadNeurosuiteFeatures(spikes,session,timeRestriction)%(,basename,sr,timeRestriction)
% Calculates isolation distance and L-ratio from clu and fet files (has to be calculated beforehand)
%
% INPUTS
% spikes
% session
% timeRestriction
%
% OUTPUT
% PCA_features

% By Peter Petersen
% petersen.peter@gmail.com
% Last edited: 12-09-2019

% TODO
% Determine both metrics from a subset of dimensions
% Compatibility entry point. Implementation: ce.ui.imports.importNeurosuiteFeatures.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = spikes; end
if nargin >= 2, ceArgs{end+1} = session; end
if nargin >= 3, ceArgs{end+1} = timeRestriction; end
if nargout == 0
    ce.ui.imports.importNeurosuiteFeatures(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.ui.imports.importNeurosuiteFeatures(ceArgs{:});
    if nargout >= 1, PCA_features = ceOutputs{1}; end
end
end
