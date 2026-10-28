function peakFrequency = getRipplePeakFrequency(filtered,timestamps)

% Compatibility entry point. Implementation: ce.processing.signals.computeRipplePeakFrequency.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = filtered; end
if nargin >= 2, ceArgs{end+1} = timestamps; end
if nargout == 0
    ce.processing.signals.computeRipplePeakFrequency(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.processing.signals.computeRipplePeakFrequency(ceArgs{:});
    if nargout >= 1, peakFrequency = ceOutputs{1}; end
end
end
