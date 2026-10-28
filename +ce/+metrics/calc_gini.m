function gini = calc_gini(bined_data)
% Compatibility entry point. Implementation: ce.metrics.computeGini.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = bined_data; end
if nargout == 0
    ce.metrics.computeGini(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.metrics.computeGini(ceArgs{:});
    if nargout >= 1, gini = ceOutputs{1}; end
end
end
