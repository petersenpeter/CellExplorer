function data = detectCellExplorerFiles(basepath,basename)
% Detects CellExplorer/Buzcode container files in a basepath. This function is part of CellExplorer

    % By Peter Petersen
% Compatibility entry point. Implementation: ce.io.listSessionFiles.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = basepath; end
if nargin >= 2, ceArgs{end+1} = basename; end
if nargout == 0
    ce.io.listSessionFiles(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.io.listSessionFiles(ceArgs{:});
    if nargout >= 1, data = ceOutputs{1}; end
end
end
