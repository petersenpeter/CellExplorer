function output = isToolboxInstalled(toolboxname)
% toolboxname = 'Parallel Computing Toolbox';
% Compatibility entry point. Implementation: ce.pipeline.isToolboxInstalled.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = toolboxname; end
if nargout == 0
    ce.pipeline.isToolboxInstalled(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.pipeline.isToolboxInstalled(ceArgs{:});
    if nargout >= 1, output = ceOutputs{1}; end
end
end
