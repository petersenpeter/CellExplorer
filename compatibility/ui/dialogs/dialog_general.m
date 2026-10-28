function output = dialog_general(varargin)

% Compatibility entry point. Implementation: ce.ui.dialogs.showGeneral.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.ui.dialogs.showGeneral(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.ui.dialogs.showGeneral(ceArgs{:});
    if nargout >= 1, output = ceOutputs{1}; end
end
end
