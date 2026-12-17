function tests = testBrainstemDialog
%TESTBRAINSTEMDIALOG Review dialog and shared menu, hidden, against brainstemTestServer.
% A polling timer plays the user: it waits for the modal review, acts once and
% closes whatever is left if anything goes wrong, so a failure cannot block the suite.
tests = functiontests(localfunctions);
end

function setup(t)
t.TestData.folder = tempname; mkdir(t.TestData.folder);
t.TestData.figures = findall(0,'Type','figure');
end

function teardown(t)
delete(timerfindall('Tag','ceBrainstemTestUser'));
delete(setdiff(findall(0,'Type','figure'),t.TestData.figures));
if isfolder(t.TestData.folder), rmdir(t.TestData.folder,'s'); end
end

function testCancelAndCloseNeverAcceptAndEditedActionsAreReturned(t)
api = brainstemTestServer('animal');
session = brainstemTestSession(t.TestData.folder);
plan = ce.integrations.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');

user(@(fig) press(fig,'ceBrainstemCancel'));
[~,accepted] = ce.ui.brainstem.reviewPlan(plan);
verifyFalse(t,accepted);
user(@(fig) close(fig));
[~,accepted] = ce.ui.brainstem.reviewPlan(plan);
verifyFalse(t,accepted);

seen = struct;
user(@skipFirstRowThenApply);
[reviewed,accepted] = ce.ui.brainstem.reviewPlan(plan);
verifyTrue(t,accepted);
first = find(~strcmp({plan.items.state},'same'),1);
verifyEqual(t,plan.items(first).action,'push');
verifyEqual(t,reviewed.items(first).action,'skip');
verifyEqual(t,{reviewed.items([1:first-1,first+1:end]).action},{plan.items([1:first-1,first+1:end]).action});
verifyEqual(t,seen.rows,nnz(~strcmp({plan.items.state},'same')));
verifyEqual(t,seen.columns,{'Field','Session file','BrainSTEM','Status','Action'});
verifyEqual(t,seen.enabled,'on');
verifyTrue(t,any(contains(seen.summary,'Will create in BrainSTEM: Session "rat01_day1"')));
    function skipFirstRowThenApply(fig)
        table = findobj(fig,'Tag','ceBrainstemTable'); summary = findobj(fig,'Tag','ceBrainstemSummary');
        seen.rows = size(table.Data,1); seen.columns = reshape(table.ColumnName,1,[]);
        seen.summary = summary.String; seen.enabled = get(findobj(fig,'Tag','ceBrainstemApply'),'Enable');
        table.Data{1,5} = 'Skip';
        table.CellEditCallback(table,struct('Indices',[1 5],'NewData','Skip'));
        press(fig,'ceBrainstemApply');
    end
end

function testApplyIsUnavailableWhileSomethingToSendIsMissing(t)
api = brainstemTestServer('empty');
session = brainstemTestSession(t.TestData.folder);
plan = ce.integrations.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
seen = struct;
user(@inspectThenCancel);
[~,accepted] = ce.ui.brainstem.reviewPlan(plan);
verifyFalse(t,accepted);
verifyEqual(t,seen.enabled,'off');
verifyTrue(t,any(contains(seen.summary,'Needed before sending')));
verifyEqual(t,seen.rejected,'Skip');
    function inspectThenCancel(fig)
        table = findobj(fig,'Tag','ceBrainstemTable'); summary = findobj(fig,'Tag','ceBrainstemSummary');
        seen.enabled = get(findobj(fig,'Tag','ceBrainstemApply'),'Enable'); seen.summary = summary.String;
        % BrainSTEM has no value for this row, so copying from it is refused.
        table.CellEditCallback(table,struct('Indices',[1 5],'NewData','Copy to session'));
        seen.rejected = table.Data{1,5};
        press(fig,'ceBrainstemCancel');
    end
end

function testActionsThatCrossOwnershipAreRefusedInTheDialog(t)
[api,ids] = brainstemTestServer('animal');
animal = api.records(['subject/',ids.subject]); animal.sex = 'F';
api.records(['subject/',ids.subject]) = animal;
session = brainstemTestSession(t.TestData.folder);
plan = ce.integrations.brainstem.planSync(session,'api',api,'timeZone','UTC');
seen = struct;
user(@sendAnimalThenCancel);
ce.ui.brainstem.reviewPlan(plan);
% BrainSTEM owns the animal: its value is proposed, and sending the session's is refused.
verifyEqual(t,seen.proposed,'Copy to session'); verifyEqual(t,seen.afterEdit,'Skip');
verifySubstring(t,seen.detail,'existing animal is not changed');
    function sendAnimalThenCancel(fig)
        table = findobj(fig,'Tag','ceBrainstemTable'); detail = findobj(fig,'Tag','ceBrainstemDetail');
        row = find(strcmp(table.Data(:,1),'Animal sex'));
        seen.proposed = table.Data{row,5};
        table.CellEditCallback(table,struct('Indices',[row 5],'NewData','Send to BrainSTEM'));
        seen.afterEdit = table.Data{row,5}; seen.detail = detail.String;
        press(fig,'ceBrainstemCancel');
    end
end

