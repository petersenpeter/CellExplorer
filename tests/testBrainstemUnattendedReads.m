function tests = testBrainstemUnattendedReads
%TESTBRAINSTEMUNATTENDEDREADS Filling a new session from BrainSTEM and the status on load.
% Against brainstemTestServer: no network. The computer's own setting for automatic
% synchronization is put back after every test.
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

% --- filling a new session ---------------------------------------------------

function testNewSessionTakesWhatItLacksAndIsLinked(t)
[api,first,ids] = linked(t);
before = size(writes(api),1);
[filled,report] = ce.brainstem.fillNewSession(templateSession(t),'api',api, ...
    'defaults',{'animal.name','epochs'},'verbose',false);
verifyEqual(t,report.status,'filled');
verifyEqual(t,size(writes(api),1),before);                    % nothing was sent
% The animal, with BrainSTEM's name in place of the folder's guess
verifyEqual(t,filled.animal.name,'rat01'); verifyEqual(t,filled.animal.sex,'Male');
verifyEqual(t,filled.animal.species,'Rat'); verifyEqual(t,filled.animal.strain,'Long Evans');
verifyEqual(t,filled.animal.geneticLine,'Wild type');
% Session details
verifyEqual(t,filled.general.notes,['First line',newline,'a < b']);
verifyEqual(t,filled.general.projects,'Place cells');
verifyNotEmpty(t,regexp(filled.general.date,'^2026-03-0[123]$','once'));   % in this computer's time zone
verifyEqual(t,filled.channelTags.Bad.channels,4);
% BrainSTEM's epochs replace the placeholder, each linked to its record
verifyEqual(t,cellfun(@(epoch) epoch.name,filled.epochs,'UniformOutput',false),{'sleep','maze'});
verifyEqual(t,filled.epochs{2}.stopTime,1800.5);
verifyEqual(t,sort(cellfun(@(epoch) epoch.brainstemID,filled.epochs,'UniformOutput',false)), ...
    sort(cellfun(@(epoch) epoch.brainstemID,first.epochs,'UniformOutput',false)));
% What the data files say is not taken from BrainSTEM
verifyEqual(t,filled.extracellular.sr,20000); verifyFalse(t,isfield(filled.extracellular,'nSamples'));
verifyEqual(t,filled.custom.keep,42);
% Linked, as after a synchronization
block = filled.general.brainstem;
verifyEqual(t,block.session_id,first.general.brainstem.session_id);
verifyEqual(t,block.subject_id,ids.subject); verifyEqual(t,block.server,api.url);
verifyNotEmpty(t,block.updated_at);
verifySubstring(t,report.message,'was found in BrainSTEM and is linked to it');
verifyTrue(t,all(ismember({'animal name','animal sex','projects','session notes','2 epochs'},report.filled)));
% The recording details differ and are named, not copied
verifyTrue(t,ismember('sampling rate (hz)',report.differs));
verifySubstring(t,report.message,'Review with Synchronize with BrainSTEM');
verifyTrue(t,ce.brainstem.validateSession(filled).valid);

% A second call finds the session linked and reads nothing.
quiet = api; quiet.load = @unreachable;
[again,report] = ce.brainstem.fillNewSession(filled,'api',quiet,'verbose',false);
verifyEqual(t,report.status,'linked'); verifyEqual(t,again,filled);
end

function testValuesTheSessionHasAreNeverReplaced(t)
api = linked(t);
session = templateSession(t);
session.general.notes = 'Notes: from the xml file';
session.general.date = '2025-01-01';
session.animal.sex = 'Female';
session.channelTags.Theta.channels = 2;
session.epochs = {struct('name','maze','startTime',0,'stopTime',900),struct('name','rest','startTime',900,'stopTime',1000)};
[filled,report] = ce.brainstem.fillNewSession(session,'api',api,'verbose',false);
verifyEqual(t,report.status,'filled');
verifyEqual(t,filled.general.notes,'Notes: from the xml file');
verifyEqual(t,filled.general.date,'2025-01-01');
verifyEqual(t,filled.animal.sex,'Female');
verifyEqual(t,filled.animal.name,'data');                    % no 'defaults': the name is the session's own
verifyEqual(t,fieldnames(filled.channelTags),{'Theta'});
% The session's epochs stay, with their times; the one BrainSTEM has under the same
% name is linked, and BrainSTEM's other epoch is not added.
verifyEqual(t,cellfun(@(epoch) epoch.name,filled.epochs,'UniformOutput',false),{'maze','rest'});
verifyEqual(t,filled.epochs{1}.stopTime,900);
verifyTrue(t,isfield(filled.epochs{1},'brainstemID') && ~isempty(filled.epochs{1}.brainstemID));
verifyFalse(t,isfield(filled.epochs{2},'brainstemID'));
% What was missing is still filled, and every difference is named.
verifyEqual(t,filled.animal.species,'Rat'); verifyEqual(t,filled.general.projects,'Place cells');
verifyTrue(t,all(ismember({'session notes','session date and time','animal sex','channel tags','epoch "maze"','epoch "sleep"'},report.differs)));
verifyFalse(t,any(ismember({'session notes','animal sex','channel tags'},report.filled)));
% The differences are there for the reviewed synchronization.
plan = ce.brainstem.planSync(filled,'api',api);
pending = plan.items(strcmp({plan.items.state},'conflict'));
verifyTrue(t,all(ismember({'session.description','session.date_time','subject.sex','ephys.channelTags'},{pending.key})));
end

