function test = islvector(x,varargin)
% Check number of parameters
% Compatibility entry point. Implementation: ce.vendor.fma.islvector.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = x; end
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.vendor.fma.islvector(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.vendor.fma.islvector(ceArgs{:});
    if nargout >= 1, test = ceOutputs{1}; end
end
end
