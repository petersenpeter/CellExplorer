function dispLog(message,basename)
% Part of CellExplorer
% Compatibility entry point. Implementation: ce.pipeline.logMessage.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = message; end
if nargin >= 2, ceArgs{end+1} = basename; end
ce.pipeline.logMessage(ceArgs{:});
end
