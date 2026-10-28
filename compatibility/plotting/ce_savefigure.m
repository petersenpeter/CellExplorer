function ce_savefigure(fig,savePathIn,fileNameIn,dispSave,saveFig1)
% saveFig.path [1=summaryFigures,2=withCellExplorer,3=custom]
    % saveFig.fileFormat [1=png,2=pdf]
% Compatibility entry point. Implementation: ce.plotting.saveFigure.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = fig; end
if nargin >= 2, ceArgs{end+1} = savePathIn; end
if nargin >= 3, ceArgs{end+1} = fileNameIn; end
if nargin >= 4, ceArgs{end+1} = dispSave; end
if nargin >= 5, ceArgs{end+1} = saveFig1; end
ce.plotting.saveFigure(ceArgs{:});
end
