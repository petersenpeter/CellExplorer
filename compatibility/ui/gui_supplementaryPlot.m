function UI = gui_supplementaryPlot(UI)

% Compatibility entry point. Implementation: ce.ui.showSupplementaryPlot.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = UI; end
if nargout == 0
    ce.ui.showSupplementaryPlot(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.ui.showSupplementaryPlot(ceArgs{:});
    if nargout >= 1, UI = ceOutputs{1}; end
end
end
