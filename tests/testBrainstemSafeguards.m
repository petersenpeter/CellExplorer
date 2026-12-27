function tests = testBrainstemSafeguards
%TESTBRAINSTEMSAFEGUARDS What the BrainSTEM integration must never do unseen, against brainstemTestServer.
% No network. A token goes to its own server only, a copied epoch is not the
% original, a rename made in BrainSTEM is not undone, a record this login cannot
% read does not stop a synchronization, a date that cannot be read is not replaced,
% and a session that has a file is not taken for a new one. The computer's own
% setting for automatic synchronization and the path are put back after every test.
tests = functiontests(localfunctions);
end

function setup(t)
t.TestData.folder = tempname; mkdir(t.TestData.folder);
t.TestData.setting = ce.brainstem.autoSyncSetting;
t.TestData.path = path;
ce.brainstem.autoSyncSetting(true);
end

function teardown(t)
path(t.TestData.path);
if isappdata(0,'ceTestBrainstemLoad'), rmappdata(0,'ceTestBrainstemLoad'); end
ce.brainstem.autoSyncSetting(t.TestData.setting);
if isfolder(t.TestData.folder), rmdir(t.TestData.folder,'s'); end
end

function testTheEnvironmentTokenIsSentToItsOwnServerOnly(t)
% A stub client: the environment names https://env.test with a token, the client
% has a saved login for https://other.test, and load keeps what it was called with.
stub = fullfile(t.TestData.folder,'client'); package = fullfile(stub,'+brainstem'); mkdir(package);
writeFunction(fullfile(package,'env_defaults.m'),'function [url,token] = env_defaults(), url = ''https://env.test''; token = ''secret''; end');
writeFunction(fullfile(package,'load.m'),'function out = load(varargin), setappdata(0,''ceTestBrainstemLoad'',varargin); out = struct(''sessions'',[]); end');
writeFunction(fullfile(package,'save.m'),'function out = save(varargin), out = struct; end');
writeFunction(fullfile(package,'saved_token.m'),['function token = saved_token(url), token = ''''; ', ...
    'if strcmp(url,''https://other.test/''), token = ''kept''; end, end']);
addpath(stub,'-begin');
assumeEqual(t,fileparts(which('brainstem.env_defaults')),package,'The BrainSTEM client could not be replaced.');

% The environment's server gets the environment's token, however it is spelled.
verifyEqual(t,sentTo(ce.brainstem.connect('interactive',false)),{'https://env.test/','secret'});
verifyEqual(t,sentTo(ce.brainstem.connect('url','https://ENV.test','interactive',false)),{'https://ENV.test/','secret'});
% Another server, as a session file's link can name one, gets the login saved for
% it, and never the environment's token.
verifyEqual(t,sentTo(ce.brainstem.connect('url','https://other.test','interactive',false)),{'https://other.test/','kept'});
% A server without a login of its own is not contacted at all.
rmappdata(0,'ceTestBrainstemLoad');
verifyError(t,@() ce.brainstem.connect('url','https://unknown.test','interactive',false),'ce:brainstem:NotAuthenticated');
verifyFalse(t,isappdata(0,'ceTestBrainstemLoad'));
% A token that is passed is the caller's to give.
verifyEqual(t,sentTo(ce.brainstem.connect('url','https://unknown.test','token','given','interactive',false)), ...
    {'https://unknown.test/','given'});

% A session file that names another server: the unattended calls do not sign in there.
rmappdata(0,'ceTestBrainstemLoad');
session = brainstemTestSession(t.TestData.folder);
session.general.brainstem = struct('server','https://unknown.test/','session_id','00000000-0000-4000-8000-000000000001', ...
    'updated_at','2026-01-01T00:00:01.250000Z');
[~,report] = ce.brainstem.autoSync(session,'verbose',false);
verifyEqual(t,report.status,'notSignedIn');
[same,report] = ce.brainstem.loadSession(session,'verbose',false);
verifyEqual(t,report.status,'notSignedIn'); verifyEqual(t,same,session);
verifyEqual(t,ce.brainstem.remoteStatus(session,'verbose',false,'maxAge',0).state,'notSignedIn');
verifyFalse(t,isappdata(0,'ceTestBrainstemLoad'));
    function seen = sentTo(api)
        api.load('session','id','x');
        arguments = getappdata(0,'ceTestBrainstemLoad');
        settings = arguments{find(strcmp(arguments(1:2:end),'settings'),1)*2};
        seen = {settings.url,settings.token};
    end
end

function testACopiedEpochIsANewEpochAndNotTheOriginal(t)
[api,session] = linked(t);
first = session.epochs{1}.brainstemID; original = api.records(['epoch/',first]);
% As a copy made in the session editor before it left the id out, or made by hand
copy = session.epochs{1}; copy.name = 'sleep_duplicated'; copy.startTime = 100; copy.stopTime = 200;
session.epochs{3} = copy;
doc = ce.brainstem.localDocument(session);
verifyEqual(t,{doc.epochs.id},{first,session.epochs{2}.brainstemID,''});

% An automatic update creates no record, and leaves the original as it is.
before = size(writes(api),1);
[~,report] = ce.brainstem.autoSync(session,'api',api,'verbose',false);
verifyEqual(t,size(writes(api),1),before);
verifyEqual(t,api.records(['epoch/',first]),original);
verifyEqual(t,report.status,'needsReview'); verifyEqual(t,report.waiting,{'Epoch "sleep_duplicated"'});

% Reviewed, the copy becomes an epoch of its own.
plan = ce.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
verifyEqual(t,plan.creates,{'1 epoch(s)'});
result = ce.brainstem.applyPlan(session,plan,'api',api);
created = result.session.epochs{3}.brainstemID;
verifyNotEmpty(t,created); verifyNotEqual(t,created,first);
verifyEqual(t,getfield(api.records(['epoch/',created]),'name'),'sleep_duplicated'); %#ok<GFLD>
verifyEqual(t,api.records(['epoch/',first]),original);
end

function testAnEpochRenamedInBrainstemKeepsItsNameWhenItsTimesAreSent(t)
[api,session] = linked(t);
first = session.epochs{1}.brainstemID; second = session.epochs{2}.brainstemID;
% Renamed in BrainSTEM; its stop time corrected in the session.
record = touch(api,'epoch',first); record.name = 'pre-sleep'; api.records(['epoch/',first]) = record;
session.epochs{1}.stopTime = 550;
% Renamed on both sides, and its start time corrected in the session.
record = touch(api,'epoch',second); record.name = 'linear'; api.records(['epoch/',second]) = record;
session.epochs{2}.name = 'track'; session.epochs{2}.startTime = 610;

[updated,report] = ce.brainstem.autoSync(session,'api',api,'verbose',false);
verifyEqual(t,report.status,'sent');
record = api.records(['epoch/',first]);
verifyEqual(t,{record.name,record.end},{'pre-sleep','00:09:10'});       % the times, and BrainSTEM's name
record = api.records(['epoch/',second]);
verifyEqual(t,{record.name,record.start},{'linear','00:10:10'});
% Nothing is taken by an update, and the name both sides changed waits for a review.
verifyEqual(t,cellfun(@(epoch) epoch.name,updated.epochs,'UniformOutput',false),{'sleep','track'});
verifyEqual(t,report.waiting,{'Epoch "track"'});
verifyEqual(t,ce.brainstem.linkStatus(updated).review,{'Epoch "track"'});

% Loading the session takes the name only BrainSTEM changed, and names the other.
[loaded,report] = ce.brainstem.loadSession(updated,'api',api,'verbose',false);
verifyEqual(t,cellfun(@(epoch) epoch.name,loaded.epochs,'UniformOutput',false),{'pre-sleep','track'});
verifyEqual(t,loaded.epochs{1}.stopTime,550);
verifyEqual(t,report.differs,{'epoch "track"'});
plan = ce.brainstem.planSync(loaded,'api',api,'timeZone','UTC');
open = plan.items(~strcmp({plan.items.state},'same'));
verifyEqual(t,{open.key},{['epoch:',second]}); verifyEqual(t,open.state,'conflict');
% The next update sends nothing more.
before = size(writes(api),1);
ce.brainstem.autoSync(loaded,'api',api,'verbose',false);
verifyEqual(t,size(writes(api),1),before);
end

function testARecordThisLoginCannotReadDoesNotStopASynchronization(t)
[api,session] = linked(t);
link = session.general.brainstem;
% The session is also in a colleague's project and linked to their data storage:
% BrainSTEM lists the ids, and gives neither record to this login.
record = api.records(['session/',link.session_id]);
record.projects = [reshape(cellstr(record.projects),1,[]),{'00000000-0000-4000-8000-999999999901'}];
record.datastorage = {'00000000-0000-4000-8000-999999999902'};
api.records(['session/',record.id]) = record;
session.general.notes = 'Edited here';

plan = ce.brainstem.planSync(session,'api',api,'timeZone','UTC');
verifyFalse(t,any(ismember({'session.projects','session.datastorage'},{plan.items.key})));
verifyTrue(t,any(contains(plan.notes,'1 project(s) that you cannot read')));
verifyTrue(t,any(contains(plan.notes,'1 data storage(s) that you cannot read')));
[updated,report] = ce.brainstem.autoSync(session,'api',api,'verbose',false);
verifyEqual(t,report.status,'sent');
verifyEqual(t,getfield(api.records(['session/',link.session_id]),'description'),'<p>Edited here</p>'); %#ok<GFLD>
verifyEqual(t,updated.general.projects,session.general.projects);
verifyEqual(t,numel(updated.general.brainstem.project_ids),2);
[loaded,report] = ce.brainstem.loadSession(updated,'api',api,'verbose',false);
verifyNotEqual(t,report.status,'failed'); verifyEqual(t,loaded.general.projects,session.general.projects);

% The animal too: it is not compared, not looked up by name and not created again.
record = api.records(['session/',link.session_id]);
record.subjects = {'00000000-0000-4000-8000-999999999903'};
api.records(['session/',record.id]) = record;
updated.general.notes = 'Edited again'; updated.animal.sex = 'Female';
plan = ce.brainstem.planSync(updated,'api',api,'timeZone','UTC','createSubject',true);
verifyFalse(t,any(strncmp({plan.items.key},'subject.',8)));
verifyTrue(t,any(contains(plan.notes,'animal of the BrainSTEM session cannot be read')));
verifyEmpty(t,plan.missing); verifyEmpty(t,plan.creates);
before = size(writes(api),1);
[again,report] = ce.brainstem.autoSync(updated,'api',api,'verbose',false);
sent = writes(api);
verifyEqual(t,report.status,'sent'); verifyEqual(t,sent(before+1:end,1)',{'session'});
verifyEqual(t,again.general.brainstem.subject_id,link.subject_id);          % the link keeps its animal

% A server that cannot be reached is still a failure, not a record to skip.
dead = api; dead.load = @refused;
verifyError(t,@() ce.brainstem.planSync(session,'api',dead,'timeZone','UTC'),'BrainSTEM:load');
end

function testADateThatCannotBeReadIsNotReplacedUnseen(t)
% A session whose date was never in a form that could be sent, so BrainSTEM and the
% link hold none. BrainSTEM is then given a date.
api = brainstemTestServer('animal');
session = brainstemTestSession(t.TestData.folder);
session.general.date = '02-03-2026';                            % day first: not an ISO date
plan = ce.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
result = ce.brainstem.applyPlan(session,plan,'api',api);
session = result.session; link = session.general.brainstem;
record = touch(api,'session',link.session_id);
record.date_time = '2026-03-02T09:00:00Z'; record.description = '<p>Edited in BrainSTEM</p>';
api.records(['session/',record.id]) = record;

plan = ce.brainstem.planSync(session,'api',api,'timeZone','UTC');
when = plan.items(strcmp({plan.items.key},'session.date_time'));
verifyEqual(t,{when.state,when.action},{'conflict','skip'});
verifySubstring(t,when.note,'"02-03-2026 10:15:00"');
% Loading the session takes the notes, and leaves the date and time as they are.
[loaded,report] = ce.brainstem.loadSession(session,'api',api,'verbose',false);
verifyEqual(t,loaded.general.notes,'Edited in BrainSTEM');
verifyEqual(t,{loaded.general.date,loaded.general.time},{'02-03-2026','10:15:00'});
verifyEqual(t,report.differs,{'session date and time'});
verifyEqual(t,ce.brainstem.linkStatus(loaded).review,{'Session date and time'});
% A time that cannot be read, with a date that can: the same.
odd = session; odd.general.date = '2026-03-02'; odd.general.time = '10.15';
loaded = ce.brainstem.loadSession(odd,'api',api,'verbose',false);
verifyEqual(t,{loaded.general.date,loaded.general.time},{'2026-03-02','10.15'});
% The animal's birth date, which BrainSTEM owns: the same.
record = touch(api,'subject',link.subject_id); record.birth_date = '2025-06-01'; api.records(['subject/',record.id]) = record;
odd = session; odd.animal.birthDate = '01/06/2025';
loaded = ce.brainstem.loadSession(odd,'api',api,'verbose',false);
verifyEqual(t,loaded.animal.birthDate,'01/06/2025');
% An update sends no date, and a review can take BrainSTEM's.
before = api.records(['session/',link.session_id]);
ce.brainstem.autoSync(session,'api',api,'verbose',false);
verifyEqual(t,getfield(api.records(['session/',link.session_id]),'date_time'),before.date_time); %#ok<GFLD>
plan = ce.brainstem.planSync(session,'api',api,'timeZone','UTC','resolve','remote');
when = plan.items(strcmp({plan.items.key},'session.date_time'));
verifyEqual(t,when.action,'pull');
result = ce.brainstem.applyPlan(session,plan,'api',api);
verifyEqual(t,{result.session.general.date,result.session.general.time},{'2026-03-02','09:00:00'});

% A new session that is filled from BrainSTEM keeps such a date as well.
fresh = brainstemTestSession(t.TestData.folder); fresh.general.date = '02-03-2026';
[filled,report] = ce.brainstem.fillNewSession(fresh,'api',api,'verbose',false);
verifyEqual(t,report.status,'filled');
verifyEqual(t,filled.general.date,'02-03-2026');
verifyTrue(t,ismember('session date and time',report.differs));
end

function testASessionThatHasAFileIsNotTakenForANewOne(t)
[api,~] = linked(t);                                             % BrainSTEM has rat01_day1
before = size(writes(api),1);
% A folder that was renamed after its session file was made: the file carries the
% folder's name, the session its old one. The session is not linked.
folder = fullfile(t.TestData.folder,'data','renamed'); mkdir(folder);
session = brainstemTestSession(folder);
save(fullfile(folder,'renamed.session.mat'),'session');
[same,report] = ce.brainstem.loadSession(session,'api',api,'verbose',false);
verifyEqual(t,report.status,'notLinked'); verifyEqual(t,same,session);
% The older session.mat
delete(fullfile(folder,'renamed.session.mat')); save(fullfile(folder,'session.mat'),'session');
[same,report] = ce.brainstem.loadSession(session,'api',api,'verbose',false);
verifyEqual(t,report.status,'notLinked'); verifyEqual(t,same,session);
% The caller that loaded the session knows, and says so.
delete(fullfile(folder,'session.mat'));
[same,report] = ce.brainstem.loadSession(session,'api',api,'verbose',false,'isNew',false);
verifyEqual(t,report.status,'notLinked'); verifyEqual(t,same,session);
% Only a session without any file is filled from BrainSTEM and linked.
[filled,report] = ce.brainstem.loadSession(session,'api',api,'verbose',false);
verifyEqual(t,report.status,'filled'); verifyNotEmpty(t,filled.general.brainstem.session_id);
verifyEqual(t,size(writes(api),1),before);                      % nothing was sent
end

% ---------------------------------------------------------------------------

function [api,session,ids] = linked(t)
% A session pushed once: linked, with a recording and two epochs in BrainSTEM.
[api,ids] = brainstemTestServer('animal');
session = brainstemTestSession(t.TestData.folder);
plan = ce.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
result = ce.brainstem.applyPlan(session,plan,'api',api);
session = result.session;
end

function record = touch(api,model,id)
% The record saved again in BrainSTEM, as an edit there does: a later updated_at.
record = api.records([model,'/',id]);
clock = api.settings('clock') + 1; api.settings('clock') = clock;
record.updated_at = [char(datetime(2026,1,1,0,0,clock,'Format','yyyy-MM-dd''T''HH:mm:ss')),'.250000Z'];
api.records([model,'/',id]) = record;
end

function output = refused(varargin) %#ok<STOUT>
error('BrainSTEM:load','API error fetching https://x/: Error connecting to https://x/: Could not connect to server');
end

function list = writes(api), list = api.settings('writes'); end

function writeFunction(file,text)
fid = fopen(file,'w'); cleanup = onCleanup(@() fclose(fid)); fprintf(fid,'%s\n',text);
end
