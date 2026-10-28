function acronym_out = getBrainRegionChildren(acronym_in,relational_tree)

% Compatibility entry point. Implementation: ce.data.atlas.getRegionChildren.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = acronym_in; end
if nargin >= 2, ceArgs{end+1} = relational_tree; end
if nargout == 0
    ce.data.atlas.getRegionChildren(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.data.atlas.getRegionChildren(ceArgs{:});
    if nargout >= 1, acronym_out = ceOutputs{1}; end
end
end
