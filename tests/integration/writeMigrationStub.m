function writeMigrationStub(folder,name,body)
%WRITEMIGRATIONSTUB Isolate both legacy and canonical calls in GUI harnesses.
writeFile(fullfile(folder,[name,'.m']),body);
switch name
    case 'trackGoogleAnalytics', api = 'ce.integrations.trackUsage';
    case 'metrics_labels', api = 'ce.data.getMetricLabels';
    case 'setLayout_CellExplorer', api = 'ce.ui.manageCellExplorerLayout';
    case 'sessionTemplate', api = 'ce.ui.session.prepareSession';
    case 'gui_MonoSyn', api = 'ce.ui.monosynaptic.editConnections';
    otherwise, return
end
parts = strsplit(api,'.');
packageFolder = folder;
for index = 1:numel(parts)-1
    packageFolder = fullfile(packageFolder,['+',parts{index}]);
end
if ~isfolder(packageFolder), mkdir(packageFolder); end
body = strrep(body,name,parts{end});
writeFile(fullfile(packageFolder,[parts{end},'.m']),body);
end

function writeFile(file,body)
fid = fopen(file,'w');
assert(fid~=-1,'Could not write test stub: %s.',file);
cleanup = onCleanup(@() fclose(fid)); %#ok<NASGU>
fprintf(fid,'%s\n',body);
end
