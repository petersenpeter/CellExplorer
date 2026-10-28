function [trans,prob,prob_uncor,pred] = ce_GetTransProb(rawCCG,n,binSize,conv_win,varargin)
% Extract the baseline corrected CCG + spike trans probe from raw CCG

%rawCCG = spike count between reference and target spike train
% n = number of reference spikes
% bin size = the binning of the CCG (in seconds)
% conv_win = slow, network comodulation time scale (in seconds)
% (optional input) = intwin = time bins in which synapse should inject
% excess synchrony


% define integration window
% Compatibility entry point. Implementation: ce.metrics.monosynaptic.computeTransmissionProbability.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = rawCCG; end
if nargin >= 2, ceArgs{end+1} = n; end
if nargin >= 3, ceArgs{end+1} = binSize; end
if nargin >= 4, ceArgs{end+1} = conv_win; end
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.metrics.monosynaptic.computeTransmissionProbability(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.metrics.monosynaptic.computeTransmissionProbability(ceArgs{:});
    if nargout >= 1, trans = ceOutputs{1}; end
    if nargout >= 2, prob = ceOutputs{2}; end
    if nargout >= 3, prob_uncor = ceOutputs{3}; end
    if nargout >= 4, pred = ceOutputs{4}; end
end
end
