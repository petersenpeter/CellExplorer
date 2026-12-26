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
plan = ce.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');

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
plan = ce.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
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
        % BrainSTEM has no value for this row, so getting it is refused.
        table.CellEditCallback(table,struct('Indices',[1 5],'NewData','Get from BrainSTEM'));
        seen.rejected = table.Data{1,5};
        press(fig,'ceBrainstemCancel');
    end
end

function testActionsThatCrossOwnershipAreRefusedInTheDialog(t)
[api,ids] = brainstemTestServer('animal');
animal = api.records(['subject/',ids.subject]); animal.sex = 'F';
api.records(['subject/',ids.subject]) = animal;
session = brainstemTestSession(t.TestData.folder);
plan = ce.brainstem.planSync(session,'api',api,'timeZone','UTC');
seen = struct;
user(@sendAnimalThenCancel);
ce.ui.brainstem.reviewPlan(plan);
% BrainSTEM owns the animal: its value is proposed, and sending the session's is refused.
verifyEqual(t,seen.proposed,'Get from BrainSTEM'); verifyEqual(t,seen.afterEdit,'Skip');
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

function testMergeIsOfferedForListsExplainedAndRefusedForSingleValues(t)
[api,~] = brainstemTestServer('animal');
session = brainstemTestSession(t.TestData.folder);
session.channelTags = struct('Ripple',struct('channels',4));
plan = ce.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
linked = getfield(ce.brainstem.applyPlan(session,plan,'api',api),'session'); %#ok<GFLD>
% Each side gains a tag the other lacks, the notes differ, and nothing was synchronized before.
record = api.records(['dataacquisition/',linked.general.brainstem.data_acquisition_id]);
record.details.channelTags{end+1} = struct('tag','Cortical','channels',{{0,1}},'groups',{{}});
api.records(['dataacquisition/',record.id]) = record;
linked.channelTags.Theta = struct('channels',1); linked.general.time = '11:11:11';
linked.general.brainstem.base = linked.general.brainstem.base([]);
plan = ce.brainstem.planSync(linked,'api',api,'timeZone','UTC');
seen = struct;
user(@tryActionsThenApply);
[reviewed,accepted] = ce.ui.brainstem.reviewPlan(plan);
verifyTrue(t,accepted);
verifyEqual(t,seen.choices,{'Send to BrainSTEM','Get from BrainSTEM','Merge','Skip'});
verifyEqual(t,seen.proposed,{'Different values','Merge'});
verifySubstring(t,seen.selected,'Nothing is removed');
verifySubstring(t,seen.send,'Removed from BrainSTEM: Cortical');
verifyEqual(t,seen.merged,'Merge'); verifySubstring(t,seen.mergeDetail,'BrainSTEM gains: Theta');
verifyEqual(t,seen.notes,'Skip'); verifySubstring(t,seen.notesDetail,'cannot be merged');
verifyLessThanOrEqual(t,seen.columns,seen.width);          % every column is visible without scrolling
verifyTrue(t,any(contains(seen.summary,'merging keeps both')));
verifyEqual(t,reviewed.items(strcmp({reviewed.items.key},'ephys.channelTags')).action,'merge');
verifyEqual(t,reviewed.items(strcmp({reviewed.items.key},'session.date_time')).action,'skip');
    function tryActionsThenApply(fig)
        table = findobj(fig,'Tag','ceBrainstemTable'); detail = findobj(fig,'Tag','ceBrainstemDetail');
        summary = findobj(fig,'Tag','ceBrainstemSummary'); seen.summary = summary.String;
        seen.choices = table.ColumnFormat{5}; seen.columns = sum(cell2mat(table.ColumnWidth));
        position = getpixelposition(table); seen.width = position(3);
        tags = find(strcmp(table.Data(:,1),'Channel tags')); notes = find(strcmp(table.Data(:,1),'Session date and time'));
        seen.proposed = table.Data(tags,4:5);
        table.CellSelectionCallback(table,struct('Indices',[tags 1])); seen.selected = strjoin(cellstr(detail.String),' ');
        table.CellEditCallback(table,struct('Indices',[tags 5],'NewData','Send to BrainSTEM')); seen.send = strjoin(cellstr(detail.String),' ');
        table.CellEditCallback(table,struct('Indices',[tags 5],'NewData','Merge'));
        seen.merged = table.Data{tags,5}; seen.mergeDetail = strjoin(cellstr(detail.String),' ');
        table.CellEditCallback(table,struct('Indices',[notes 5],'NewData','Merge'));
        seen.notes = table.Data{notes,5}; seen.notesDetail = strjoin(cellstr(detail.String),' ');
        press(fig,'ceBrainstemApply');
    end
end

