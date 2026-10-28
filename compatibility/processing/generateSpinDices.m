function spindices = generateSpinDices(spike_times)
% Generates spike indices matrix
% By Peter Petersen
% petersen.peter@gmail.com
% 13-02-2021
% Compatibility entry point. Implementation: ce.processing.buildSpikeIndices.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = spike_times; end
if nargout == 0
    ce.processing.buildSpikeIndices(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.processing.buildSpikeIndices(ceArgs{:});
    if nargout >= 1, spindices = ceOutputs{1}; end
end
end
