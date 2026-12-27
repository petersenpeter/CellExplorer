function tests = testBrainstemAutoSync
%TESTBRAINSTEMAUTOSYNC Unit count and unattended synchronization, against brainstemTestServer.
% No network. The computer's own setting for automatic synchronization is put back
% after every test.
tests = functiontests(localfunctions);
end

function setup(t)
t.TestData.folder = tempname; mkdir(t.TestData.folder);
t.TestData.setting = ce.brainstem.autoSyncSetting;
ce.brainstem.autoSyncSetting(true);
end

function teardown(t)
ce.brainstem.autoSyncSetting(t.TestData.setting);
if isfolder(t.TestData.folder), rmdir(t.TestData.folder,'s'); end
end

function testUnitCountGoesToTheStandardFieldOfTheRecording(t)
[api,session] = linked(t);
before = size(writes(api),1);

% Without a count the field is not compared at all.
plan = ce.brainstem.planSync(session,'api',api,'timeZone','UTC');
verifyFalse(t,any(strcmp({plan.items.key},'ephys.nUnits')));

plan = ce.brainstem.planSync(session,'api',api,'timeZone','UTC','nUnits',37);
item = plan.items(strcmp({plan.items.key},'ephys.nUnits'));
verifyEqual(t,{item.state,item.action,item.owner,item.forbidden},{'localChanged','push','local','pull'});
verifyEmpty(t,plan.creates); verifyEmpty(t,plan.missing);
result = ce.brainstem.applyPlan(session,plan,'api',api);
sent = writes(api);
verifyEqual(t,size(sent,1),before+1);
verifyEqual(t,sent(end,:),{'dataacquisition',jsonencode(struct('id',session.general.brainstem.data_acquisition_id, ...
    'extra_fields',struct('nUnits',37)))});
verifyEqual(t,result.written,{'Set the number of units of the recording (37)'});
record = api.records(['dataacquisition/',session.general.brainstem.data_acquisition_id]);
verifyEqual(t,record.extra_fields.nUnits,37);
verifyEqual(t,record.details.nChannels,4);                 % 'details' was not touched
session = result.session;

% The same count again changes nothing; another count is a change in the session.
plan = ce.brainstem.planSync(session,'api',api,'timeZone','UTC','nUnits',37);
verifyTrue(t,all(strcmp({plan.items.state},'same')));
plan = ce.brainstem.planSync(session,'api',api,'timeZone','UTC','nUnits',40);
item = plan.items(strcmp({plan.items.key},'ephys.nUnits'));
verifyEqual(t,{item.state,item.action},{'localChanged','push'});

% A later synchronization without a count leaves the stored one alone.
plan = ce.brainstem.planSync(session,'api',api,'timeZone','UTC');
verifyTrue(t,all(strcmp({plan.items.state},'same')));
result = ce.brainstem.applyPlan(session,plan,'api',api);
verifyFalse(t,result.changed);

% The count in BrainSTEM is never copied to the session.
record.extra_fields.nUnits = 12; api.records(['dataacquisition/',record.id]) = record;
plan = ce.brainstem.planSync(session,'api',api,'timeZone','UTC','direction','pull','nUnits',37);
item = plan.items(strcmp({plan.items.key},'ephys.nUnits'));
verifyEqual(t,item.action,'skip');
verifyError(t,@() ce.brainstem.planSync(session,'api',api,'nUnits',1.5),'MATLAB:InputParser:ArgumentFailedValidation');
end

