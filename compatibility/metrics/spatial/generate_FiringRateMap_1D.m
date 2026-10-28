function firingRateMap = generate_FiringRateMap_1D(varargin)
%
%
% INPUTS
% behavior
% spikes
% states
% cells2process
%
% OUTPUTS
% firingRateMap
%
% By Peter Petersen
% petersen.peter@gmail.com
% Compatibility entry point. Implementation: ce.metrics.spatial.computeFiringRateMap.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.metrics.spatial.computeFiringRateMap(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.metrics.spatial.computeFiringRateMap(ceArgs{:});
    if nargout >= 1, firingRateMap = ceOutputs{1}; end
end
end
