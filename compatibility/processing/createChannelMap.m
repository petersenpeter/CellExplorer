function chanMap = createChannelMap(session)
% Creates a channelmap compatible with KiloSort.
% Original custom function by Brendon Watson and Sam McKenzie

% By Peter Petersen
% petersen.peter@gmail.com
% Last edited: 27-05-2020
% Compatibility entry point. Implementation: ce.processing.buildChannelMap.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = session; end
if nargout == 0
    ce.processing.buildChannelMap(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.processing.buildChannelMap(ceArgs{:});
    if nargout >= 1, chanMap = ceOutputs{1}; end
end
end
