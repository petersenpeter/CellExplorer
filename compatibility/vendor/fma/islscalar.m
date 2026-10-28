function test = islscalar(x)
% Check number of parameters
% Compatibility entry point. Implementation: ce.vendor.fma.islscalar.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = x; end
if nargout == 0
    ce.vendor.fma.islscalar(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.vendor.fma.islscalar(ceArgs{:});
    if nargout >= 1, test = ceOutputs{1}; end
end
end
