function tests = testBrainstemProcessing
%TESTBRAINSTEMPROCESSING The two calls around a processing run: ce.brainstem.loadSession and ce.brainstem.update.
% Against brainstemTestServer: no network. The computer's own setting for automatic
% synchronization, the path and the current folder are put back after every test.
tests = functiontests(localfunctions);
end

function setup(t)
t.TestData.folder = tempname; mkdir(t.TestData.folder);
t.TestData.setting = ce.brainstem.autoSyncSetting;
t.TestData.path = path; t.TestData.here = pwd;
ce.brainstem.autoSyncSetting(true);
end

function teardown(t)
cd(t.TestData.here); path(t.TestData.path);
ce.brainstem.autoSyncSetting(t.TestData.setting);
if isfolder(t.TestData.folder), rmdir(t.TestData.folder,'s'); end
end

% --- before processing -------------------------------------------------------

function testLoadSessionBuildsAndFillsAFolderWithoutASessionFile(t)
api = linkedFolder(t,'elsewhere');                              % BrainSTEM has rat01_day1
folder = fullfile(t.TestData.folder,'data','rat01_day1'); mkdir(folder);
before = size(writes(api),1);
[session,report] = ce.brainstem.loadSession(folder,'api',api,'verbose',false);
verifyEqual(t,report.status,'filled');
verifyEqual(t,size(writes(api),1),before);                      % nothing was sent
% Built by sessionTemplate, as loadSession does
verifyEqual(t,session.general.name,'rat01_day1'); verifyEqual(t,session.general.basePath,folder);
verifyEqual(t,session.extracellular.nChannels,64);              % the template's, not BrainSTEM's
% Filled from BrainSTEM: the guessed animal name and the placeholder epoch are replaced
verifyEqual(t,session.animal.name,'rat01'); verifyEqual(t,session.animal.sex,'Male');
verifyEqual(t,session.general.projects,'Place cells');
verifyEqual(t,cellfun(@(epoch) epoch.name,session.epochs,'UniformOutput',false),{'sleep','maze'});
verifyNotEmpty(t,session.general.brainstem.session_id);
% BrainSTEM's channel tags name a group this recording layout does not have
verifyFalse(t,isfield(session,'channelTags'));
verifyTrue(t,any(strncmp(report.differs,'channel tags (does not fit this session',39)));
% What was not taken is kept in the link, where the windows show it
status = ce.brainstem.linkStatus(session);
verifyTrue(t,ismember('Channel tags',status.review)); verifySubstring(t,status.text,'to review');
% A session without a file is returned, not saved
verifyFalse(t,isfile(fullfile(folder,'rat01_day1.session.mat'))); verifyEmpty(t,report.saved);

% A folder BrainSTEM does not know: the session as sessionTemplate built it.
other = fullfile(t.TestData.folder,'data','rat01_day9'); mkdir(other);
[session,report] = ce.brainstem.loadSession(other,'api',api,'verbose',false);
verifyEqual(t,report.status,'notFound'); verifyEmpty(t,report.message);
verifyEqual(t,session.animal.name,'data'); verifyFalse(t,isfield(session.general,'brainstem'));
end

function testLoadSessionTakesWhatOnlyBrainstemChanged(t)
[api,folder,session] = linkedFolder(t,'rat01_day1');
file = fullfile(folder,'rat01_day1.session.mat');
block = session.general.brainstem;
before = size(writes(api),1);

% Nothing changed in BrainSTEM: the session as loaded, and the file left alone.
[same,report] = ce.brainstem.loadSession(folder,'api',api,'verbose',false);
verifyEqual(t,report.status,'unchanged'); verifyEqual(t,same,session); verifyEmpty(t,report.saved);

% Edits in BrainSTEM: the notes, the animal's sex, an epoch's name, the sampling rate.
record = touch(api,'session',block.session_id);
record.description = '<p>Edited in BrainSTEM</p>'; record.date_time = '2026-04-04T08:00:00Z';
api.records(['session/',record.id]) = record;
record = touch(api,'subject',block.subject_id); record.sex = 'F'; api.records(['subject/',record.id]) = record;
record = touch(api,'epoch',session.epochs{1}.brainstemID); record.name = 'nap'; api.records(['epoch/',record.id]) = record;
record = touch(api,'dataacquisition',block.data_acquisition_id); record.details.sr.value = 1000;
api.records(['dataacquisition/',record.id]) = record;
% Edits in the session file: the date (also changed in BrainSTEM) and a channel tag.
session.general.date = '2026-05-05'; session.channelTags.Theta.channels = 2;
save(file,'session');

