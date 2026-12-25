function tests = testEntryPointInputs
% Public entry points called the ways their help text documents.
tests = functiontests(localfunctions);
end

function setup(testCase)
testCase.TestData.path = path;
testCase.TestData.folder = tempname; mkdir(testCase.TestData.folder);
end

function teardown(testCase)
path(testCase.TestData.path); clear questdlg
if isappdata(0,'ceTestQuestions'), rmappdata(0,'ceTestQuestions'); end
rmdir(testCase.TestData.folder,'s');
end

function testStateExplorerWithoutInputsAsksForData(testCase)
% "StateExplorer" alone asks where the data comes from. Cancel leaves no window.
fid = fopen(fullfile(testCase.TestData.folder,'questdlg.m'),'w');
fprintf(fid,'%s\n','function answer = questdlg(varargin)', ...
    'setappdata(0,''ceTestQuestions'',[getappdata(0,''ceTestQuestions''),varargin(1)]); answer = ''Cancel''; end');
fclose(fid); addpath(testCase.TestData.folder); rehash;
figures = findall(0,'Type','figure');
StateExplorer;
verifyEqual(testCase,getappdata(0,'ceTestQuestions'),{'What data do you want to Explore?'});
ce.ui.states.editStates;
verifyNumElements(testCase,getappdata(0,'ceTestQuestions'),2);
verifyEqual(testCase,findall(0,'Type','figure'),figures);
end
