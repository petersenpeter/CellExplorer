function test = isdvector(x,varargin)
% Check number of parameters
% Compatibility entry point. Implementation: ce.vendor.fma.isdvector.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = x; end
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.vendor.fma.isdvector(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.vendor.fma.isdvector(ceArgs{:});
    if nargout >= 1, test = ceOutputs{1}; end
end
end