[updated,report] = ce.brainstem.loadSession(folder,'api',api,'verbose',false);
verifyEqual(t,report.status,'updated');
verifyEqual(t,size(writes(api),1),before);                      % nothing was sent
verifyEqual(t,updated.general.notes,'Edited in BrainSTEM');
verifyEqual(t,updated.animal.sex,'Female');
verifyEqual(t,updated.epochs{1}.name,'nap'); verifyEqual(t,updated.epochs{1}.notes,'keep');
verifyTrue(t,all(ismember({'session notes','animal sex'},report.taken)));
% Changed on both sides: left, and named for a review
verifyEqual(t,updated.general.date,'2026-05-05');
verifyEqual(t,report.differs,{'session date and time'});
verifySubstring(t,report.message,'Taken from BrainSTEM, where only BrainSTEM had changed: ');
verifySubstring(t,report.message,'Different in BrainSTEM and left as it is: session date and time. Review with');
% The session's own edit stays, and what the data files say is never taken
verifyEqual(t,updated.channelTags.Theta.channels,2); verifyEqual(t,updated.extracellular.sr,30000);
% Saved over the file, with a copy of the previous one
verifyTrue(t,isfile(report.saved));
end

function testLoadSessionSavesWhatItTookAndAsksAgainWhileSomethingWaits(t)
[api,folder,session] = linkedFolder(t,'rat01_day1');
file = fullfile(folder,'rat01_day1.session.mat');
block = session.general.brainstem;
record = touch(api,'session',block.session_id);
record.description = '<p>Edited in BrainSTEM</p>'; record.date_time = '2026-04-04T08:00:00Z';
api.records(['session/',record.id]) = record;
session.general.date = '2026-05-05'; save(file,'session');