function testNewSessionIsLeftAloneWhenBrainstemCannotHelp(t)
[api,first] = linked(t);
session = templateSession(t);
% No session of that name: one lookup, nothing changed, nothing said.
other = session; other.general.name = 'rat01_day9';
[same,report] = ce.brainstem.fillNewSession(other,'api',api,'defaults',{'animal.name','epochs'},'verbose',false);
verifyEqual(t,report.status,'notFound'); verifyEqual(t,same,other); verifyEmpty(t,report.message);
% Two sessions of that name: not guessed.
record = api.records(['session/',first.general.brainstem.session_id]);
api.add('session',rmfield(record,'id'));
[same,report] = ce.brainstem.fillNewSession(session,'api',api,'verbose',false);
verifyEqual(t,report.status,'failed'); verifyEqual(t,same,session);
verifySubstring(t,report.message,'The session was not filled from BrainSTEM: 2 BrainSTEM sessions');
% BrainSTEM does not answer: the session is returned as it was, without an error.
down = api; down.load = @unreachable;
[same,report] = ce.brainstem.fillNewSession(session,'api',down,'verbose',false);
verifyEqual(t,report.status,'failed'); verifyEqual(t,same,session);
verifySubstring(t,report.message,'BrainSTEM was read.');
% Switched off with the automatic updates: BrainSTEM is not read at all.
ce.brainstem.autoSyncSetting(false);
[same,report] = ce.brainstem.fillNewSession(session,'api',down,'verbose',false);
verifyEqual(t,report.status,'off'); verifyEqual(t,same,session);
end

function testWhatDoesNotFitIsLeftOutAndTheRestIsTaken(t)
[api,first] = linked(t);
names = api.records.keys;
api.records.remove(names(strncmp(names,'epoch/',6)));
% A recording with one electrode group: BrainSTEM's tag on group 2 cannot be held.
session = templateSession(t);
session.extracellular.electrodeGroups = struct('channels',{{1:4}});
[filled,report] = ce.brainstem.fillNewSession(session,'api',api,'defaults',{'epochs'},'verbose',false);
verifyEqual(t,report.status,'filled');
verifyFalse(t,isfield(filled,'channelTags'));
verifyTrue(t,any(strncmp(report.differs,'channel tags (does not fit this session: ',41)));
verifyEqual(t,filled.animal.sex,'Male'); verifyEqual(t,filled.general.notes,['First line',newline,'a < b']);
% BrainSTEM has no epochs: the placeholder epoch stays.
verifyEqual(t,filled.epochs,session.epochs);
verifyEqual(t,filled.general.brainstem.session_id,first.general.brainstem.session_id);
verifyTrue(t,ce.brainstem.validateSession(filled).valid);
end

% --- status on load ----------------------------------------------------------

function testStatusSaysWhatChangedInBrainstemSinceTheLastSynchronization(t)
[api,session] = linked(t);
block = session.general.brainstem;
verifyNotEmpty(t,block.updated_at);
before = size(writes(api),1);
status = ce.brainstem.remoteStatus(session,'api',api,'verbose',false,'maxAge',0);
verifyEqual(t,{status.state,status.asked},{'unchanged',true}); verifyEmpty(t,status.message);
verifyEqual(t,size(writes(api),1),before);

% An edit in BrainSTEM to the notes and to an epoch
touch(api,'session',block.session_id);
touch(api,'epoch',session.epochs{2}.brainstemID);
status = ce.brainstem.remoteStatus(session,'api',api,'verbose',false,'maxAge',0);
verifyEqual(t,status.state,'changed'); verifyEqual(t,status.changed,{'session','epochs'});
verifySubstring(t,status.message,'BrainSTEM has changes to session "rat01_day1" since it was last synchronized (');
verifySubstring(t,status.message,'): session, epochs. Review them with Synchronize with BrainSTEM');
touch(api,'subject',block.subject_id); touch(api,'dataacquisition',block.data_acquisition_id);
status = ce.brainstem.remoteStatus(session,'api',api,'verbose',false,'maxAge',0);
verifyEqual(t,status.changed,{'session','animal','recording','epochs'});

