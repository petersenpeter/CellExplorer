function tests = testCompatibilityPaths
tests = functiontests(localfunctions);
end

function setup(t)
t.TestData.folder = tempname; mkdir(t.TestData.folder);
mkdir(fullfile(t.TestData.folder,'compatibility'));
mkdir(fullfile(t.TestData.folder,'calc_CellMetrics'));
end

function teardown(t)
rmdir(t.TestData.folder,'s');
end

function testDefaultAndOldLocationFallbackAreReadOnly(t)
root = t.TestData.folder;
for name = {'last_preferences_CellExplorer.mat','data_NeuroScope2.mat','ce_ProbSynMat.mat'}
    current = fullfile(root,'compatibility',name{1});
    previous = fullfile(root,'calc_CellMetrics',name{1});
    verifyEqual(t,ce.io.resolveCompatibilityFile(name{1},root),current);
    verifyFalse(t,isfile(current));
    sentinel = 12; save(previous,'sentinel');
    before = ce.pipeline.fileFingerprint(previous);
    verifyEqual(t,ce.io.resolveCompatibilityFile(name{1},root),previous);
    verifyEqual(t,ce.pipeline.fileFingerprint(previous),before);
    verifyFalse(t,isfile(current));
end
end

function testNewLocationTakesPrecedenceWithoutChangingEitherFile(t)
root = t.TestData.folder; name = 'ce_ProbSynMat.mat';
current = fullfile(root,'compatibility',name);
previous = fullfile(root,'calc_CellMetrics',name);
sentinel = 12; save(previous,'sentinel');
sentinel = 34; save(current,'sentinel');
before = {ce.pipeline.fileFingerprint(current),ce.pipeline.fileFingerprint(previous)};
verifyEqual(t,ce.io.resolveCompatibilityFile(name,root),current);
verifyEqual(t,{ce.pipeline.fileFingerprint(current),ce.pipeline.fileFingerprint(previous)},before);
end

function testLayoutReadsExistingPreferencesFromEitherLocation(t)
root = t.TestData.folder;
oldPath = path; cleanup = onCleanup(@() path(oldPath)); %#ok<NASGU>
fid = fopen(fullfile(root,'CellExplorer.m'),'w');
fprintf(fid,'function CellExplorer(varargin)\nerror(''ce:test:UnexpectedUI'',''No UI should open.'');\nend\n'); fclose(fid);
addpath(root,'-begin');
last_preferences = struct('markerSize',17);
previous = fullfile(root,'calc_CellMetrics','last_preferences_CellExplorer.mat');
save(previous,'last_preferences');
before = ce.pipeline.fileFingerprint(previous);
loaded = ce.ui.manageCellExplorerLayout(struct(),1);
verifyEqual(t,loaded.markerSize,17); verifyFalse(t,loaded.showIntroduction);
verifyEqual(t,ce.pipeline.fileFingerprint(previous),before);
last_preferences.markerSize = 23;
current = fullfile(root,'compatibility','last_preferences_CellExplorer.mat');
save(current,'last_preferences');
loaded = ce.ui.manageCellExplorerLayout(struct(),1);
verifyEqual(t,loaded.markerSize,23);
verifyEqual(t,ce.pipeline.fileFingerprint(previous),before);
end
