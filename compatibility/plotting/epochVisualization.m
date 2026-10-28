function epochVisualization(epochs,axes,y1,y2,y3)
%Plotting epochs
% Compatibility entry point. Implementation: ce.plotting.plotEpochs.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = epochs; end
if nargin >= 2, ceArgs{end+1} = axes; end
if nargin >= 3, ceArgs{end+1} = y1; end
if nargin >= 4, ceArgs{end+1} = y2; end
if nargin >= 5, ceArgs{end+1} = y3; end
ce.plotting.plotEpochs(ceArgs{:});
end