function testMenuRunsTheReviewedFlowAndHandsTheDraftToItsHost(t)
[api,ids] = brainstemTestServer('animal');
session = brainstemTestSession(t.TestData.folder);
fig = figure('Visible','off'); calls = struct('adopted',{{}},'logged',{{}});
host = struct('session',@() session,'adopt',@adopt,'log',@record,'api',api);
menu = ce.ui.brainstem.addMenu(fig,host,'Text','MenuSelectedFcn');
labels = arrayfun(@(item) item.Text,flipud(menu.Children),'UniformOutput',false)';
verifyEqual(t,labels,{'Synchronize metadata with BrainSTEM...','Get metadata from BrainSTEM...', ...
    'Send metadata to BrainSTEM...','Open session in BrainSTEM','Sign out of BrainSTEM'});

% Not linked yet: opening explains instead of launching a browser.
choose(menu,'Open session in BrainSTEM');
verifySubstring(t,calls.logged{end}{1},'not linked to BrainSTEM yet');

user(@(dialog) press(dialog,'ceBrainstemCancel'));
choose(menu,'Send metadata to BrainSTEM...');
verifyEmpty(t,calls.adopted); verifyEmpty(t,api.settings('writes'));

user(@(dialog) press(dialog,'ceBrainstemApply'));
choose(menu,'Send metadata to BrainSTEM...');
verifyEqual(t,numel(calls.adopted),1);
adopted = calls.adopted{1}{1};
verifyEqual(t,adopted.general.brainstem.subject_id,ids.subject);
verifyNotEmpty(t,adopted.epochs{2}.brainstemID);
% Session, recording and two epochs; the animal exists and is never written.
verifySubstring(t,calls.adopted{1}{2},'4 BrainSTEM record(s) written');
verifyEqual(t,size(api.settings('writes'),1),4);
    function adopt(candidate,message), calls.adopted{end+1} = {candidate,message}; end
    function record(message,priority), calls.logged{end+1} = {message,priority}; end
end

function testFileHostSavesWithTheRevisionGuard(t)
api = brainstemTestServer('animal');
session = brainstemTestSession(t.TestData.folder);
file = fullfile(t.TestData.folder,'rat01_day1.session.mat'); save(file,'session');
user(@(dialog) press(dialog,'ceBrainstemApply'));
result = ce.ui.brainstem.synchronizeFile(file,'push','api',api);
verifyEqual(t,result.saved,ce.io.canonicalPath(file));
verifySubstring(t,result.message,'Session file saved');
saved = ce.io.readSession(file);
verifyNotEmpty(t,saved.general.brainstem.session_id);

% The file changes while the review is open: nothing is sent and it is not overwritten.
edited = saved; edited.general.notes = 'second edit';
session = edited; save(file,'session'); %#ok<NASGU>
before = size(api.settings('writes'),1);
user(@changeFileThenApply);
verifyError(t,@() ce.ui.brainstem.synchronizeFile(file,'push','api',api),'ce:curation:FileRevisionChanged');
verifyEqual(t,size(api.settings('writes'),1),before);
verifyEqual(t,getfield(ce.io.readSession(file),'custom'),struct('keep',7)); %#ok<GFLD>
    function changeFileThenApply(dialog)
        session = edited; session.custom.keep = 7; save(file,'session');
        press(dialog,'ceBrainstemApply');
    end
end

function testResultIsLoggedWithoutAMessageBox(t)
% Priority 2 opens a message box in every host; the result of Apply must not.
api = brainstemTestServer('animal');
session = brainstemTestSession(t.TestData.folder);
file = fullfile(t.TestData.folder,'rat01_day1.session.mat'); save(file,'session');
fig = figure('Visible','off'); logged = {};
menu = ce.ui.brainstem.addMenu(fig,struct('file',@() file,'log',@record,'api',api),'Text','MenuSelectedFcn');
user(@(dialog) press(dialog,'ceBrainstemApply'));
choose(menu,'Send metadata to BrainSTEM...');
verifyEqual(t,numel(logged),1);
verifySubstring(t,logged{1}{1},'Session file saved'); verifyEqual(t,logged{1}{2},1);
verifyEmpty(t,findall(0,'Type','figure','-regexp','Tag','^Msgbox'));
    function record(message,priority), logged{end+1} = {message,priority}; end
end

% ---------------------------------------------------------------------------

function user(action)
% Act once on the next review dialog; on any error close it so uiwait returns.
watch = timer('Tag','ceBrainstemTestUser','ExecutionMode','fixedSpacing','Period',0.2,'StartDelay',0.2, ...
    'TasksToExecute',150,'TimerFcn',@look,'StopFcn',@(source,~) delete(source));
start(watch);
    function look(source,~)
        fig = findall(0,'Type','figure','Tag','ceBrainstemReview');
        % Wait until the dialog is built and blocking for input.
        if isempty(fig) || ~strcmp(get(fig(1),'waitstatus'),'waiting'), return; end
        try
            action(fig(1));
        catch exception
            warning('test:BrainstemDialogUser','%s',exception.message);
        end
        delete(findall(0,'Type','figure','Tag','ceBrainstemReview'));
        stop(source);
    end
end

function press(fig,tag)
button = findobj(fig,'Tag',tag);
button.Callback(button,[]);
end

function choose(menu,label)
item = findobj(menu,'Text',label);
item.MenuSelectedFcn(item,[]);
end