% A synchronization settles it, also when no compared value differs.
plan = ce.brainstem.planSync(session,'api',api,'timeZone','UTC');
verifyTrue(t,all(strcmp({plan.items.state},'same')));
result = ce.brainstem.applyPlan(session,plan,'api',api);
verifyTrue(t,result.changed);                                  % the kept time moved on: the file is saved
status = ce.brainstem.remoteStatus(result.session,'api',api,'verbose',false,'maxAge',0);
verifyEqual(t,status.state,'unchanged');

% An epoch added in BrainSTEM counts; a session removed there is said.
api.add('epoch',struct('name','extra','session',block.session_id));
status = ce.brainstem.remoteStatus(result.session,'api',api,'verbose',false,'maxAge',0);
verifyEqual(t,status.changed,{'epochs'});
api.records.remove(['session/',block.session_id]);
status = ce.brainstem.remoteStatus(result.session,'api',api,'verbose',false,'maxAge',0);
verifyEqual(t,status.state,'missing'); verifySubstring(t,status.message,'was not found');
end

function testStatusNeverAsksWhereItCannotTell(t)
[api,session] = linked(t);
down = api; down.load = @unreachable;
% Not linked, linked before the time was kept, linked to another server, switched off
plain = brainstemTestSession(t.TestData.folder);
verifyEqual(t,ce.brainstem.remoteStatus(plain,'api',down,'verbose',false).state,'notLinked');
old = session; old.general.brainstem = rmfield(old.general.brainstem,'updated_at');
verifyEqual(t,ce.brainstem.remoteStatus(old,'api',down,'verbose',false).state,'unknown');
other = down; other.url = 'https://other.test/';
verifyEqual(t,ce.brainstem.remoteStatus(session,'api',other,'verbose',false).state,'unknown');
% A failure is an answer, not an error or a warning.
lastwarn('');
status = ce.brainstem.remoteStatus(session,'api',down,'verbose',false,'maxAge',0);
verifyEqual(t,status.state,'failed'); verifySubstring(t,status.message,'BrainSTEM was read.');
verifyEmpty(t,lastwarn);
ce.brainstem.autoSyncSetting(false);
verifyEqual(t,ce.brainstem.remoteStatus(session,'api',down,'verbose',false,'maxAge',0).state,'off');
end

