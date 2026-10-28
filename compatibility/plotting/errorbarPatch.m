function f2 = errorbarPatch(t_axis,plot_mean,plot_std,clr)

% Compatibility entry point. Implementation: ce.plotting.plotErrorPatch.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = t_axis; end
if nargin >= 2, ceArgs{end+1} = plot_mean; end
if nargin >= 3, ceArgs{end+1} = plot_std; end
if nargin >= 4, ceArgs{end+1} = clr; end
if nargout == 0
    ce.plotting.plotErrorPatch(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.plotting.plotErrorPatch(ceArgs{:});
    if nargout >= 1, f2 = ceOutputs{1}; end
end
end
