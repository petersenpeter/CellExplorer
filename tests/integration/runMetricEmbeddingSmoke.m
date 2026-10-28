function runMetricEmbeddingSmoke
%RUNMETRICEMBEDDINGSMOKE Exercise the legacy modal entry without visible windows.
% Run through tests/run_background.sh, never in an active MATLAB session.
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
folder = tempname; mkdir(folder);
oldPath = path; oldVisibility = get(groot,'DefaultFigureVisible');
beforeFigures = findall(0,'Type','figure');
cleanup = onCleanup(@() finish(oldPath,oldVisibility,folder,beforeFigures)); %#ok<NASGU>
set(groot,'DefaultFigureVisible','off');
addpath(root,genpath(fullfile(root,'compatibility')),folder);
fid = fopen(fullfile(folder,'uiwait.m'),'w');
fprintf(fid,'%s\n','function uiwait(fig,varargin)', ...
    'popup=findall(fig,''Style'',''popupmenu'');', ...
    'for k=1:numel(popup)', ...
    '  labels=popup(k).String;', ...
    '  if iscell(labels) && any(strcmp(labels,''UMAP'')), popup(k).Value=3; end', ...
    'end', ...
    'checkbox=findall(fig,''Style'',''checkbox''); checkbox.Value=1;', ...
    'button=findall(fig,''Style'',''pushbutton'',''String'',''OK'');', ...
    'callback=button.Callback; callback(button,[]);', ...
    'end');
fclose(fid); rehash;
metrics = struct('UID',[90 2 13 7 24 8], 'a',[1 4 3 6 2 7], ...
    'b',[0 3 1 5 4 2], 'c',[2 0 4 2 1 3], 'general',struct('cellCount',6));
metrics.cellID = metrics.UID;
preferences = struct('metrics',{{'a','b','c'}});
result = tSNE_from_CellMetrics(metrics,preferences,[],[4 1 3]);
X = [metrics.a;metrics.b;metrics.c];
expected = nan(6,2); expected([4 1 3],:) = pca(X(:,[4 1 3]),'NumComponents',2);
assert(isequaln(result.plot,expected));
assert(strcmp(result.preferences.algorithm,'PCA') && result.preferences.filter==1);
drawnow;
assert(isempty(setdiff(findall(0,'Type','figure'),beforeFigures)), ...
    'Embedding left a dialog or progress window open.');
fprintf('Metric embedding legacy UI entry passed.\n');
end

function finish(oldPath,oldVisibility,folder,beforeFigures)
delete(setdiff(findall(0,'Type','figure'),beforeFigures));
path(oldPath); clear uiwait;
set(groot,'DefaultFigureVisible',oldVisibility);
rmdir(folder,'s');
end
