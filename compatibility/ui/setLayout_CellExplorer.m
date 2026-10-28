function preferences = setLayout_CellExplorer(preferences,loadOrSave)

% Compatibility entry point. Implementation: ce.ui.manageCellExplorerLayout.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = preferences; end
if nargin >= 2, ceArgs{end+1} = loadOrSave; end
if nargout == 0
    ce.ui.manageCellExplorerLayout(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.ui.manageCellExplorerLayout(ceArgs{:});
    if nargout >= 1, preferences = ceOutputs{1}; end
end
end
