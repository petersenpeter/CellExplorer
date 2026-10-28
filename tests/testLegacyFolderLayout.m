function tests = testLegacyFolderLayout
tests = functiontests(localfunctions);
end

function testEveryLegacyEntryResolvesFromOrganizedFolders(t)
root = fileparts(fileparts(mfilename('fullpath')));
oldPath = path; cleanup = onCleanup(@() path(oldPath)); %#ok<NASGU>
restoredefaultpath;
addpath(root,genpath(fullfile(root,'compatibility')));
inventory = readtable(fullfile(root,'development','migration-inventory.csv'), ...
    'TextType','string','VariableNamingRule','preserve');
for index = 1:height(inventory)
    relative = inventory.compatibility_path(index);
    if ismissing(relative) || ~endsWith(relative,'.m') || contains(relative,'/private/')
        continue
    end
    [~,name] = fileparts(relative);
    if name == "Contents", continue; end
    parts = split(relative,'/');
    packages = erase(parts(startsWith(parts,'+')),'+');
    symbol = char(join([packages;name],'.'));
    verifyEqual(t,which(symbol),fullfile(root,char(relative)),symbol);
end
verifyEqual(t,mgaRoot,fullfile(root,'compatibility','vendor','analytics'));
verifyEqual(t,which('CCGHeart'),fullfile(root,'compatibility','native','CCGHeart.m'));
files = dir(fullfile(root,'compatibility','*.m'));
verifyEqual(t,{files.name},{'Contents.m'});
end

function testOptionalProbabilityTableUsesExplicitLocation(t)
root = fileparts(fileparts(mfilename('fullpath')));
file = ce.metrics.monosynaptic.probabilityTableFile;
verifyEqual(t,file,fullfile(root,'compatibility','ce_ProbSynMat.mat'));
verifyNotEqual(t,file,fullfile(fileparts(which('ce_MonoSynConvClick')),'ce_ProbSynMat.mat'));
verifyNotEqual(t,file,fullfile(root,'compatibility','resources','ProbSynMat.mat'));
definition = ce.pipeline.stageDefinition('monosynaptic_detection');
verifyTrue(t,ismember('ce.metrics.monosynaptic.probabilityTableFile',definition.dependencies));
end

function testExampleEntryPreservesCallerWorkspaceAndDirectory(t)
root = fileparts(fileparts(mfilename('fullpath')));
folder = tempname; mkdir(folder);
oldPath = path; oldDirectory = pwd;
cleanup = onCleanup(@() finish(oldPath,oldDirectory,folder)); %#ok<NASGU>
entryFolder = fullfile(folder,'compatibility','examples','ui'); mkdir(entryFolder);
exampleFolder = fullfile(folder,'tutorials','examples','ui'); mkdir(exampleFolder);
copyfile(fullfile(root,'compatibility','examples','ui','content_dialog_example.m'),entryFolder);
% Exercise the real forwarding script against a harmless temporary example.
fid = fopen(fullfile(exampleFolder,'content_dialog_example.m'),'w');
fprintf(fid,'ceExampleValue = ceExampleValue + 1; ceExampleDirectory = pwd;\n'); fclose(fid);
addpath(entryFolder,'-begin');
ceExampleValue = 40;
content_dialog_example;
verifyEqual(t,ceExampleValue,41);
verifyEqual(t,ceExampleDirectory,oldDirectory);
verifyEqual(t,pwd,oldDirectory);
end

function finish(oldPath,oldDirectory,folder)
path(oldPath); cd(oldDirectory); rmdir(folder,'s');
end