function testMenuRunsTheReviewedFlowAndHandsTheDraftToItsHost(t)
[api,ids] = brainstemTestServer('animal');
session = brainstemTestSession(t.TestData.folder);
fig = figure('Visible','off'); calls = struct('adopted',{{}},'logged',{{}});
host = struct('session',@() session,'adopt',@adopt,'log',@record,'api',api);
menu = ce.ui.brainstem.addMenu(fig,host,'Text','MenuSelectedFcn');
labels = arrayfun(@(item) item.Text,flipud(menu.Children),'UniformOutput',false)';
% One way in: the review window offers send, get, merge and skip for every row.
verifyEqual(t,labels,{'Synchronize with BrainSTEM...','Open session in BrainSTEM','Update BrainSTEM automatically','Sign out of BrainSTEM'});

% The check mark shows this computer's setting for automatic updates and changes it.
setting = ce.brainstem.autoSyncSetting; restore = onCleanup(@() ce.brainstem.autoSyncSetting(setting));
automatic = findobj(menu,'Tag','ceBrainstemAutoSync');
states = {'off','on'};
verifyEqual(t,char(automatic.Checked),states{1+setting});
choose(menu,'Update BrainSTEM automatically');
verifyEqual(t,ce.brainstem.autoSyncSetting,~setting);
verifyEqual(t,char(automatic.Checked),states{1+~setting});
choose(menu,'Update BrainSTEM automatically');
verifyEqual(t,ce.brainstem.autoSyncSetting,setting);

% Not linked yet: opening explains instead of launching a browser.
choose(menu,'Open session in BrainSTEM');
verifySubstring(t,calls.logged{end}{1},'not linked to BrainSTEM yet');

user(@(dialog) press(dialog,'ceBrainstemCancel'));
choose(menu,'Synchronize with BrainSTEM...');
verifyEmpty(t,calls.adopted); verifyEmpty(t,api.settings('writes'));

user(@(dialog) press(dialog,'ceBrainstemApply'));
choose(menu,'Synchronize with BrainSTEM...');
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
[~,canonical] = ce.brainstem.readSessionFile(file);
verifyEqual(t,result.saved,canonical);
verifySubstring(t,result.message,'Session file saved');
saved = ce.brainstem.readSessionFile(file);
verifyNotEmpty(t,saved.general.brainstem.session_id);

% The file changes while the review is open: nothing is sent and it is not overwritten.
edited = saved; edited.general.notes = 'second edit';
session = edited; save(file,'session'); %#ok<NASGU>
before = size(api.settings('writes'),1);
user(@changeFileThenApply);
verifyError(t,@() ce.ui.brainstem.synchronizeFile(file,'push','api',api),'ce:brainstem:FileChanged');
verifyEqual(t,size(api.settings('writes'),1),before);
verifyEqual(t,getfield(ce.brainstem.readSessionFile(file),'custom'),struct('keep',7)); %#ok<GFLD>
    function changeFileThenApply(dialog)
        session = edited; session.custom.keep = 7; save(file,'session');
        press(dialog,'ceBrainstemApply');
    end
end

