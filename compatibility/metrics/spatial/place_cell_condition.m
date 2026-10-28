function placecell = place_cell_condition(firing_rate_map,varargin)
% INPUTS
% firing_rate_map
%
% OUTPUTS
% placecell structure
%
% By Peter Petersen
% petersen.peter@gmail.com
% Compatibility entry point. Implementation: ce.metrics.spatial.classifyPlaceCell.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = firing_rate_map; end
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.metrics.spatial.classifyPlaceCell(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.metrics.spatial.classifyPlaceCell(ceArgs{:});
    if nargout >= 1, placecell = ceOutputs{1}; end
end
end