function testUnitCountIsLeftOutWhereTheProjectDoesNotUseTheField(t)
[api,session,ids] = linked(t);
api.records.remove(['extrafield/',ids.unitsField]); api.settings('extraFields') = {};
session.extracellular.nSamples = 610000;
% Known when the plan is made: the row is skipped with the reason, before anything is sent.
plan = ce.brainstem.planSync(session,'api',api,'timeZone','UTC','nUnits',37);
item = plan.items(strcmp({plan.items.key},'ephys.nUnits'));
verifyEqual(t,{item.action,item.forbidden},{'skip','push'});
verifySubstring(t,item.note,'does not use the standard field');
before = size(writes(api),1);
result = ce.brainstem.applyPlan(session,plan,'api',api);
verifyEqual(t,result.written,{'Updated extracellular electrophysiology recording (nSamples)'});
verifyEqual(t,size(writes(api),1),before+1);              % no request was made for the count
% A plan edited to send it anyway, or to copy the count from BrainSTEM, is refused.
plan.items(strcmp({plan.items.key},'ephys.nUnits')).action = 'push';
verifyError(t,@() ce.brainstem.applyPlan(session,plan,'api',api),'ce:brainstem:InvalidPlan');
% The unattended route says why, once, and sends the rest.
[~,report] = ce.brainstem.autoSync(result.session,'api',api,'nUnits',37,'verbose',false);
verifyEqual(t,report.status,'needsReview'); verifySubstring(t,report.message,'does not use the standard field');
session.extracellular.nSamples = 620000;
[~,report] = ce.brainstem.autoSync(session,'api',api,'nUnits',37,'verbose',false);
verifyEqual(t,report.status,'sent'); verifySubstring(t,report.message,'does not use the standard field');
% Once the project uses the field, the count is proposed again.
api.add('extrafield',struct('key','nUnits','record_kind','data_acquisition','record_types',{{'ExtracellularEphys'}}, ...
    'projects',{{ids.project}})); api.settings('extraFields') = {'nUnits'};
plan = ce.brainstem.planSync(result.session,'api',api,'timeZone','UTC','nUnits',37);
verifyEqual(t,plan.items(strcmp({plan.items.key},'ephys.nUnits')).action,'push');
% A server without the resource: the same, with its own reason.
old = api; old.load = @(model,varargin) withoutExtraFields(api,model,varargin{:});
plan = ce.brainstem.planSync(result.session,'api',old,'timeZone','UTC','nUnits',37);
item = plan.items(strcmp({plan.items.key},'ephys.nUnits'));
verifyEqual(t,item.action,'skip'); verifySubstring(t,item.note,'does not offer the standard field');
    function output = withoutExtraFields(api,model,varargin)
        if strcmp(model,'extrafield'), error('BrainSTEM:load','API error fetching extrafield: 404 Not Found'); end
        output = api.load(model,varargin{:});
    end
end

function testMeasuredValuesAndTheUnitCountAreSentAndNoRecordIsCreated(t)
[api,session] = linked(t);
session.extracellular.nSamples = 610000;                    % measured
session.epochs{2}.stopTime = 1700;                          % measured, epoch exists in BrainSTEM
session.epochs{3} = struct('name','sleep2','startTime',1800,'stopTime',2400);   % would be created
before = size(writes(api),1);

