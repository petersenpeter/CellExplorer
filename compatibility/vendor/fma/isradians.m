function test = isradians(x)
% Check number of parameters
% Compatibility entry point. Implementation: ce.vendor.fma.isradians.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = x; end
if nargout == 0
    ce.vendor.fma.isradians(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.vendor.fma.isradians(ceArgs{:});
    if nargout >= 1, test = ceOutputs{1}; end
end
end
