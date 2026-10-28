function y = wrap(x,range)
% Check number of parameters
% Compatibility entry point. Implementation: ce.vendor.fma.wrap.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = x; end
if nargin >= 2, ceArgs{end+1} = range; end
if nargout == 0
    ce.vendor.fma.wrap(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.vendor.fma.wrap(ceArgs{:});
    if nargout >= 1, y = ceOutputs{1}; end
end
end
