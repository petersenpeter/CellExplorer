function [spikes_convolved,time_bins] = convolute_spikes(spikes, stepsize, convolution_points)
% Gaussian convolution of the spikes raster into continue rates
% Inputs
%   spikes              % Spikes struct as defined by CellExplorer
%   stepsize            % step size of continues traces (in seconds)
%   convolution_points  % points of gaussian convolution (gausswin)
%
% Output
%   spikes_convolved : n x m matrix, n = number of time_bins, m = number of units
% Compatibility entry point. Implementation: ce.processing.signals.convolveSpikes.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = spikes; end
if nargin >= 2, ceArgs{end+1} = stepsize; end
if nargin >= 3, ceArgs{end+1} = convolution_points; end
if nargout == 0
    ce.processing.signals.convolveSpikes(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.processing.signals.convolveSpikes(ceArgs{:});
    if nargout >= 1, spikes_convolved = ceOutputs{1}; end
    if nargout >= 2, time_bins = ceOutputs{2}; end
end
end
