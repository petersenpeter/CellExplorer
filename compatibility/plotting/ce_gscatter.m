function handle_ce_gscatter = ce_gscatter(plotX,plotY1,plotClas,clr_groups,markerSize,markerType)

% Compatibility entry point. Implementation: ce.plotting.plotGroupedScatter.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = plotX; end
if nargin >= 2, ceArgs{end+1} = plotY1; end
if nargin >= 3, ceArgs{end+1} = plotClas; end
if nargin >= 4, ceArgs{end+1} = clr_groups; end
if nargin >= 5, ceArgs{end+1} = markerSize; end
if nargin >= 6, ceArgs{end+1} = markerType; end
if nargout == 0
    ce.plotting.plotGroupedScatter(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.plotting.plotGroupedScatter(ceArgs{:});
    if nargout >= 1, handle_ce_gscatter = ceOutputs{1}; end
end
end