function testNotesAreComparedSideBySideAndTheirMergeCanBeEdited(t)
api = brainstemTestServer('animal');
session = brainstemTestSession(t.TestData.folder);
session.general.notes = ['Linear track in the dark',newline,'Good session',newline,'Two probes'];
plan = ce.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
linked = getfield(ce.brainstem.applyPlan(session,plan,'api',api),'session'); %#ok<GFLD>
id = linked.general.brainstem.session_id;
record = api.records(['session/',id]);
record.description = '<p>Linear track in the dark<br>Good session, a &lt; b<br>Two probes<br>Entered in BrainSTEM</p>';
api.records(['session/',id]) = record;
linked.general.notes = ['Linear track in the dark',newline,'Good session',newline,'A new line here',newline,'Two probes'];
plan = ce.brainstem.planSync(linked,'api',api,'timeZone','UTC');
seen = struct;
user(@compareMergeEditApply);
[reviewed,accepted] = ce.ui.brainstem.reviewPlan(plan);
verifyTrue(t,accepted);
% Not shown before a text row is selected; then both texts line by line.
verifyEqual(t,seen.before,'off'); verifyEqual(t,seen.visible,'on');
verifyEqual(t,seen.columns,{'','Session file','BrainSTEM'});
verifyEqual(t,seen.marks,{'';char(8800);char(8800);'';char(8800)});
verifyEqual(t,seen.left,{'Linear track in the dark';'Good session';'A new line here';'Two probes';''});
verifyEqual(t,seen.right,{'Linear track in the dark';'Good session, a < b';'';'Two probes';'Entered in BrainSTEM'});
% The merged text appears with Merge only, holds every line of both, and can be edited.
verifyEqual(t,seen.mergedBefore,'off'); verifyEqual(t,seen.mergedShown,'on');
verifyEqual(t,seen.merged,{'Linear track in the dark';'Good session';'A new line here';'Good session, a < b';'Two probes';'Entered in BrainSTEM'});
notes = reviewed.items(strcmp({reviewed.items.key},'session.description'));
verifyEqual(t,notes.action,'merge');
verifyEqual(t,notes.merged,['Linear track in the dark',newline,'Good session, a < b',newline,'A new line here',newline,'Two probes']);
% Both sides receive the edited text.
result = ce.brainstem.applyPlan(linked,reviewed,'api',api);
verifyEqual(t,result.session.general.notes,notes.merged);
stored = api.records(['session/',id]);
verifyEqual(t,stored.description,'<p>Linear track in the dark<br>Good session, a &lt; b<br>A new line here<br>Two probes</p>');
verifyTrue(t,all(strcmp({getfield(ce.brainstem.planSync(result.session,'api',api,'timeZone','UTC'),'items').state},'same'))); %#ok<GFLD>
    function compareMergeEditApply(fig)
        table = findobj(fig,'Tag','ceBrainstemTable'); compare = findobj(fig,'Tag','ceBrainstemCompare');
        box = findobj(fig,'Tag','ceBrainstemMerged');
        seen.before = char(compare.Visible);
        row = find(strcmp(table.Data(:,1),'Session notes'));
        table.CellSelectionCallback(table,struct('Indices',[row 1]));
        seen.visible = char(compare.Visible); seen.columns = reshape(compare.ColumnName,1,[]);
        plain = regexprep(regexprep(compare.Data,'<[^>]*>',''),'&nbsp;','');
        plain = strrep(strrep(strrep(plain,'&lt;','<'),'&gt;','>'),'&amp;','&');
        seen.marks = plain(:,1); seen.left = plain(:,2); seen.right = plain(:,3);
        seen.mergedBefore = char(box.Visible);
        table.CellEditCallback(table,struct('Indices',[row 5],'NewData','Merge'));
        seen.mergedShown = char(box.Visible); seen.merged = cellstr(box.String);
        box.String = {'Linear track in the dark';'Good session, a < b';'A new line here';'Two probes'};
        box.Callback(box,[]);
        press(fig,'ceBrainstemApply');
    end
end

function testStatusShowsWhileReadingAndSendingButNotBehindAQuestion(t)
% The server notes, at every request, what the status window says at that moment.
api = brainstemTestServer('animal');
session = brainstemTestSession(t.TestData.folder);
seen = struct('reads',{{}},'writes',{{}},'duringReview','?');
watched = api;
watched.load = @(model,varargin) noted('reads',@() api.load(model,varargin{:}));
watched.save = @(model,data) noted('writes',@() api.save(model,data));
user(@reviewThenApply);
[candidate,result] = ce.ui.brainstem.synchronize(session,'both','api',watched);
verifyNotEmpty(t,candidate); verifyEqual(t,numel(result.written),4);
% Before the review: what is being read. After Apply: what is being sent, then the check.
planning = seen.reads(1:find(strcmp(seen.reads,'Checking what BrainSTEM now holds: session ...'),1)-1);
verifyTrue(t,all(startsWith(planning,'Reading from BrainSTEM: ')));
verifyEqual(t,planning{1},'Reading from BrainSTEM: session ...');
verifyTrue(t,any(strcmp(planning,'Reading from BrainSTEM: animal ...')));
verifyEqual(t,seen.writes,{'Sending to BrainSTEM: session ...','Sending to BrainSTEM: recording ...', ...
    'Sending to BrainSTEM: epochs ...','Sending to BrainSTEM: epochs ...'});
verifyTrue(t,any(strcmp(seen.reads,'Checking what BrainSTEM now holds: recording ...')));
% The window is gone while the review is open, and when the synchronization has ended.
verifyEqual(t,seen.duringReview,'none');
verifyEmpty(t,findall(0,'Type','figure','Tag','ceBrainstemStatus'));
% A failure does not leave it behind either.
failing = api; failing.load = @noConnection;
verifyError(t,@() ce.ui.brainstem.synchronize(session,'both','api',failing),'test:Network');
verifyEmpty(t,findall(0,'Type','figure','Tag','ceBrainstemStatus'));
    function output = noted(kind,call)
        window = findall(0,'Type','figure','Tag','ceBrainstemStatus');
        text = 'none'; if ~isempty(window), text = get(window(1),'UserData'); end
        seen.(kind){end+1} = text;
        output = call();
    end
    function output = noConnection(varargin) %#ok<STOUT>
        error('test:Network','no connection');
    end
    function reviewThenApply(dialog)
        window = findall(0,'Type','figure','Tag','ceBrainstemStatus');
        seen.duringReview = 'none'; if ~isempty(window), seen.duringReview = get(window(1),'UserData'); end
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
choose(menu,'Synchronize with BrainSTEM...');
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
