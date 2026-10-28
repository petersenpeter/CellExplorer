function [ pvals, pred, qvals ] = ce_cch_conv( CCH, W, WINTYPE, HF, CALCP )
% 1. CHECK ARGUMENTS
% Compatibility entry point. Implementation: ce.metrics.monosynaptic.convolveCorrelogram.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = CCH; end
if nargin >= 2, ceArgs{end+1} = W; end
if nargin >= 3, ceArgs{end+1} = WINTYPE; end
if nargin >= 4, ceArgs{end+1} = HF; end
if nargin >= 5, ceArgs{end+1} = CALCP; end
if nargout == 0
    ce.metrics.monosynaptic.convolveCorrelogram(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.metrics.monosynaptic.convolveCorrelogram(ceArgs{:});
    if nargout >= 1, pvals = ceOutputs{1}; end
    if nargout >= 2, pred = ceOutputs{2}; end
    if nargout >= 3, qvals = ceOutputs{3}; end
end
end
