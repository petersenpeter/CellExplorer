function cell_metrics = validateGroupFormat(cell_metrics,fieldToValidate)

% Compatibility entry point. Implementation: ce.data.normalizeGroups.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = cell_metrics; end
if nargin >= 2, ceArgs{end+1} = fieldToValidate; end
if nargout == 0
    ce.data.normalizeGroups(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.data.normalizeGroups(ceArgs{:});
    if nargout >= 1, cell_metrics = ceOutputs{1}; end
end
end
