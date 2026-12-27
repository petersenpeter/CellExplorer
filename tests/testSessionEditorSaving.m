function tests = testSessionEditorSaving
%TESTSESSIONEDITORSAVING What the session editor writes when it closes, hidden.
% On its own the editor saves and closes. Opened by ProcessCellMetrics, with the
% parameters of a run, it is a step of that run and writes nothing.
% A polling timer plays the user, and closes whatever is left if anything goes
% wrong, so a failure cannot block the suite. No network, and no usage tracking:
% trackGoogleAnalytics is replaced by a function that does nothing.
tests = functiontests(localfunctions);
end

function setup(t)
t.TestData.folder = tempname; mkdir(t.TestData.folder);
t.TestData.figures = findall(0,'Type','figure');
t.TestData.path = path;
t.TestData.catalog = getenv('CELLEXPLORER_BRAINSTEM_CATALOG_FILE');
setenv('CELLEXPLORER_BRAINSTEM_CATALOG_FILE',fullfile(t.TestData.folder,'catalog.mat'));
stub = fullfile(t.TestData.folder,'stub'); mkdir(stub);
fid = fopen(fullfile(stub,'trackGoogleAnalytics.m'),'w');
fprintf(fid,'function trackGoogleAnalytics(varargin)\nend\n'); fclose(fid);
addpath(stub,'-begin');
assumeEqual(t,fileparts(which('trackGoogleAnalytics')),stub,'Usage tracking could not be replaced.');
% A recording folder with a session file, loaded as the pipeline loads it
data = fullfile(t.TestData.folder,'rat01_day1'); mkdir(data);
session = brainstemTestSession(data); %#ok<NASGU>
t.TestData.file = fullfile(data,'rat01_day1.session.mat');
save(t.TestData.file,'session');
t.TestData.session = loadSession(data,'rat01_day1');
t.TestData.session.general.basePath = data;
end

function teardown(t)
delete(timerfindall('Tag','ceEditorTestUser'));
delete(setdiff(findall(0,'Type','figure'),t.TestData.figures));
path(t.TestData.path);
setenv('CELLEXPLORER_BRAINSTEM_CATALOG_FILE',t.TestData.catalog);
if isfolder(t.TestData.folder), rmdir(t.TestData.folder,'s'); end
end

function testAsAStepOfTheRunNothingIsSaved(t)
session = t.TestData.session; file = t.TestData.file;
before = dir(file); stored = load(file,'session');
seen = struct;
user(@editAndRun);
[edited,parameters,status] = gui_session(session,runParameters(session));
% The run gets what the window showed: the edit and the parameters.
verifyEqual(t,status,1);
verifyEqual(t,seen.button,'Run');
verifyEqual(t,edited.general.notes,['First line',newline,'Only for this run']);
verifyTrue(t,parameters.saveBackup); verifyFalse(t,parameters.saveMat);
% The session file is as it was: saving is the run's, when it is done.
after = dir(file);
verifyEqual(t,after.datenum,before.datenum); verifyEqual(t,after.bytes,before.bytes);
verifyEqual(t,load(file,'session'),stored);
% The option to send the run's outcome to BrainSTEM is offered where BrainSTEM is
% set up on this computer, and is off unless the run asks for it.
verifyEqual(t,seen.offered,getfield(ce.brainstem.loginStatus,'client')); %#ok<GFLD>
verifyFalse(t,parameters.submitToBrainSTEM);

% Cancel stops the run, and gives the session back as it came.
user(@(fig) press(fig,'Cancel'));
[same,~,status] = gui_session(session,runParameters(session));
verifyEqual(t,status,0); verifyEqual(t,same,session);
    function editAndRun(fig)
        button = findall(fig,'Tag','ceSessionOk'); seen.button = get(button,'String');
        seen.offered = ~isempty(findall(fig,'Style','checkbox','String','submitToBrainSTEM'));
        set(findall(fig,'Style','edit','Max',200),'String',{'First line';'Only for this run'});
        set(findall(fig,'Style','checkbox','String','saveBackup'),'Value',1);
        feval(get(button,'Callback'),button,[]);
    end
end

function testOnItsOwnTheEditorSavesAndCloses(t)
session = t.TestData.session; file = t.TestData.file;
seen = struct;
user(@editAndSave);
[edited,~,status] = gui_session(session);
verifyEqual(t,status,1);
verifyEqual(t,seen.button,'Save and close');
verifyFalse(t,seen.offered);                                    % no run, so no run parameters
stored = load(file,'session');
verifyEqual(t,stored.session.general.notes,['First line',newline,'Kept']);
verifyEqual(t,edited.general.notes,stored.session.general.notes);
    function editAndSave(fig)
        button = findall(fig,'Tag','ceSessionOk'); seen.button = get(button,'String');
        seen.offered = ~isempty(findall(fig,'Style','checkbox','String','submitToBrainSTEM'));
        set(findall(fig,'Style','edit','Max',200),'String',{'First line';'Kept'});
        feval(get(button,'Callback'),button,[]);
    end
end

% ---------------------------------------------------------------------------

function parameters = runParameters(session)
% The parameters ProcessCellMetrics hands to the editor, with its defaults where
% they matter here.
names = {'getWaveformsFromDat','excludeManipulationIntervals','manualAdjustMonoSyn','includeInhibitoryConnections', ...
    'showWaveforms','showFigures','summaryFigures','debugMode','forceReload','forceReloadSpikes', ...
    'keepCellClassification','saveMat','saveBackup','submitToDatabase','submitToBrainSTEM'};
parameters = cell2struct(repmat({false},numel(names),1),names,1);
parameters.metrics = 'all'; parameters.excludeMetrics = {'none'};
parameters.metricsToExcludeManipulationIntervals = {'waveform_metrics','acg_metrics'};
parameters.fileFormat = 'mat';
parameters.preferences = preferences_ProcessCellMetrics(session);
end

function user(action)
% Act once on the editor when it is built and waiting; on any error close it.
watch = timer('Tag','ceEditorTestUser','ExecutionMode','fixedSpacing','Period',0.2,'StartDelay',0.2, ...
    'TasksToExecute',300,'TimerFcn',@look,'StopFcn',@(source,~) delete(source));
start(watch);
    function look(source,~)
        fig = findall(0,'Type','figure','-regexp','Name','^Session metadata');
        if isempty(fig) || ~strcmp(get(fig(1),'waitstatus'),'waiting'), return; end
        try
            action(fig(1));
        catch exception
            warning('test:SessionEditorUser','%s',exception.message);
        end
        delete(findall(0,'Type','figure','-regexp','Name','^Session metadata'));
        stop(source);
    end
end

function press(fig,label)
button = findall(fig,'Style','pushbutton','String',label);
feval(get(button,'Callback'),button,[]);
end
