function acg_metrics = calc_ACG_metrics(spikes,sr,varargin)
% Two autocorrelograms are calculated:  narrow (100ms, 0.5ms bins) and wide (1s, 1ms bins) using the CCG function (for speed)
%
% Further three metrics are derived from these:
%
% Theta modulation index:
%    Computed as the difference between the theta modulation trough (defined as mean of autocorrelogram bins 50-70 ms)
%    and the theta modulation peak (mean of autocorrelogram  bins 100-140ms) over their sum
%    Originally defined in Cacucci et al., JNeuro 2004
%
% BurstIndex_Doublets:
%    max bin count from 2.5-8ms normalized by the average number of spikes in the 8-11.5ms bins
%
% BurstIndex_Royer2012:
%    Burst index is determined by calculating the average number of spikes in the 3-5 ms bins of the spike
%    autocorrelogram divided by the average number of spikes in the 200-300 ms bins.
%    Metrics introduced in Royer et al. Nature Neuroscience 2012, and adjusted in Senzai & Buzsaki, Neuron 2017.

% By Peter Petersen
% petersen.peter@gmail.com
% Last edited: 06-10-2020
% Compatibility entry point. Implementation: ce.metrics.acg.computeMetrics.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = spikes; end
if nargin >= 2, ceArgs{end+1} = sr; end
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.metrics.acg.computeMetrics(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.metrics.acg.computeMetrics(ceArgs{:});
    if nargout >= 1, acg_metrics = ceOutputs{1}; end
end
end
