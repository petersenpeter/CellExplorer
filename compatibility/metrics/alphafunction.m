function gde = alphafunction(x,tau,tau2)
% Alpha
% Compatibility entry point. Implementation: ce.metrics.computeAlphaFunction.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = x; end
if nargin >= 2, ceArgs{end+1} = tau; end
if nargin >= 3, ceArgs{end+1} = tau2; end
if nargout == 0
    ce.metrics.computeAlphaFunction(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.metrics.computeAlphaFunction(ceArgs{:});
    if nargout >= 1, gde = ceOutputs{1}; end
end
end
