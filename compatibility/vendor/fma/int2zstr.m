function s = int2zstr(n,digits)
% Check number of parameters
% Compatibility entry point. Implementation: ce.vendor.fma.int2zstr.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = n; end
if nargin >= 2, ceArgs{end+1} = digits; end
if nargout == 0
    ce.vendor.fma.int2zstr(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.vendor.fma.int2zstr(ceArgs{:});
    if nargout >= 1, s = ceOutputs{1}; end
end
end