function testStatusIsNotAskedForTwiceWithinItsAge(t)
% Its own server address, so that no other test's answer is found.
[api,ids] = brainstemTestServer('animal'); %#ok<ASGLU>
api.url = sprintf('https://status-%s.test/',strrep(char(java.util.UUID.randomUUID),'-',''));
session = brainstemTestSession(t.TestData.folder);
result = ce.brainstem.applyPlan(session,ce.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC'),'api',api);
session = result.session;
first = ce.brainstem.remoteStatus(session,'api',api,'verbose',false);
verifyEqual(t,{first.state,first.asked},{'unchanged',true});
down = api; down.load = @unreachable;
again = ce.brainstem.remoteStatus(session,'api',down,'verbose',false);
verifyEqual(t,{again.state,again.asked},{'unchanged',false});
% A synchronization changes the kept time: the earlier answer no longer applies.
session.general.brainstem.updated_at = '2030-01-01T00:00:00Z';
status = ce.brainstem.remoteStatus(session,'api',api,'verbose',false);
verifyEqual(t,{status.state,status.asked},{'unchanged',true});
end

function testAnUnattendedUpdateDoesNotHideWhatBrainstemChanged(t)
[api,session] = linked(t);
kept = session.general.brainstem.updated_at;
% Nothing changed in BrainSTEM: the pipeline's own write does not read as a change.
session.extracellular.nSamples = 610000;
[sent,report] = ce.brainstem.autoSync(session,'api',api,'verbose',false);
verifyEqual(t,report.status,'sent');
verifyNotEqual(t,sent.general.brainstem.updated_at,kept);
verifyEqual(t,ce.brainstem.remoteStatus(sent,'api',api,'verbose',false,'maxAge',0).state,'unchanged');
% BrainSTEM changed, then the pipeline sends: the change still waits for a review.
kept = sent.general.brainstem.updated_at;
record = touch(api,'session',sent.general.brainstem.session_id);
record.description = '<p>Edited in BrainSTEM</p>'; api.records(['session/',record.id]) = record;
sent.extracellular.nSamples = 620000;
[again,report] = ce.brainstem.autoSync(sent,'api',api,'verbose',false);
verifyEqual(t,report.status,'sent');
verifyEqual(t,again.general.brainstem.updated_at,kept);
status = ce.brainstem.remoteStatus(again,'api',api,'verbose',false,'maxAge',0);
verifyEqual(t,status.state,'changed'); verifyTrue(t,ismember('session',status.changed));
end

function testAFilledSessionDoesNotOverwriteBrainstemUnseen(t)
% The session was linked without a review. Its recording details differ from
% BrainSTEM's (here: template defaults), so the pipeline leaves them to a review;
% after that review it keeps them current.
api = linked(t);
filled = ce.brainstem.fillNewSession(templateSession(t),'api',api,'defaults',{'animal.name','epochs'},'verbose',false);
before = size(writes(api),1);
[same,report] = ce.brainstem.autoSync(filled,'api',api,'nUnits',12,'verbose',false);
sent = writes(api);
verifyEqual(t,report.status,'sent');                          % the unit count: BrainSTEM had none
verifyEqual(t,size(sent,1),before+1); verifySubstring(t,sent{end,2},'"extra_fields":{"nUnits":12}');
verifySubstring(t,report.message,'Not sent, because they need a review');
verifySubstring(t,report.message,'Sampling rate (Hz)');
record = api.records(['dataacquisition/',filled.general.brainstem.data_acquisition_id]);
verifyEqual(t,record.details.sr.value,30000);                  % BrainSTEM's value stands
[~,report] = ce.brainstem.autoSync(same,'api',api,'nUnits',12,'verbose',false);
verifyEqual(t,report.status,'needsReview'); verifyEqual(t,size(writes(api),1),size(sent,1));
% Reviewed once (sent as proposed), a later change goes by itself.
plan = ce.brainstem.planSync(same,'api',api,'timeZone','UTC');
verifyEqual(t,plan.items(strcmp({plan.items.key},'ephys.sr')).action,'push');
result = ce.brainstem.applyPlan(same,plan,'api',api);
reviewed = result.session; reviewed.extracellular.sr = 25000;
[~,report] = ce.brainstem.autoSync(reviewed,'api',api,'verbose',false);
verifyEqual(t,report.status,'sent');
record = api.records(['dataacquisition/',filled.general.brainstem.data_acquisition_id]);
verifyEqual(t,record.details.sr.value,25000);
end

function testTimeStampsAreComparedAsInstants(t)
% With and without a fraction, in any offset; text order would get these wrong.
[api,session] = linked(t);
id = session.general.brainstem.session_id;
session.general.brainstem.updated_at = '2031-05-01T10:00:00.500000Z';
cases = {'2031-05-01T10:00:00Z','unchanged'; '2031-05-01T10:00:01Z','changed'; ...
    '2031-05-01T12:00:00.400000+02:00','unchanged'; '2031-05-01T12:00:00.600000+02:00','changed'};
for row = 1:size(cases,1)
    record = api.records(['session/',id]); record.updated_at = cases{row,1}; api.records(['session/',id]) = record;
    status = ce.brainstem.remoteStatus(session,'api',api,'verbose',false,'maxAge',0);
    verifyEqual(t,status.state,cases{row,2},cases{row,1});
end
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

function session = templateSession(t)
% What sessionTemplate builds for a folder with an xml file and nothing else: the
% channel layout, defaults, a guessed animal name and one placeholder epoch.
session.general = struct('version',5,'name','rat01_day1','basePath',t.TestData.folder,'sessionType','Unknown');
session.animal = struct('name','data','sex','Unknown','species','Unknown','strain','Unknown','geneticLine','');
session.extracellular = struct('sr',20000,'srLfp',1250,'nChannels',4,'fileName','','leastSignificantBit',0.195, ...
    'probeDepths',0,'precision','int16','nElectrodeGroups',2,'nSpikeGroups',2);
session.extracellular.electrodeGroups = struct('channels',{{[1 2 3],4}});
session.extracellular.spikeGroups = struct('channels',{{[1 2 3],4}});
session.epochs = {struct('name','rat01_day1','startTime',0)};
session.custom = struct('keep',42);
end

function record = touch(api,model,id)
% The record saved again in BrainSTEM, as an edit there does: a later updated_at.
record = api.records([model,'/',id]);
clock = api.settings('clock') + 1; api.settings('clock') = clock;
record.updated_at = [char(datetime(2026,1,1,0,0,clock,'Format','yyyy-MM-dd''T''HH:mm:ss')),'.250000Z'];
api.records([model,'/',id]) = record;
end

function output = unreachable(varargin) %#ok<STOUT>
error('test:Read','BrainSTEM was read.');
end

function list = writes(api), list = api.settings('writes'); end
