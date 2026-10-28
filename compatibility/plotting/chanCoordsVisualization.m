function chanCoordsVisualization(chanCoords,axes)
%Plotting channel coordinates
% Compatibility entry point. Implementation: ce.plotting.plotChannelCoordinates.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = chanCoords; end
if nargin >= 2, ceArgs{end+1} = axes; end
ce.plotting.plotChannelCoordinates(ceArgs{:});
end
