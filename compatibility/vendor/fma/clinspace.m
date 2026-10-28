function x = clinspace(n,range)
% Check number of parameters
% Compatibility entry point. Implementation: ce.vendor.fma.clinspace.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = n; end
if nargin >= 2, ceArgs{end+1} = range; end
if nargout == 0
    ce.vendor.fma.clinspace(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.vendor.fma.clinspace(ceArgs{:});
    if nargout >= 1, x = ceOutputs{1}; end
end
end
