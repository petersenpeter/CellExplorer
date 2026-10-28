function x = glinspace(d1,d2,gamma,n)
% Check number of parameters
% Compatibility entry point. Implementation: ce.vendor.fma.glinspace.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = d1; end
if nargin >= 2, ceArgs{end+1} = d2; end
if nargin >= 3, ceArgs{end+1} = gamma; end
if nargin >= 4, ceArgs{end+1} = n; end
if nargout == 0
    ce.vendor.fma.glinspace(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.vendor.fma.glinspace(ceArgs{:});
    if nargout >= 1, x = ceOutputs{1}; end
end
end