[updated,report] = ce.brainstem.loadSession(folder,'api',api,'verbose',false);
verifyEqual(t,report.status,'updated');
verifyTrue(t,isfile(report.saved)); verifySubstring(t,report.message,'The session file was saved.');
verifyEqual(t,numel(dir(fullfile(folder,'revisions_session','*.mat'))),1);
stored = ce.brainstem.readSessionFile(file);
verifyEqual(t,stored,updated); verifyEqual(t,stored.general.notes,'Edited in BrainSTEM');
% What still waits is in the saved link, for the windows to show.
verifyEqual(t,ce.brainstem.linkStatus(stored).review,{'Session date and time'});
verifyEqual(t,ce.brainstem.linkStatus(stored).text,'Linked, 1 to review');
% The date still waits for a review: it is named at every load, and nothing is saved.
[again,report] = ce.brainstem.loadSession(folder,'api',api,'verbose',false);
verifyEqual(t,report.status,'differs'); verifyEqual(t,report.differs,{'session date and time'});
verifyEqual(t,again,updated); verifyEmpty(t,report.saved);
% 'save',false and a session struct: returned, never written.
record = touch(api,'session',block.session_id); record.description = '<p>Edited twice</p>';
api.records(['session/',record.id]) = record;
[held,report] = ce.brainstem.loadSession(folder,'api',api,'verbose',false,'save',false);
verifyEqual(t,held.general.notes,'Edited twice'); verifyEmpty(t,report.saved);
[held,report] = ce.brainstem.loadSession(again,'api',api,'verbose',false);
verifyEqual(t,held.general.notes,'Edited twice'); verifyEmpty(t,report.saved);
verifyEqual(t,ce.brainstem.readSessionFile(file).general.notes,'Edited in BrainSTEM');
% Once reviewed (BrainSTEM's date taken), nothing waits and the load is quiet again.
plan = ce.brainstem.planSync(held,'api',api,'timeZone','UTC','resolve','remote');
result = ce.brainstem.applyPlan(held,plan,'api',api);
verifyEmpty(t,ce.brainstem.linkStatus(result.session).review);
[~,report] = ce.brainstem.loadSession(result.session,'api',api,'verbose',false);
verifyEqual(t,report.status,'unchanged'); verifyEmpty(t,report.message);
end

% --- after processing --------------------------------------------------------

function testUpdateSendsWhatWasMeasuredAndWhatChangedOnlyInTheSession(t)
[api,folder,session] = linkedFolder(t,'rat01_day1');
file = fullfile(folder,'rat01_day1.session.mat');
session.general.notes = 'Edited in MATLAB'; session.extracellular.nSamples = 610000;
session.epochs{3} = struct('name','sleep2','startTime',1800.5,'stopTime',2400);   % would create a record
save(file,'session');
cell_metrics.general.cellCount = 7; %#ok<STRNU>
save(fullfile(folder,'rat01_day1.cell_metrics.cellinfo.mat'),'cell_metrics');
before = size(writes(api),1);

[updated,report] = ce.brainstem.update(folder,'api',api,'verbose',false);
sent = writes(api); sent = sent(before+1:end,:);
verifyEqual(t,report.status,'sent');
verifyEqual(t,sent(:,1)',{'session','dataacquisition','dataacquisition'});
verifySubstring(t,sent{1,2},'Edited in MATLAB'); verifySubstring(t,sent{2,2},'"nSamples":610000');
verifySubstring(t,sent{3,2},'"extra_fields":{"nUnits":7}');   % read from the cell metrics file
verifySubstring(t,report.message,'Not sent, because they need a review'); verifySubstring(t,report.message,'Epoch "sleep2"');
verifyTrue(t,isfile(report.saved));
verifyEqual(t,ce.brainstem.readSessionFile(file),updated);
% Again: nothing to send, nothing saved.
[~,report] = ce.brainstem.update(folder,'api',api,'verbose',false);
verifyEqual(t,report.status,'needsReview'); verifyEmpty(t,report.written); verifyEmpty(t,report.saved);
verifyEqual(t,size(writes(api),1),before+3);

% Without a cell metrics file the spikes file says the count, when it holds the
% good units of the whole recording.
delete(fullfile(folder,'rat01_day1.cell_metrics.cellinfo.mat'));
spikes.numcells = 11; spikes.processinginfo.params = struct('raw_clusters',false,'electrodeGroups',NaN,'labelsToRead',{{'good','mua'}});
save(fullfile(folder,'rat01_day1.spikes.cellinfo.mat'),'spikes');
[~,report] = ce.brainstem.update(folder,'api',api,'verbose',false);
verifyEmpty(t,report.written);                                 % other labels: no count
spikes.numcells = 9; spikes.processinginfo.params.labelsToRead = {'good'};
save(fullfile(folder,'rat01_day1.spikes.cellinfo.mat'),'spikes');
[~,report] = ce.brainstem.update(folder,'api',api,'verbose',false);
verifyEqual(t,report.written,{'Set the number of units of the recording (9)'});
% A count given by the caller is used as it is; [] sends none.
[held,report] = ce.brainstem.update(updated,'api',api,'verbose',false,'nUnits',12);
verifyEqual(t,report.written,{'Set the number of units of the recording (12)'}); verifyEmpty(t,report.saved);
[~,report] = ce.brainstem.update(held,'api',api,'verbose',false,'nUnits',[]);
verifyEmpty(t,report.written);
end

% --- independence from BrainSTEM ---------------------------------------------

function testWithoutBrainstemBothCallsOnlyLoadTheSession(t)
% CellExplorer has to work the same for someone without a BrainSTEM account: no
% client on the path, no login, no link.
[api,folder,session] = linkedFolder(t,'rat01_day1');
file = fullfile(folder,'rat01_day1.session.mat');
down = api; down.load = @unreachable; down.save = @unreachable;

% A session that is not linked is never touched, and BrainSTEM is not asked.
plain = rmfield(session,'general'); plain.general = rmfield(session.general,'brainstem');
session = plain; save(file,'session');
[loaded,report] = ce.brainstem.loadSession(folder,'api',down,'verbose',false);
verifyEqual(t,report.status,'notLinked'); verifyEqual(t,loaded,loadSession(folder)); verifyEmpty(t,report.message);
[~,report] = ce.brainstem.update(folder,'api',down,'verbose',false);
verifyEqual(t,report.status,'notLinked'); verifyEmpty(t,report.saved);

% Switched off: nothing but the load.
ce.brainstem.autoSyncSetting(false);
[loaded,report] = ce.brainstem.loadSession(folder,'api',down,'verbose',false);
verifyEqual(t,report.status,'off'); verifyEqual(t,loaded,loadSession(folder));
[~,report] = ce.brainstem.update(folder,'api',down,'verbose',false);
verifyEqual(t,report.status,'off');
ce.brainstem.autoSyncSetting(true);

% No session file: the update says so and does not raise an error.
[none,report] = ce.brainstem.update(fullfile(t.TestData.folder,'nothing here'),'api',down,'verbose',false);
verifyEmpty(t,none); verifyEqual(t,report.status,'failed'); verifySubstring(t,report.message,'No session file');

% No BrainSTEM client on the path, and no handle given: nothing is said, nothing
% fails, and the session is the one loadSession gives. Without the client there is
% no way to reach BrainSTEM, so these calls use the default connection.
client = which('brainstem.load');
if ~isempty(client), rmpath(fileparts(fileparts(client))); end
assumeEmpty(t,which('brainstem.load'),'The BrainSTEM client could not be taken off the path.');
lastwarn('');
[loaded,report] = ce.brainstem.loadSession(folder);
verifyEqual(t,report.status,'notLinked'); verifyEqual(t,loaded,loadSession(folder));
session = ce.brainstem.readSessionFile(file); session.general.brainstem = struct('server','https://brainstem.test/', ...
    'session_id','00000000-0000-4000-8000-000000000099','updated_at','2026-01-01T00:00:00Z');
save(file,'session');
[loaded,report] = ce.brainstem.loadSession(folder);             % linked, and no client
verifyEqual(t,report.status,'noClient'); verifyEqual(t,loaded,loadSession(folder)); verifyEmpty(t,report.message);
[~,report] = ce.brainstem.update(folder);
verifyEqual(t,report.status,'noClient'); verifyEmpty(t,report.message);
fresh = fullfile(t.TestData.folder,'data','rat01_day5'); mkdir(fresh);
[built,report] = ce.brainstem.loadSession(fresh);               % a new folder, and no client
verifyEqual(t,report.status,'noClient'); verifyEqual(t,built.general.name,'rat01_day5');
verifyEmpty(t,lastwarn);
end

function testAServerThatCannotBeReachedIsLeftAloneForAWhile(t)
% Its own server address, so that no other test meets the pause.
[api,ids] = brainstemTestServer('animal'); %#ok<ASGLU>
api.url = sprintf('https://down-%s.test/',strrep(char(java.util.UUID.randomUUID),'-',''));
session = brainstemTestSession(t.TestData.folder);
result = ce.brainstem.applyPlan(session,ce.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC'),'api',api);
session = result.session; session.extracellular.nSamples = 610000;
down = api; down.load = @refused;
verifyWarning(t,@() ce.brainstem.update(session,'api',down,'verbose',false),'ce:brainstem:AutoSync');
% The next calls do not try: no request, no warning, and they say why.
quiet = api; quiet.load = @unreachable;
lastwarn('');
[~,report] = ce.brainstem.update(session,'api',quiet,'verbose',false);
verifyEqual(t,report.status,'paused'); verifySubstring(t,report.message,'could not be reached a moment ago');
[loaded,report] = ce.brainstem.loadSession(session,'api',quiet,'verbose',false);
verifyEqual(t,report.status,'paused'); verifyEqual(t,loaded,session);
verifyEmpty(t,lastwarn);
% A server that answers with an error is not paused: the next call asks again.
[other,ids] = brainstemTestServer('animal'); %#ok<ASGLU>
other.url = sprintf('https://answers-%s.test/',strrep(char(java.util.UUID.randomUUID),'-',''));
session = brainstemTestSession(t.TestData.folder);
result = ce.brainstem.applyPlan(session,ce.brainstem.planSync(session,'api',other,'direction','push','timeZone','UTC'),'api',other);
session = result.session; session.extracellular.nSamples = 610000;
failing = other; failing.load = @serverError;
verifyWarning(t,@() ce.brainstem.update(session,'api',failing,'verbose',false),'ce:brainstem:AutoSync');
[~,report] = ce.brainstem.update(session,'api',other,'verbose',false);
verifyEqual(t,report.status,'sent');
end

% ---------------------------------------------------------------------------

function [api,folder,session] = linkedFolder(t,name)
% A recording folder whose session was pushed once and saved: linked, with a
% recording and two epochs in BrainSTEM. The session is always rat01_day1.
[api,ids] = brainstemTestServer('animal'); %#ok<ASGLU>
folder = fullfile(t.TestData.folder,name); mkdir(folder);
session = brainstemTestSession(folder);
plan = ce.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
result = ce.brainstem.applyPlan(session,plan,'api',api);
session = result.session;
save(fullfile(folder,'rat01_day1.session.mat'),'session');
end

function record = touch(api,model,id)
% The record saved again in BrainSTEM, as an edit there does: a later updated_at.
record = api.records([model,'/',id]);
clock = api.settings('clock') + 1; api.settings('clock') = clock;
record.updated_at = [char(datetime(2026,1,1,0,0,clock,'Format','yyyy-MM-dd''T''HH:mm:ss')),'.250000Z'];
api.records([model,'/',id]) = record;
end

function output = unreachable(varargin) %#ok<STOUT>
error('test:Read','BrainSTEM was asked.');
end

function output = refused(varargin) %#ok<STOUT>
error('BrainSTEM:load','API error fetching https://x/: Error connecting to https://x/: Could not connect to server');
end

function output = serverError(varargin) %#ok<STOUT>
error('BrainSTEM:load','API error fetching https://x/: 500 Internal Server Error');
end

function list = writes(api), list = api.settings('writes'); end