[updated,report] = ce.brainstem.autoSync(session,'api',api,'nUnits',37,'verbose',false);
sent = writes(api);
verifyEqual(t,report.status,'sent');
verifyEqual(t,sent(before+1:end,1)',{'dataacquisition','dataacquisition','epoch'});
verifySubstring(t,sent{before+1,2},'"nSamples":610000');
verifySubstring(t,sent{before+2,2},'"extra_fields":{"nUnits":37}');
verifySubstring(t,sent{end,2},'"end":"00:28:20"');
verifyEqual(t,report.written{2},'Set the number of units of the recording (37)');
verifyEqual(t,rmfield(updated.general,'brainstem'),rmfield(session.general,'brainstem'));
% The new epoch would be a record: it is not created, it is named, and the link says
% that it waits for a review.
verifyEqual(t,numel(updated.epochs),3);
verifyFalse(t,isfield(updated.epochs{3},'brainstemID'));
verifySubstring(t,report.message,'Not sent, because they need a review');
verifyEqual(t,numel(report.waiting),1);
status = ce.brainstem.linkStatus(updated);
verifyEqual(t,status.review,report.waiting); verifyEqual(t,status.text,'Linked, 1 to review');
verifySubstring(t,status.detail,report.waiting{1});

% Nothing left to send: no write, and the reviewed synchronization still sees the rest.
[again,report] = ce.brainstem.autoSync(updated,'api',api,'nUnits',37,'verbose',false);
verifyEqual(t,report.status,'needsReview'); verifyEqual(t,size(writes(api),1),size(sent,1));
verifyEqual(t,again,updated);
plan = ce.brainstem.planSync(updated,'api',api,'timeZone','UTC');
pending = plan.items(~strcmp({plan.items.state},'same'));
verifyEqual(t,{pending.key},{'epoch:local:3'});
% Reviewed and applied as proposed, nothing waits any longer.
result = ce.brainstem.applyPlan(updated,plan,'api',api);
verifyEmpty(t,ce.brainstem.linkStatus(result.session).review);
verifyFalse(t,isfield(result.session.general.brainstem,'needs_review'));
% A review that leaves a row as it is says so in the link.
result.session.general.notes = 'Edited after the review';
plan = ce.brainstem.planSync(result.session,'api',api,'timeZone','UTC');
plan.items(strcmp({plan.items.key},'session.description')).action = 'skip';
skipped = ce.brainstem.applyPlan(result.session,plan,'api',api);
verifyEqual(t,ce.brainstem.linkStatus(skipped.session).review,{'Session notes'});
end

function testAnUpdateSendsWhatChangedOnlyInTheSession(t)
% What the session editor sends when it closes: changes made only in the session,
% and the measured values. Never what both sides changed, never a new record.
[api,session] = linked(t);
api.add('datastorage',struct('name','NYUshare_Peter'));
link = session.general.brainstem;
session.general.notes = 'Edited in the editor';                 % changed here only
session.channelTags.Bad.channels = [1 4];                       % changed here only
session.epochs{1}.name = 'home cage';                           % changed here only
session.general.date = '2026-03-03';                            % changed on both sides (below)
session.extracellular.nSamples = 610000;                        % measured; BrainSTEM changed it too
session.animal.sex = 'Female';                                  % BrainSTEM owns the animal
session.general.repositories = {'NYUshare_Peter'};              % a link would be a record
session.epochs{3} = struct('name','sleep2','startTime',1800,'stopTime',2400);   % would be a record
remote = api.records(['session/',link.session_id]); remote.date_time = '2026-03-04T10:15:00Z';
api.records(['session/',remote.id]) = remote;
record = api.records(['dataacquisition/',link.data_acquisition_id]); record.details.nSamples = 5;
api.records(['dataacquisition/',record.id]) = record;
before = size(writes(api),1);

[updated,report] = ce.brainstem.autoSync(session,'api',api,'verbose',false);
sent = writes(api);
verifyEqual(t,report.status,'sent');
% What was left for a review is named.
verifySubstring(t,report.message,'Not sent, because they need a review');
verifySubstring(t,report.message,'Session date and time');
verifyEqual(t,sent(before+1:end,1)',{'session','dataacquisition','epoch'});
verifyEqual(t,fieldnames(jsondecode(sent{before+1,2}))',{'description','id'});      % the notes, not the date
verifySubstring(t,sent{before+2,2},'"nSamples":610000'); verifySubstring(t,sent{before+2,2},'"channels":[0,3]');
verifySubstring(t,sent{before+3,2},'"name":"home cage"');
% Left for a review: the date both sides changed, the animal, the storage link, the new epoch.
after = api.records(['session/',link.session_id]);
verifyEqual(t,after.date_time,'2026-03-04T10:15:00Z');
verifyFalse(t,isfield(after,'datastorage') && ~isempty(after.datastorage));
verifyEqual(t,getfield(api.records(['subject/',link.subject_id]),'sex'),'M'); %#ok<GFLD>
verifyFalse(t,isfield(updated.epochs{3},'brainstemID'));
% Nothing was taken from BrainSTEM, and the session is otherwise as it was.
verifyEqual(t,rmfield(updated.general,'brainstem'),rmfield(session.general,'brainstem'));
verifyEqual(t,updated.animal,session.animal);
plan = ce.brainstem.planSync(updated,'api',api,'timeZone','UTC');
open = plan.items(~strcmp({plan.items.state},'same'));
verifyEqual(t,sort({open.key}),sort({'session.date_time','session.datastorage','subject.sex','epoch:local:3'}));
% The same four are kept in the link, for the windows to show.
verifyEqual(t,sort(ce.brainstem.linkStatus(updated).review),sort({open.label}));
verifyEqual(t,ce.brainstem.linkStatus(updated).text,'Linked, 4 to review');
% Nothing changed since: nothing is sent, and what still waits is named again.
[~,report] = ce.brainstem.autoSync(updated,'api',api,'verbose',false);
verifyEqual(t,report.status,'needsReview'); verifyEqual(t,size(writes(api),1),size(sent,1));
verifySubstring(t,report.message,'BrainSTEM was not updated. Not sent, because they need a review');
% A session in step with BrainSTEM says nothing.
[other,settled] = linked(t);
[~,report] = ce.brainstem.autoSync(settled,'api',other,'verbose',false);
verifyEqual(t,report.status,'inSync'); verifyEmpty(t,report.message);
verifyEmpty(t,ce.brainstem.linkStatus(settled).review);
end

function testAutoSyncNeverAsksCreatesOrFails(t)
api = brainstemTestServer('animal');
session = brainstemTestSession(t.TestData.folder);

% Not linked: nothing is read or sent, whatever BrainSTEM holds.
dead = struct('url',api.url,'load',@(varargin) error('test:Network','read'),'save',@(varargin) error('test:Network','write'));
[same,report] = ce.brainstem.autoSync(session,'api',dead,'nUnits',5,'verbose',false);
verifyEqual(t,report.status,'notLinked'); verifyEqual(t,same,session);

% Linked, but BrainSTEM has no recording yet: it is not created here.
plan = ce.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
plan.items = arrayfun(@skipRecording,plan.items);
result = ce.brainstem.applyPlan(session,plan,'api',api);
verifyEmpty(t,result.session.general.brainstem.data_acquisition_id);
before = size(writes(api),1);
[~,report] = ce.brainstem.autoSync(result.session,'api',api,'nUnits',5,'verbose',false);
verifyEqual(t,report.status,'needsReview'); verifyEqual(t,size(writes(api),1),before);
verifySubstring(t,report.message,'no extracellular recording');

% A failure is a warning, never an error, and the session comes back as it was.
[api,session] = linked(t);
api.settings('failOn') = 'dataacquisition';
[same,report] = verifyWarning(t,@() ce.brainstem.autoSync(session,'api',api,'nUnits',5,'verbose',false), ...
    'ce:brainstem:AutoSync');
verifyEqual(t,report.status,'failed'); verifyEqual(t,same,session);
[same,report] = verifyWarning(t,@() ce.brainstem.autoSync(session,'api',dead,'nUnits',5,'verbose',false), ...
    'ce:brainstem:AutoSync');
verifyEqual(t,report.status,'failed'); verifyEqual(t,same,session);

% Switched off on this computer.
ce.brainstem.autoSyncSetting(false);
verifyFalse(t,ce.brainstem.autoSyncSetting);
[~,report] = ce.brainstem.autoSync(session,'api',dead,'nUnits',5,'verbose',false);
verifyEqual(t,report.status,'off');
    function item = skipRecording(item)
        if strncmp(item.key,'ephys.',6), item.action = 'skip'; end
    end
end

function testSavedLoginIsUsedWithoutOpeningALogin(t)
% connect('interactive',false) takes the login a client saved, through the client
% when it offers that, and stops without one. The stub client records its calls.
stub = fullfile(t.TestData.folder,'client'); package = fullfile(stub,'+brainstem'); mkdir(package);
writeFunction(fullfile(package,'env_defaults.m'),'function [url,token] = env_defaults(), url = ''https://env.test''; token = ''''; end');
writeFunction(fullfile(package,'load.m'),'function out = load(varargin), out = struct(''sessions'',[]); end');
writeFunction(fullfile(package,'save.m'),'function out = save(varargin), out = struct; end');
writeFunction(fullfile(package,'saved_token.m'),['function token = saved_token(url), token = ''''; ', ...
    'if strcmp(url,''https://saved.test/''), token = ''kept''; end, end']);
before = path; restore = onCleanup(@() path(before));
addpath(stub,'-begin');
verifyEqual(t,fileparts(which('brainstem.saved_token')),package);
verifyError(t,@() ce.brainstem.connect('interactive',false),'ce:brainstem:NotAuthenticated');
api = ce.brainstem.connect('url','https://saved.test','interactive',false);
verifyEqual(t,api.url,'https://saved.test/');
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

function list = writes(api), list = api.settings('writes'); end

function writeFunction(file,text)
fid = fopen(file,'w'); cleanup = onCleanup(@() fclose(fid)); fprintf(fid,'%s\n',text);
end
