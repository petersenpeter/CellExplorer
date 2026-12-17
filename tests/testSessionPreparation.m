function tests = testSessionPreparation
tests = functiontests(localfunctions);
end

function testDefaultsAreIndependentOfFilesAndWorkspace(testCase)
before = pwd; figures = findall(0,'Type','figure');
session = ce.data.applySessionDefaults([],fullfile(tempdir,'animal','recording'),'recording');
verifyEqual(testCase,session.general.name,'recording');
verifyEqual(testCase,session.animal.name,'animal');
verifyEqual(testCase,session.extracellular.nChannels,64);
verifyEqual(testCase,session.extracellular.electrodeGroups.channels,{1:64});
verifyEqual(testCase,session.extracellular.precision,'int16');
verifyEqual(testCase,pwd,before);
verifyEqual(testCase,findall(0,'Type','figure'),figures);
session.custom.sentinel = 17; session.animal.name = 'specified';
again = ce.data.applySessionDefaults(session,session.general.basePath,'recording');
verifyEqual(testCase,again.custom.sentinel,17);
verifyEqual(testCase,again.animal.name,'specified');
end

function testSessionReadDoesNotDiscoverOrWrite(testCase)
file = [tempname,'.mat']; cleanup = onCleanup(@() delete(file)); %#ok<NASGU>
session = struct('general',struct('name','kept'),'custom',42);
other = 'companion variable'; save(file,'session','other');
before = ce.pipeline.fileFingerprint(file); directory = pwd;
verifyEqual(testCase,ce.io.readSession(file),session);
verifyEqual(testCase,ce.pipeline.fileFingerprint(file),before);
verifyEqual(testCase,pwd,directory);
save(file,'other');
verifyError(testCase,@() ce.io.readSession(file),'ce:io:InvalidSessionFile');
end

function testSessionLoadingAndPreparationOpenNoWindow(testCase)
% ce.pipeline.loadSession and prepareSession are not interfaces: 'showGUI' comes
% back as a request for the caller, and the public commands give the same session.
folder = tempname; basepath = fullfile(folder,'animal','recording'); mkdir(basepath);
before = pwd; cleanup = onCleanup(@() restore(before,folder)); %#ok<NASGU>
figures = findall(0,'Type','figure');
[prepared,showEditor] = ce.pipeline.prepareSession(basepath,'showGUI',true);
verifyTrue(testCase,showEditor);
verifyEqual(testCase,prepared.general.name,'recording');
verifyEqual(testCase,prepared.animal.name,'animal');
[again,showEditor] = ce.pipeline.prepareSession(basepath);
verifyFalse(testCase,showEditor); verifyEqual(testCase,again,prepared);
% No session file: the template is used, or it is an error when not allowed.
[loaded,showEditor] = ce.pipeline.loadSession(basepath,'recording','showGUI',true);
verifyTrue(testCase,showEditor); verifyEqual(testCase,loaded,prepared);
verifyError(testCase,@() ce.pipeline.loadSession(basepath,'recording','sessionTemplate',false),?MException);
% A session file is read as it is, with the folder it was found in.
session = prepared; session.custom.sentinel = 17; session.general.basePath = '/elsewhere';
save(fullfile(basepath,'recording.session.mat'),'session');
[fromFile,showEditor] = ce.pipeline.loadSession(basepath);
verifyFalse(testCase,showEditor);
verifyEqual(testCase,fromFile.custom.sentinel,17); verifyEqual(testCase,fromFile.general.basePath,basepath);
verifyEqual(testCase,loadSession(basepath),fromFile);
verifyEqual(testCase,sessionTemplate(basepath),ce.pipeline.prepareSession(basepath));
verifyEqual(testCase,findall(0,'Type','figure'),figures);
verifyEmpty(testCase,which('ce.ui.session.loadSession')); verifyEmpty(testCase,which('ce.ui.session.prepareSession'));
end

function testTableBuilderUsesRowsWithoutAssumingUidIdentity(testCase)
metrics = struct('UID',[19 4 8],'firingRate',[1 2 3],'labels',{{'a','b','c'}});
metrics.general.cellCount = 3;
figures = findall(0,'Type','figure');
[data,labels] = ce.data.buildMetricsTable(metrics,{'UID','firingRate','labels'},[3 1]);
verifyEqual(testCase,data.UID,[8;19]);
verifyEqual(testCase,data.firingRate,[3;1]);
verifyEqual(testCase,data.labels,{'c';'a'});
verifyEqual(testCase,labels{1},'UID');
verifyEqual(testCase,findall(0,'Type','figure'),figures);
end

function testAtlasResourceLookupIgnoresWorkingDirectory(testCase)
before = pwd; folder = tempname; mkdir(folder);
cleanup = onCleanup(@() restore(before,folder)); %#ok<NASGU>
cd(folder);
file = ce.data.atlas.resourceFile('brainRegions_relational_tree.mat');
verifyTrue(testCase,isfile(file));
loaded = load(file,'relational_tree');
name = loaded.relational_tree.acronyms{1};
verifyEqual(testCase,ce.data.atlas.getRegionChildren(name), ...
    ce.data.atlas.getRegionChildren(name,loaded.relational_tree));
verifyError(testCase,@() ce.data.atlas.resourceFile('../unknown.mat'),'ce:data:UnknownAtlasResource');
end

function restore(directory,folder)
cd(directory); rmdir(folder,'s');
end
