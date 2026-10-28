function mono_res = bz_PlotMonoSyn(mono_res)
% Manual curating detected CCGs
% click to deselect the ccg (turns pink)

% Original function by: ?
% Edited by Peter Petersen
% Last edited: 13-10-2019
% Compatibility entry point. Implementation: ce.ui.monosynaptic.plotConnections.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = mono_res; end
if nargout == 0
    ce.ui.monosynaptic.plotConnections(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.ui.monosynaptic.plotConnections(ceArgs{:});
    if nargout >= 1, mono_res = ceOutputs{1}; end
end
end
