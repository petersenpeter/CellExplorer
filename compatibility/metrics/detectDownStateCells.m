function [meanCCG,tR,population_modIndex] = detectDownStateCells(spikes,sr,varargin)
% Calculates the average CCG for each cell and determines their population modulation
% index defined as the ratio between the CCG bins from t=-250 to -200 and +200ms to
% +250ms to the interval arounnd +-50ms

% By Peter Petersen
% Last edited: 08-09-2020
% Compatibility entry point. Implementation: ce.metrics.computePopulationModulation.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = spikes; end
if nargin >= 2, ceArgs{end+1} = sr; end
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.metrics.computePopulationModulation(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.metrics.computePopulationModulation(ceArgs{:});
    if nargout >= 1, meanCCG = ceOutputs{1}; end
    if nargout >= 2, tR = ceOutputs{2}; end
    if nargout >= 3, population_modIndex = ceOutputs{3}; end
end
end
