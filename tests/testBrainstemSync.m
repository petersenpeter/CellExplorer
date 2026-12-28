function tests = testBrainstemSync
%TESTBRAINSTEMSYNC BrainSTEM synchronization against an in-memory server.
% No network: every test supplies the api struct of brainstemTestServer, which
% encodes and decodes JSON on every call, so record shapes match what the MATLAB
% client returns (collapsed one-element lists, uniform object lists as struct arrays).
tests = functiontests(localfunctions);
end

function setup(t)
t.TestData.folder = tempname; mkdir(t.TestData.folder);
t.TestData.path = path;
end

function teardown(t)
path(t.TestData.path);
if isappdata(0,'ceBrainstemStubCalls'), rmappdata(0,'ceBrainstemStubCalls'); end
if isfolder(t.TestData.folder), rmdir(t.TestData.folder,'s'); end
end

function testFirstPushCreatesRecordsWithWireConventions(t)
[api,ids] = seededServer(true);
session = syntheticSession(t.TestData.folder);
plan = ce.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
verifyEmpty(t,plan.missing);
verifyEqual(t,plan.creates,{'Session "rat01_day1"','Extracellular electrophysiology recording','2 epoch(s)'});
verifyEmpty(t,writes(api));

result = ce.brainstem.applyPlan(session,plan,'api',api);
sent = writes(api);
verifyEqual(t,sent(:,1)',{'session','dataacquisition','epoch','epoch'});

created = jsondecode(sent{1,2});
verifyEqual(t,created.name,'rat01_day1'); verifyEqual(t,created.status,'performed');
verifyEqual(t,created.session_type,'subject'); verifyEqual(t,created.name_used_in_storage,'rat01_day1');
verifyEqual(t,created.description,'<p>First line<br>a &lt; b</p>');
verifyEqual(t,created.date_time,'2026-03-02T10:15:00Z');
verifyNotEmpty(t,strfind(sent{1,2},['"projects":["',ids.project,'"]']));
verifyNotEmpty(t,strfind(sent{1,2},['"subjects":["',ids.subject,'"]']));

% Zero-based channels, one-based groups, quantities with units, lists stay lists.
recording = sent{2,2};
verifyNotEmpty(t,strfind(recording,['"interfaces":["',ids.interface,'"]']));
verifyNotEmpty(t,strfind(recording,'"sr":{"value":30000,"unit":"Hz"}'));
verifyNotEmpty(t,strfind(recording,['"lsb":{"value":0.195,"unit":"',char(181),'V"}']));
verifyNotEmpty(t,strfind(recording,'"electrodeGroups":[{"channels":[0,1,2],"label":"shank1"},{"channels":[3],"label":"shank2"}]'));
verifyNotEmpty(t,strfind(recording,'"channelTags":[{"tag":"Bad","channels":[3],"groups":[2]}]'));
verifyNotEmpty(t,strfind(recording,'"nChannels":4')); verifyNotEmpty(t,strfind(recording,'"type":"int16"'));

verifyNotEmpty(t,strfind(sent{3,2},'"start":"00:00:00","end":"00:10:00"'));
verifyNotEmpty(t,strfind(sent{4,2},'"start":"00:10:00","end":"00:30:00.500000"'));
% The place of an epoch in its session is counted from 0 in BrainSTEM, from 1 in the session struct.
verifyEqual(t,getfield(jsondecode(sent{3,2}),'order'),0); verifyEqual(t,getfield(jsondecode(sent{4,2}),'order'),1);
verifyFalse(t,any(cellfun(@(text) ~isempty(strfind(text,'schema_version')),sent(:,2)))); %#ok<STREMP>

linked = result.session;
verifyTrue(t,result.changed);
% The link is the block the lab tools write, plus the server and the recording.
block = linked.general.brainstem;
verifyEqual(t,block.server,api.url); verifyEqual(t,block.subject_id,ids.subject);
verifyEqual(t,block.project_ids,{ids.project});
verifyNotEmpty(t,block.session_id); verifyNotEmpty(t,block.data_acquisition_id);
verifyEqual(t,block.url,[api.url,'private/stem/session/',block.session_id,'/']);
verifyNotEmpty(t,regexp(block.fetched,'^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d$','once'));
verifyEqual(t,result.url,block.url);
verifyFalse(t,isfield(linked,'brainstem'));
verifyNotEmpty(t,linked.epochs{1}.brainstemID); verifyNotEqual(t,linked.epochs{1}.brainstemID,linked.epochs{2}.brainstemID);
verifyEqual(t,rmfield(linked.epochs{2},'brainstemID'),session.epochs{2});
verifyEqual(t,linked.custom,session.custom);
verifyTrue(t,ce.brainstem.validateSession(linked).valid);
end

function testRepeatedSynchronizationIsIdempotent(t)
[api,~] = seededServer(true);
session = pushed(t,api);
before = size(writes(api),1);
plan = ce.brainstem.planSync(session,'api',api,'timeZone','UTC');
verifyTrue(t,all(strcmp({plan.items.state},'same')));
verifyEmpty(t,ce.brainstem.summarize(plan));
result = ce.brainstem.applyPlan(session,plan,'api',api);
verifyEqual(t,size(writes(api),1),before);
verifyFalse(t,result.changed); verifyEqual(t,result.session,session);
end

function testPullFillsDraftInSessionConventions(t)
[api,~] = seededServer(true);
pushed(t,api);
draft = syntheticSession(t.TestData.folder);
draft.general = rmfield(draft.general,{'date','time','notes'});
draft.animal = struct('name','rat01','sex','Unknown','species','Unknown','strain','Unknown');
draft.extracellular.sr = 20000; draft.channelTags = struct; draft.epochs = {};
plan = ce.brainstem.planSync(draft,'api',api,'direction','pull','timeZone','UTC');
state = containers.Map({plan.items.key},{plan.items.state});
verifyEqual(t,state('session.date_time'),'remoteOnly'); verifyEqual(t,state('ephys.sr'),'conflict');
% The sampling rate is what the data files say: it is reported, never copied.
verifyEqual(t,actions(plan,{'ephys.sr'}),{'skip'});
before = size(writes(api),1);
result = ce.brainstem.applyPlan(draft,plan,'api',api);
verifyEqual(t,size(writes(api),1),before);
pulled = result.session;
verifyEqual(t,pulled.general.date,'2026-03-02'); verifyEqual(t,pulled.general.time,'10:15:00');
verifyEqual(t,pulled.general.notes,['First line',newline,'a < b']);
verifyEqual(t,pulled.animal.sex,'Male'); verifyEqual(t,pulled.animal.species,'Rat');   % the popular name, as in the catalog
verifyEqual(t,pulled.animal.strain,'Long Evans'); verifyEqual(t,pulled.animal.geneticLine,'Wild type');
verifyEqual(t,pulled.extracellular.sr,20000);
verifyEqual(t,pulled.channelTags.Bad.channels,4); verifyEqual(t,pulled.channelTags.Bad.electrodeGroups,2);
verifyEqual(t,numel(pulled.epochs),2);
verifyEqual(t,pulled.epochs{2}.name,'maze'); verifyEqual(t,pulled.epochs{2}.stopTime,1800.5);
verifyNotEmpty(t,pulled.epochs{2}.brainstemID);
verifyTrue(t,ce.brainstem.validateSession(pulled).valid);
end

function testThreeWayDecisionsUseTheLastSynchronizedValues(t)
[api,~] = seededServer(true);
session = pushed(t,api);
link = session.general.brainstem;
session.general.notes = 'Edited in MATLAB';                       % session only
record = stored(api,'session',link.session_id); record.date_time = '2026-03-02T11:00:00Z';
put(api,'session',record);                                        % BrainSTEM only
acquisition = stored(api,'dataacquisition',link.data_acquisition_id);
acquisition.details.nSamples = 700000;                            % BrainSTEM only, owned by the session file
session.channelTags.Bad.channels = [1 4];                         % both sides
acquisition.details.channelTags = {struct('tag','Bad','channels',{{2,3}},'groups',{{2}})};
put(api,'dataacquisition',acquisition);
session.epochs{1}.stopTime = 650;                                 % both sides, times owned by the session file
epoch = stored(api,'epoch',session.epochs{1}.brainstemID); epoch.end = '00:11:00';
put(api,'epoch',epoch);

plan = ce.brainstem.planSync(session,'api',api,'timeZone','UTC');
changed = plan.items(~strcmp({plan.items.state},'same'));
verifyEqual(t,{changed.key},{'session.description','session.date_time','ephys.nSamples','ephys.channelTags', ...
    ['epoch:',session.epochs{1}.brainstemID]});
verifyEqual(t,{changed.state},{'localChanged','remoteChanged','remoteChanged','conflict','conflict'});
verifyEqual(t,{changed.owner},{'both','both','local','both','local'});
verifyEqual(t,{changed.action},{'push','pull','skip','skip','skip'});

one = @(direction) actions(ce.brainstem.planSync(session,'api',api,'timeZone','UTC','direction',direction),{changed.key});
verifyEqual(t,one('pull'),{'skip','pull','skip','pull','skip'});
verifyEqual(t,one('push'),{'push','skip','skip','push','push'});
resolved = ce.brainstem.planSync(session,'api',api,'timeZone','UTC','resolve','remote');
verifyEqual(t,actions(resolved,{changed.key}),{'push','pull','skip','pull','skip'});

before = size(writes(api),1);
result = ce.brainstem.applyPlan(session,plan,'api',api);
sent = writes(api);
verifyEqual(t,sent(before+1:end,1)',{'session'});
verifyEqual(t,result.session.general.time,'11:00:00');
verifyEqual(t,result.session.extracellular.nSamples,600000);
verifyEqual(t,result.session.epochs{1}.stopTime,650);
% The applied fields are settled; what was skipped is reported again.
again = ce.brainstem.planSync(result.session,'api',api,'timeZone','UTC');
open = again.items(~strcmp({again.items.state},'same'));
verifyEqual(t,{open.state},{'remoteChanged','conflict','conflict'});
end

function testARecordingCountedFromOneInBrainstemIsReadAsItIsAndCorrectedWhenSent(t)
[api,~] = seededServer(true);
session = pushed(t,api);
link = session.general.brainstem;
% A record counted from 0, as BrainSTEM defines it, has nothing to report
plan = ce.brainstem.planSync(session,'api',api,'timeZone','UTC');
verifyFalse(t,any(strcmp({plan.items.key},'ephys.channelNumbering')));
verifyEqual(t,plan.remoteDoc.ephys.channelNumbering,'Counted from 0');
% The lists typed into BrainSTEM as the session has them: counted from 1. The last
% channel is the number of channels, which no list counted from 0 can hold.
record = stored(api,'dataacquisition',link.data_acquisition_id);
record.details.electrodeGroups = {struct('channels',{{1,2,3}},'label','shank1'),struct('channels',{{4}},'label','shank2')};
record.details.channelTags = {struct('tag','Bad','channels',{{4}},'groups',{{2}})};
put(api,'dataacquisition',record);
plan = ce.brainstem.planSync(session,'api',api,'timeZone','UTC');
% They are read as they are: one finding, and no list that differs
verifyEqual(t,{plan.remoteDoc.ephys.electrodeGroups.channels},{[1 2 3],4}); verifyEqual(t,plan.remoteDoc.ephys.channelTags.channels,4);
changed = plan.items(~strcmp({plan.items.state},'same'));
verifyEqual(t,{changed.key},{'ephys.channelNumbering'});
verifyEqual(t,{changed.local,changed.remote,changed.action,changed.owner},{'Counted from 0','Counted from 1','push','local'});
verifySubstring(t,changed.note,'counted from 1'); verifyTrue(t,any(contains(plan.notes,'counted from 1')));
% Nothing is taken from such a record that the session does not hold already
taking = ce.brainstem.planSync(session,'api',api,'timeZone','UTC','direction','pull');
verifyEqual(t,actions(taking,{'ephys.channelNumbering','ephys.channelTags','ephys.electrodeGroups'}),{'skip','none','none'});
% Sent, every list of the record is counted from 0, and the session is as it was
before = size(writes(api),1);
result = ce.brainstem.applyPlan(session,plan,'api',api);
sent = writes(api);
verifyEqual(t,sent(before+1:end,1)',{'dataacquisition'});
verifyNotEmpty(t,strfind(sent{end,2},'"electrodeGroups":[{"channels":[0,1,2],"label":"shank1"},{"channels":[3],"label":"shank2"}]'));
verifyNotEmpty(t,strfind(sent{end,2},'"channelTags":[{"tag":"Bad","channels":[3],"groups":[2]}]'));
verifyTrue(t,any(contains(result.written,'counted from 0 now')));
verifyEqual(t,result.session.channelTags.Bad.channels,4); verifyEqual(t,result.session.extracellular.electrodeGroups.channels,{[1 2 3],4});
again = ce.brainstem.planSync(result.session,'api',api,'timeZone','UTC');
verifyTrue(t,all(strcmp({again.items.state},'same'))); verifyFalse(t,any(strcmp({again.items.key},'ephys.channelNumbering')));

% Without the last channel in any list there is no such proof. Then a record is
% taken as counted from 1 where every list is a list of the session, two at least.
[api,~] = seededServer(true);
session = syntheticSession(t.TestData.folder);
session.extracellular.nChannels = 5; %the fifth channel is in no group
plan = ce.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
session = getfield(ce.brainstem.applyPlan(session,plan,'api',api),'session'); %#ok<GFLD>
link = session.general.brainstem;
record = stored(api,'dataacquisition',link.data_acquisition_id);
verifyEqual(t,cell2mat(record.details.electrodeGroups{1}.channels),[0 1 2]);
record.details.electrodeGroups = {struct('channels',{{1,2,3}},'label','shank1'),struct('channels',{{4}},'label','shank2')};
record.details.channelTags = {struct('tag','Bad','channels',{{4}},'groups',{{2}})};
put(api,'dataacquisition',record);
plan = ce.brainstem.planSync(session,'api',api,'timeZone','UTC');
verifyEqual(t,plan.remoteDoc.ephys.channelNumbering,'Counted from 1');
verifyEqual(t,{plan.items(~strcmp({plan.items.state},'same')).key},{'ephys.channelNumbering'});
% One list that is as the session's is not enough: it is read as BrainSTEM defines it
record.details.electrodeGroups = {struct('channels',{{0,1,2}},'label','shank1'),struct('channels',{{3}},'label','shank2')};
record.details.channelTags = {struct('tag','Bad','channels',{{4}},'groups',{{2}})}; %channel 5 of the session
put(api,'dataacquisition',record);
plan = ce.brainstem.planSync(session,'api',api,'timeZone','UTC');
verifyEqual(t,plan.remoteDoc.ephys.channelNumbering,'Counted from 0');
verifyEqual(t,plan.remoteDoc.ephys.channelTags.channels,5);
verifyEqual(t,{plan.items(~strcmp({plan.items.state},'same')).key},{'ephys.channelTags'});
end

function testOwnershipLimitsWhatEachSideMayChange(t)
[api,ids] = seededServer(true);
animal = stored(api,'subject',ids.subject); animal.sex = 'F'; animal.genetic_line = '';
put(api,'subject',animal);
session = syntheticSession(t.TestData.folder);
% BrainSTEM owns the animal: its value is proposed, a session-only value is reported.
plan = ce.brainstem.planSync(session,'api',api,'timeZone','UTC');
keys = {plan.items.key};
sex = plan.items(strcmp(keys,'subject.sex')); line = plan.items(strcmp(keys,'subject.genetic_line'));
verifyEqual(t,{sex.owner,sex.state,sex.action},{'remote','conflict','pull'});
verifyEqual(t,{line.owner,line.state,line.action},{'remote','localOnly','skip'});
verifySubstring(t,line.note,'existing animal is not changed');
push = ce.brainstem.planSync(session,'api',api,'timeZone','UTC','direction','push');
verifyEqual(t,actions(push,{'subject.sex','subject.genetic_line'}),{'skip','skip'});
edited = push; edited.items(strcmp(keys,'subject.sex')).action = 'push';
verifyError(t,@() ce.brainstem.applyPlan(session,edited,'api',api),'ce:brainstem:InvalidPlan');
verifyEmpty(t,writes(api));

result = ce.brainstem.applyPlan(session,plan,'api',api);
sent = writes(api);
verifyFalse(t,any(strcmp(sent(:,1),'subject')));
verifyEqual(t,stored(api,'subject',ids.subject),animal);
verifyEqual(t,result.session.animal.sex,'Female'); verifyEqual(t,result.session.animal.geneticLine,'Wild type');

% The session file owns what the data files say: a BrainSTEM edit is reported, never copied.
linked = result.session;
acquisition = stored(api,'dataacquisition',linked.general.brainstem.data_acquisition_id);
acquisition.details.nChannels = 8; put(api,'dataacquisition',acquisition);
pull = ce.brainstem.planSync(linked,'api',api,'timeZone','UTC','direction','pull');
channels = pull.items(strcmp({pull.items.key},'ephys.nChannels'));
verifyEqual(t,{channels.owner,channels.state,channels.action},{'local','remoteChanged','skip'});
verifySubstring(t,channels.note,'never replaced');
edited = pull; edited.items(strcmp({pull.items.key},'ephys.nChannels')).action = 'pull';
verifyError(t,@() ce.brainstem.applyPlan(linked,edited,'api',api),'ce:brainstem:InvalidPlan');
result = ce.brainstem.applyPlan(linked,pull,'api',api);
verifyEqual(t,result.session.extracellular.nChannels,4);
end

function testAValueBrainstemOwnsIsProposedBackWhenTheSessionDiffers(t)
% An existing animal is not changed from here, so a session value that drifted
% away from it can only be settled by taking BrainSTEM's: that is proposed, not a
% row that can only be skipped.
[api,~] = seededServer(true);
session = pushed(t,api);
session.animal.strain = 'Brown Norway';                                  % changed in the session only
plan = ce.brainstem.planSync(session,'api',api,'timeZone','UTC');
strain = plan.items(strcmp({plan.items.key},'subject.strain'));
verifyEqual(t,{strain.state,strain.action,strain.forbidden},{'localChanged','pull','push'});
verifySubstring(t,strain.note,'BrainSTEM''s value is proposed');
result = ce.brainstem.applyPlan(session,plan,'api',api);
verifyEqual(t,result.session.animal.strain,'Long Evans');
verifyTrue(t,all(strcmp({getfield(ce.brainstem.planSync(result.session,'api',api,'timeZone','UTC'),'items').state},'same'))); %#ok<GFLD>
% A one-way send never takes a value, and asking for the session's side leaves the row for the user.
verifyEqual(t,actions(ce.brainstem.planSync(session,'api',api,'timeZone','UTC','direction','push'),{'subject.strain'}),{'skip'});
% Skipping remains a choice: the difference then stays listed.
skipped = plan; skipped.items(strcmp({plan.items.key},'subject.strain')).action = 'skip';
kept = ce.brainstem.applyPlan(session,skipped,'api',api);
verifyEqual(t,kept.session.animal.strain,'Brown Norway');
end

function testUnlinkedSessionIsFoundByStorageNameThenName(t)
[api,ids] = seededServer(true);
id = add(api,'session',struct('name','Day 1 on the track','name_used_in_storage','rat01_day1','status','performed', ...
    'session_type','subject','projects',{{ids.project}},'subjects',{{ids.subject}}));
session = syntheticSession(t.TestData.folder);
plan = ce.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
verifyEqual(t,plan.remote.session.id,id);
verifyFalse(t,any(contains(plan.creates,'Session')));
verifyTrue(t,any(contains(plan.notes,'named "Day 1 on the track" in BrainSTEM')));
result = ce.brainstem.applyPlan(session,plan,'api',api);
verifyEqual(t,nnz(strncmp(api.records.keys,'session/',8)),1);
verifyEqual(t,getfield(stored(api,'session',id),'name'),'Day 1 on the track'); %#ok<GFLD>
verifyEqual(t,result.session.general.brainstem.session_id,id);
% Another session carries the folder name as its own name: reported, not guessed.
add(api,'session',struct('name','rat01_day1','status','performed','session_type','subject', ...
    'projects',{{ids.project}},'subjects',{{ids.subject}}));
verifyError(t,@() ce.brainstem.planSync(session,'api',api,'timeZone','UTC'),'ce:brainstem:AmbiguousSession');
% The stored link still identifies the session.
plan = ce.brainstem.planSync(result.session,'api',api,'timeZone','UTC');
verifyEqual(t,plan.remote.session.id,id);
end

function testLinkWrittenByTheLabToolsIsUsedAndNeverCrossesServers(t)
[api,ids] = seededServer(true);
id = add(api,'session',struct('name','Another name entirely','status','performed','session_type','subject', ...
    'projects',{{ids.project}},'subjects',{{ids.subject}}));
session = syntheticSession(t.TestData.folder);
% As lab.brainstem_apply writes it: no 'server', the address of the session page instead.
session.general.brainstem = struct('session_id',id,'subject_id',ids.subject,'project_ids',{{ids.project}}, ...
    'url',['https://brainstem.test/private/stem/session/',id,'/'],'fetched','2026-10-25T13:00:00', ...
    'name_used_in_storage','rat01_day1');
verifyEqual(t,ce.brainstem.sessionUrl(session),session.general.brainstem.url);
plan = ce.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
verifyEqual(t,plan.remote.session.id,id);
verifyFalse(t,any(contains(plan.creates,'Session')));

% Connected to another server: refused before anything is read, in every direction.
staging = api; staging.url = 'https://staging.test/';
staging.load = @(varargin) error('test:NoRead','Nothing may be read from the other server.');
for direction = {'both','pull','push'}
    verifyError(t,@() ce.brainstem.planSync(session,'api',staging,'direction',direction{1}), ...
        'ce:brainstem:OtherServer');
end
verifyEmpty(t,writes(api));
% Linking to the connected server instead has to be asked for.
relinked = ce.brainstem.planSync(session,'api',setfield(api,'url','https://staging.test/'), ...
    'direction','push','timeZone','UTC','relink',true);
verifyEmpty(t,relinked.link.session);
verifyTrue(t,any(contains(relinked.notes,'another BrainSTEM server')));

result = ce.brainstem.applyPlan(session,plan,'api',api);
block = result.session.general.brainstem;
verifyEqual(t,block.server,api.url); verifyEqual(t,block.session_id,id);
verifyEqual(t,block.name_used_in_storage,'rat01_day1');
verifyNotEmpty(t,block.data_acquisition_id); verifyNotEqual(t,block.fetched,'2026-10-25T13:00:00');
verifyTrue(t,ce.brainstem.validateSession(result.session).valid);
end

function testProjectsAndStoragesAreSetOnCreateThenReadFromBrainstem(t)
[api,ids] = seededServer(true);
first = add(api,'datastorage',struct('name','NYUshare_Peter'));
add(api,'datastorage',struct('name','PeterSetup_DataDrive3'));
cooling = add(api,'project',struct('name','Cooling, focal'));
session = syntheticSession(t.TestData.folder);
session.general.repositories = {'NYUshare_Peter','Unknown drive'};

% A new session is linked to the data storages BrainSTEM has under those names.
plan = ce.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
storage = plan.items(strcmp({plan.items.key},'session.datastorage'));
verifyEqual(t,{storage.owner,storage.state,storage.action,storage.forbidden},{'both','localOnly','push',''});
verifyTrue(t,any(contains(plan.notes,'no data storage named "Unknown drive"')));
result = ce.brainstem.applyPlan(session,plan,'api',api);
sent = writes(api);
verifyEqual(t,sent(:,1)',{'session','dataacquisition','epoch','epoch'});
verifyNotEmpty(t,strfind(sent{1,2},['"datastorage":["',first,'"]']));
verifyNotEmpty(t,strfind(sent{1,2},['"projects":["',ids.project,'"]']));
verifyEqual(t,nnz(strncmp(api.records.keys,'datastorage/',12)),2);
linked = result.session; id = linked.general.brainstem.session_id;

% Projects of an existing session are read from BrainSTEM and never sent.
record = stored(api,'session',id); record.projects = {ids.project,cooling};
put(api,'session',record);
plan = ce.brainstem.planSync(linked,'api',api,'timeZone','UTC');
projects = plan.items(strcmp({plan.items.key},'session.projects'));
verifyEqual(t,{projects.state,projects.action,projects.forbidden},{'remoteChanged','pull','push'});
verifyEqual(t,projects.remote,{'Cooling, focal','Place cells'});
push = ce.brainstem.planSync(linked,'api',api,'timeZone','UTC','direction','push');
verifyEqual(t,actions(push,{'session.projects'}),{'skip'});
edited = push; edited.items(strcmp({push.items.key},'session.projects')).action = 'push';
verifyError(t,@() ce.brainstem.applyPlan(linked,edited,'api',api),'ce:brainstem:InvalidPlan');
result = ce.brainstem.applyPlan(linked,plan,'api',api);
verifyEqual(t,result.session.general.projects,'Cooling, focal, Place cells');   % text stays text
verifyEqual(t,size(writes(api),1),4);
% The same projects written another way are not a difference.
other = result.session; other.general.projects = {'Place cells','Cooling, focal'};
again = ce.brainstem.planSync(other,'api',api,'timeZone','UTC');
verifyEqual(t,again.items(strcmp({again.items.key},'session.projects')).state,'same');
end

function testPushAddsDataStorageLinksToAnExistingSessionAndNeverRemoves(t)
[api,~] = seededServer(true);
first = add(api,'datastorage',struct('name','NYUshare_Peter'));
second = add(api,'datastorage',struct('name','PeterSetup_DataDrive3'));
third = add(api,'datastorage',struct('name','Archive'));
session = syntheticSession(t.TestData.folder); session.general.repositories = {'NYUshare_Peter'};
plan = ce.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
linked = getfield(ce.brainstem.applyPlan(session,plan,'api',api),'session'); %#ok<GFLD>
id = linked.general.brainstem.session_id;
verifyEqual(t,getfield(stored(api,'session',id),'datastorage'),{first}); %#ok<GFLD>
base = size(writes(api),1);

% The session file names more than BrainSTEM links: the missing links are added,
% one link record each, and the session's own list is never sent.
linked.general.repositories = {'NYUshare_Peter','Unknown drive','PeterSetup_DataDrive3'};
plan = ce.brainstem.planSync(linked,'api',api,'timeZone','UTC');
storage = plan.items(strcmp({plan.items.key},'session.datastorage'));
verifyEqual(t,{storage.state,storage.action,storage.forbidden},{'localChanged','push',''});
% With nothing stored from an earlier synchronization, the fuller list is proposed.
fresh = linked; fresh.general.brainstem.base = fresh.general.brainstem.base([]);
storage = getfield(ce.brainstem.planSync(fresh,'api',api,'timeZone','UTC'),'items'); %#ok<GFLD>
storage = storage(strcmp({storage.key},'session.datastorage'));
verifyEqual(t,{storage.state,storage.action},{'conflict','push'});
verifyEqual(t,plan.creates,{'Link to data storage "PeterSetup_DataDrive3"'});
verifyTrue(t,any(contains(plan.notes,'no data storage named "Unknown drive"')));
result = ce.brainstem.applyPlan(linked,plan,'api',api);
sent = writes(api);
verifyEqual(t,sent(base+1:end,1)',{'sessiondatastorage'});
verifyEqual(t,jsondecode(sent{end,2}),struct('session',id,'datastorage',second,'order',1));
verifyEqual(t,result.written,{'Linked data storage "PeterSetup_DataDrive3"'});
verifyEqual(t,reshape(getfield(stored(api,'session',id),'datastorage'),1,[]),{first,second}); %#ok<GFLD>
verifyEqual(t,result.session.general.repositories,linked.general.repositories);

% Nothing is left to add: sending is ruled out, and the difference stays visible.
linked = result.session;
plan = ce.brainstem.planSync(linked,'api',api,'timeZone','UTC','direction','push');
storage = plan.items(strcmp({plan.items.key},'session.datastorage'));
verifyEqual(t,{storage.state,storage.action,storage.forbidden},{'conflict','skip','push'});
edited = plan; edited.items(strcmp({plan.items.key},'session.datastorage')).action = 'push';
verifyError(t,@() ce.brainstem.applyPlan(linked,edited,'api',api),'ce:brainstem:InvalidPlan');
linked.general.repositories = {'PeterSetup_DataDrive3','NYUshare_Peter'};   % same names, other order
plan = ce.brainstem.planSync(linked,'api',api,'timeZone','UTC');
verifyTrue(t,all(strcmp({plan.items.state},'same')));
linked = getfield(ce.brainstem.applyPlan(linked,plan,'api',api),'session'); %#ok<GFLD>

% A link added in BrainSTEM is copied to the session, in BrainSTEM's order.
record = stored(api,'session',id); record.datastorage = {third,first,second}; put(api,'session',record);
plan = ce.brainstem.planSync(linked,'api',api,'timeZone','UTC');
storage = plan.items(strcmp({plan.items.key},'session.datastorage'));
verifyEqual(t,{storage.state,storage.action},{'remoteChanged','pull'});
before = size(writes(api),1);
result = ce.brainstem.applyPlan(linked,plan,'api',api);
verifyEqual(t,result.session.general.repositories,{'Archive','NYUshare_Peter','PeterSetup_DataDrive3'});
verifyEqual(t,size(writes(api),1),before);

% A name removed from the session file removes nothing in BrainSTEM.
linked = result.session; linked.general.repositories = {'NYUshare_Peter','PeterSetup_DataDrive3'};
plan = ce.brainstem.planSync(linked,'api',api,'timeZone','UTC','direction','push');
storage = plan.items(strcmp({plan.items.key},'session.datastorage'));
verifyEqual(t,{storage.state,storage.action,storage.forbidden},{'localChanged','skip','push'});
ce.brainstem.applyPlan(linked,plan,'api',api);
verifyEqual(t,size(writes(api),1),before);
verifyEqual(t,reshape(getfield(stored(api,'session',id),'datastorage'),1,[]),{third,first,second}); %#ok<GFLD>
end

function testListsThatBothSidesHoldCanBeMergedWithoutLosingEntries(t)
[api,~] = seededServer(true);
peter = add(api,'datastorage',struct('name','NYUshare_Peter')); datasets = add(api,'datastorage',struct('name','NYUshare_Datasets'));
session = syntheticSession(t.TestData.folder);
session.channelTags = struct('Ripple',struct('channels',4),'Theta',struct('channels',1));
plan = ce.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
session = getfield(ce.brainstem.applyPlan(session,plan,'api',api),'session'); %#ok<GFLD>
link = session.general.brainstem;

% BrainSTEM gains a tag, other channels for Theta and a data storage; the session
% gains a tag, another channel for Theta and two data storage names.
record = stored(api,'dataacquisition',link.data_acquisition_id);
theta = cellfun(@(tag) strcmp(tag.tag,'Theta'),record.details.channelTags);
record.details.channelTags{theta}.channels = {0,2};
record.details.channelTags{end+1} = struct('tag','Cortical','channels',{{0,1}},'groups',{{}});
put(api,'dataacquisition',record);
remote = stored(api,'session',link.session_id); remote.datastorage = {datasets}; put(api,'session',remote);
remote.description = '<p>Edited in BrainSTEM</p>'; put(api,'session',remote);
session.channelTags.GammaPhaseCoupling = struct('channels',3);
session.channelTags.Theta.channels = [1 2];
session.general.repositories = {'NYUshare_Peter','PeterSetup_DataDrive3'};
session.general.notes = 'Edited in MATLAB';
keys = {'ephys.channelTags','session.datastorage','session.description'};

% Changed on both sides since the last synchronization: skipped unless merging is asked for.
verifyEqual(t,actions(ce.brainstem.planSync(session,'api',api,'timeZone','UTC'),keys),{'skip','skip','skip'});
verifyEqual(t,actions(ce.brainstem.planSync(session,'api',api,'timeZone','UTC','resolve','merge'),keys),{'merge','merge','merge'});
% One-way directions never merge.
verifyEqual(t,actions(ce.brainstem.planSync(session,'api',api,'timeZone','UTC','direction','push'),keys(1)),{'push'});

% At a first comparison nothing says which side is newer: merging is proposed for
% the lists, because it loses nothing. Notes can be merged too, on request only.
fresh = session; fresh.general.brainstem.base = fresh.general.brainstem.base([]);
plan = ce.brainstem.planSync(fresh,'api',api,'timeZone','UTC');
verifyEqual(t,actions(plan,keys),{'merge','merge','skip'});
tags = plan.items(strcmp({plan.items.key},'ephys.channelTags')); storage = plan.items(strcmp({plan.items.key},'session.datastorage'));
verifyEqual(t,{tags.merged.tag},{'Cortical','GammaPhaseCoupling','Ripple','Theta'});
verifyEqual(t,tags.merged(4).channels,[1 2 3]);
verifyEqual(t,storage.merged,{'NYUshare_Peter','PeterSetup_DataDrive3','NYUshare_Datasets'});
verifySubstring(t,tags.effects.push,'Removed from BrainSTEM: Cortical');
verifySubstring(t,tags.effects.merge,'Given the channels of both sides: Theta');
verifySubstring(t,storage.effects.pull,'Removed from the session file: NYUshare_Peter, PeterSetup_DataDrive3');
verifySubstring(t,storage.effects.merge,'Nothing is removed');
rows = ce.brainstem.summarize(plan);
verifyEqual(t,rows(strcmp(rows(:,1),'Channel tags'),4:5),{'Different values','Merge'});
verifyEqual(t,plan.items(strcmp({plan.items.key},'session.description')).merged,['Edited in MATLAB',newline,'Edited in BrainSTEM']);

% A single value cannot be merged.
edited = plan; edited.items(strcmp({plan.items.key},'session.date_time')).action = 'merge';
verifyError(t,@() ce.brainstem.applyPlan(fresh,edited,'api',api),'ce:brainstem:InvalidPlan');

before = size(writes(api),1);
result = ce.brainstem.applyPlan(fresh,plan,'api',api);
sent = writes(api);
verifyEqual(t,sent(before+1:end,1)',{'sessiondatastorage','dataacquisition'});
% BrainSTEM holds everything it can: every tag with the channels of both sides, and
% a link for the data storage it has under that name.
after = stored(api,'dataacquisition',link.data_acquisition_id);
verifyEqual(t,cellfun(@(tag) tag.tag,after.details.channelTags,'UniformOutput',false),{'Cortical','GammaPhaseCoupling','Ripple','Theta'});
verifyEqual(t,cell2mat(after.details.channelTags{4}.channels),[0 1 2]);
verifyEqual(t,reshape(getfield(stored(api,'session',link.session_id),'datastorage'),1,[]),{datasets,peter}); %#ok<GFLD>
verifyTrue(t,any(contains(result.notes,'no data storage named "PeterSetup_DataDrive3"')));
% So does the session, and nothing it had is gone.
verifyEqual(t,result.session.general.repositories,{'NYUshare_Peter','PeterSetup_DataDrive3','NYUshare_Datasets'});
verifyEqual(t,sort(fieldnames(result.session.channelTags))',{'Cortical','GammaPhaseCoupling','Ripple','Theta'});
verifyEqual(t,result.session.channelTags.Theta.channels,[1 2 3]);
verifyEqual(t,result.session.channelTags.Cortical.channels,[1 2]);
verifyEqual(t,result.session.general.notes,'Edited in MATLAB');
verifyEqual(t,result.items(strcmp({result.items.key},'ephys.channelTags')).outcome,'Merged: both sides hold everything');
verifyTrue(t,ce.brainstem.validateSession(result.session).valid);

% Settled: the lists are not proposed again; only the notes still wait for a choice.
plan = ce.brainstem.planSync(result.session,'api',api,'timeZone','UTC');
open = plan.items(~strcmp({plan.items.state},'same'));
verifyEqual(t,{open.key},{'session.description'});
end

function testLinkStatusDescribesTheStoredLinkWithoutARequest(t)
session = syntheticSession(t.TestData.folder);
status = ce.brainstem.linkStatus(session);
verifyFalse(t,status.linked); verifyEqual(t,status.text,'Not linked'); verifyEmpty(t,status.url);
[api,~] = seededServer(true);
linked = pushed(t,api);
status = ce.brainstem.linkStatus(linked);
verifyTrue(t,status.linked); verifyEqual(t,status.server,api.url);
verifyEqual(t,status.url,linked.general.brainstem.url);
verifyEqual(t,status.text,['Linked (',linked.general.brainstem.fetched(1:10),')']);
verifySubstring(t,status.detail,'Last synchronized');
% A link written without a time, and something that is not a session.
linked.general.brainstem.fetched = '';
verifyEqual(t,getfield(ce.brainstem.linkStatus(linked),'text'),'Linked'); %#ok<GFLD>
verifyFalse(t,getfield(ce.brainstem.linkStatus(struct),'linked')); %#ok<GFLD>
end

function testMissingRequirementsBlockEveryWrite(t)
api = fakeServer(false);
session = syntheticSession(t.TestData.folder);
plan = ce.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
verifyEqual(t,{plan.missing.code},{'subject','project','interface'});
verifyError(t,@() ce.brainstem.applyPlan(session,plan,'api',api),'ce:brainstem:PlanIncomplete');
verifyEmpty(t,writes(api));
% A pull with nothing to read is a note, not an error, and changes nothing.
pull = ce.brainstem.planSync(session,'api',api,'direction','pull','timeZone','UTC');
verifyTrue(t,any(contains(pull.notes,'no session with the name')));
result = ce.brainstem.applyPlan(session,pull,'api',api);
verifyFalse(t,result.changed); verifyEmpty(t,writes(api));
end

function testCreatesAnimalAndProbeOnlyWhenAllowed(t)
[api,ids] = seededServer(false);
session = syntheticSession(t.TestData.folder);
options = {'api',api,'direction','push','timeZone','UTC','createSubject',true};
plan = ce.brainstem.planSync(session,options{:});
verifyEqual(t,{plan.missing.code},{'interface'});
verifyEqual(t,plan.missing.choices{1},'SiliconProbe');
bad = ce.brainstem.planSync(session,options{:},'createInterface','OpticFiber');
verifyEqual(t,{bad.missing.code},{'interface'});
plan = ce.brainstem.planSync(session,options{:},'createInterface','SiliconProbe');
verifyEmpty(t,plan.missing);
ce.brainstem.applyPlan(session,plan,'api',api);
sent = writes(api);
verifyEqual(t,sent(:,1)',{'subject','session','experimentalinterface','dataacquisition','epoch','epoch'});
animal = jsondecode(sent{1,2});
verifyEqual(t,animal.species,ids.species); verifyEqual(t,animal.sex,'M'); verifyEqual(t,animal.status,'unknown');
verifyEqual(t,animal.strain,ids.strain); verifyNotEmpty(t,strfind(sent{1,2},['"projects":["',ids.project,'"]']));
probe = jsondecode(sent{3,2});
verifyEqual(t,probe.type,'SiliconProbe'); verifyEqual(t,probe.persistence,'chronic'); verifyEqual(t,probe.target_type,'subject');
% Unknown session type: persistence is asked for, not assumed.
session.general.sessionType = 'Unknown'; session.general.name = 'rat02_day1'; session.animal.name = 'rat02';
plan = ce.brainstem.planSync(session,options{:},'createInterface','SiliconProbe');
verifyEqual(t,{plan.missing.code},{'persistence'});
% A species BrainSTEM does not list is never created.
session.animal.species = 'Axolotl';
plan = ce.brainstem.planSync(session,options{:},'createInterface','SiliconProbe','interfacePersistence','session');
verifyEqual(t,{plan.missing.code},{'species'});
end

function testTheProbeOfANewRecordingIsTheOneTheSessionFileNames(t)
% A probe chosen from the BrainSTEM catalog in the session editor keeps the id of
% its design. That settles which probe a new recording used, without a question.
[api,ids] = seededServer(false);
design = add(api,'consumable',struct('name','Buzsaki64','type','SiliconProbeDesign'));
session = syntheticSession(t.TestData.folder);
session.animal.probeImplants = {struct('probe','Buzsaki64','nChannels',64,'nShanks',8,'layout','staggered', ...
    'brainstemDesignID',design,'brainRegion','CA1')};
options = {'api',api,'direction','push','timeZone','UTC','createSubject',true};

% The animal has no probe in BrainSTEM: one is created of that design.
plan = ce.brainstem.planSync(session,options{:});
verifyEmpty(t,plan.missing);
verifyTrue(t,any(strcmp(plan.creates,'SiliconProbe interface "rat01 Buzsaki64" (the probe design of the session file)')));
result = ce.brainstem.applyPlan(session,plan,'api',api);
sent = writes(api);
verifyEqual(t,sent(:,1)',{'subject','session','experimentalinterface','dataacquisition','epoch','epoch'});
probe = jsondecode(sent{3,2});
verifyEqual(t,{probe.name,probe.type,probe.persistence,probe.target_type},{'rat01 Buzsaki64','SiliconProbe','chronic','subject'});
verifyEqual(t,probe.details,struct('channelCount',64,'shankCount',8));
verifyEqual(t,probe.material_collection.items,struct('type','SiliconProbe','consumable',design));
verifyTrue(t,any(strcmp(result.written,'Created SiliconProbe interface "rat01 Buzsaki64"')));
% What the probe is made of is saved with it, and the recording uses the probe.
names = api.records.keys; materials = names(startsWith(names,'materialusage/'));
verifyEqual(t,numel(materials),1);
material = api.records(materials{1});
verifyEqual(t,material.consumable,design);
recording = stored(api,'dataacquisition',result.session.general.brainstem.data_acquisition_id);
verifyEqual(t,recording.interfaces,{material.experimental_interface});
% Two implants of one design are two probes, told apart by their names.
twice = session; twice.general.name = 'rat02_day1'; twice.animal.name = 'rat02';
twice.animal.probeImplants{2} = twice.animal.probeImplants{1};
plan = ce.brainstem.planSync(twice,options{:});
verifyEqual(t,nnz(contains(plan.creates,'SiliconProbe interface')),2);
verifyTrue(t,any(contains(plan.creates,'"rat02 Buzsaki64 (2)"')));
% The type named in a script still decides, and an implant without a BrainSTEM
% design (an older probe name) leaves the question as it was.
plan = ce.brainstem.planSync(twice,options{:},'createInterface','Tetrode');
verifyTrue(t,any(strcmp(plan.creates,'Tetrode interface "rat02 Tetrode"')));
twice.animal.probeImplants = {struct('probe','An older probe name')};
plan = ce.brainstem.planSync(twice,options{:});
verifyEqual(t,{plan.missing.code},{'interface'});

% The animal has several probes in BrainSTEM: the one of that design is used.
[api,ids] = seededServer(true);
design = add(api,'consumable',struct('name','Buzsaki64','type','SiliconProbeDesign'));
second = add(api,'experimentalinterface',struct('name','rat01 second probe','type','SiliconProbe','subject',ids.subject));
session.animal.probeImplants{1}.brainstemDesignID = design;
options = {'api',api,'direction','push','timeZone','UTC'};
plan = ce.brainstem.planSync(session,options{:});
verifyEqual(t,{plan.missing.code},{'interfaceChoice'});            % BrainSTEM does not say which design they are
add(api,'materialusage',struct('experimental_interface',second,'consumable',design,'type','SiliconProbe'));
plan = ce.brainstem.planSync(session,options{:});
verifyEmpty(t,plan.missing);
result = ce.brainstem.applyPlan(session,plan,'api',api);
recording = stored(api,'dataacquisition',result.session.general.brainstem.data_acquisition_id);
verifyEqual(t,recording.interfaces,{second});
sent = writes(api);
verifyFalse(t,any(strcmp(sent(:,1),'experimentalinterface')),'no probe is created');
% A session without implants is asked, as before.
plain = syntheticSession(t.TestData.folder); plain.general.name = 'rat01_day2';
plan = ce.brainstem.planSync(plain,options{:});
verifyEqual(t,{plan.missing.code},{'interfaceChoice'});
end

function testServerStoringValuesDifferentlyIsNotARecurringChange(t)
[api,~] = seededServer(true);
api.settings('wholeSeconds') = true;
session = syntheticSession(t.TestData.folder);
plan = ce.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
result = ce.brainstem.applyPlan(session,plan,'api',api);
maze = result.items(strcmp({result.items.label},'Epoch "maze"'));
verifyEqual(t,maze.outcome,'Created in BrainSTEM');
again = ce.brainstem.planSync(result.session,'api',api,'timeZone','UTC');
verifyTrue(t,all(strcmp({again.items.state},'same')));
% A later local edit is still seen against the value that was sent.
edited = result.session; edited.epochs{2}.stopTime = 1900;
again = ce.brainstem.planSync(edited,'api',api,'timeZone','UTC');
verifyEqual(t,{again.items(~strcmp({again.items.state},'same')).state},{'localChanged'});
end

function testFailedWriteReportsWhatWasWrittenAndReturnsNoCandidate(t)
[api,~] = seededServer(true);
api.settings('failOn') = 'epoch';
session = syntheticSession(t.TestData.folder);
plan = ce.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
try
    ce.brainstem.applyPlan(session,plan,'api',api);
    verifyFail(t,'A failed write must raise an error.');
catch exception
    verifyEqual(t,exception.identifier,'ce:brainstem:PartialWrite');
    verifySubstring(t,exception.message,'Created session "rat01_day1"');
    verifySubstring(t,exception.message,'The session file was not changed');
end
% The next attempt finds the records by name and only sends what is still missing.
api.settings('failOn') = '';
before = size(writes(api),1);
plan = ce.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
verifyEqual(t,plan.creates,{'2 epoch(s)'});
ce.brainstem.applyPlan(session,plan,'api',api);
sent = writes(api);
verifyEqual(t,sent(before+1:end,1)',{'epoch','epoch'});
end

function testUnconfirmedWriteIsNotSuccess(t)
[api,~] = seededServer(true);
api.settings('echoOn') = 'session';   % the client returning its input instead of the stored record
session = syntheticSession(t.TestData.folder);
plan = ce.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
try
    ce.brainstem.applyPlan(session,plan,'api',api);
    verifyFail(t,'An unconfirmed write must raise an error.');
catch exception
    verifyEqual(t,exception.identifier,'ce:brainstem:UnconfirmedWrite');
    verifySubstring(t,exception.message,'did not confirm the session write');
end
end

function testAmbiguousIdentityIsReportedNotGuessed(t)
[api,ids] = seededServer(true);
session = pushed(t,api);
% A second recording in the same session, and no stored link: details are left out.
unlinked = session; unlinked.general = rmfield(session.general,'brainstem');
add(api,'dataacquisition',struct('session',session.general.brainstem.session_id,'type','ExtracellularEphys','interfaces',{{ids.interface}}));
plan = ce.brainstem.planSync(unlinked,'api',api,'timeZone','UTC');
verifyFalse(t,any(strncmp({plan.items.key},'ephys.',6)));
verifyTrue(t,any(contains(plan.notes,'2 extracellular recordings')));
% The stored link still identifies the right one.
plan = ce.brainstem.planSync(session,'api',api,'timeZone','UTC');
verifyTrue(t,any(strncmp({plan.items.key},'ephys.',6)));
% Two session epochs share a name: neither is matched to the single remote one by count.
twin = unlinked; twin.epochs = {rmfield(session.epochs{1},'brainstemID'),rmfield(session.epochs{1},'brainstemID')};
plan = ce.brainstem.planSync(twin,'api',api,'timeZone','UTC');
keys = {plan.items(strncmp({plan.items.key},'epoch:',6)).key};
verifyEqual(t,nnz(strncmp(keys,'epoch:local:',12)),2); verifyEqual(t,numel(keys),4);
% Two animals on the session and neither has the session's animal name.
other = add(api,'subject',struct('name','rat99','species',ids.species,'sex','U','status','unknown'));
record = stored(api,'session',session.general.brainstem.session_id); record.subjects = {ids.subject,other};
put(api,'session',record);
renamed = unlinked; renamed.animal.name = 'someone else';
verifyError(t,@() ce.brainstem.planSync(renamed,'api',api,'timeZone','UTC'),'ce:brainstem:AmbiguousSubject');
end

function testRemoteDeletionAndClearedValuesAreNeverPropagated(t)
[api,~] = seededServer(true);
session = pushed(t,api);
remove(api,'epoch',session.epochs{2}.brainstemID);
record = stored(api,'session',session.general.brainstem.session_id); record.description = '';
put(api,'session',record);
session.animal.geneticLine = '';
plan = ce.brainstem.planSync(session,'api',api,'timeZone','UTC');
open = plan.items(~strcmp({plan.items.state},'same'));
verifyEqual(t,{open.state},{'remoteChanged','localChanged','remoteDeleted'});
% Notes cleared in BrainSTEM are not erased here, and the removed epoch is left alone.
% The genetic line cleared in the session is not erased in BrainSTEM, which owns
% the animal: its value is proposed back to the session.
verifyEqual(t,{open.action},{'skip','pull','skip'});
before = size(writes(api),1);
result = ce.brainstem.applyPlan(session,plan,'api',api);
verifyEqual(t,size(writes(api),1),before);
verifyEqual(t,result.session.general.notes,session.general.notes);
verifyEqual(t,result.session.animal.geneticLine,'Wild type');
verifyEqual(t,numel(result.session.epochs),2);
end

function testDurationsDatesAndUnitsAreConverted(t)
[api,~] = seededServer(true);
session = pushed(t,api);
add(api,'epoch',struct('name','long','session',session.general.brainstem.session_id,'start','1 02:03:04.500000','end','1 03:00:00'));
acquisition = stored(api,'dataacquisition',session.general.brainstem.data_acquisition_id);
acquisition.details.sr = struct('value',20,'unit','kHz');
acquisition.details.lsb = struct('value',0.000195,'unit','mV');
put(api,'dataacquisition',acquisition);
record = stored(api,'session',session.general.brainstem.session_id); record.date_time = '2026-03-02T23:30:00.250000-02:00';
put(api,'session',record);
plan = ce.brainstem.planSync(session,'api',api,'direction','pull','timeZone','UTC');
result = ce.brainstem.applyPlan(session,plan,'api',api);
verifyEqual(t,result.session.epochs{3}.startTime,93784.5); verifyEqual(t,result.session.epochs{3}.stopTime,97200);
% Units are converted when read; the recording details themselves are not copied.
read = @(key) plan.items(strcmp({plan.items.key},key)).remote;
verifyEqual(t,read('ephys.sr'),20000); verifyEqual(t,read('ephys.lsb'),0.195,'AbsTol',1e-12);
verifyEqual(t,result.session.extracellular.sr,30000);
verifyEqual(t,result.session.general.date,'2026-03-03'); verifyEqual(t,result.session.general.time,'01:30:00');
% The same instant read in another zone gives that zone's wall clock.
plan = ce.brainstem.planSync(session,'api',api,'direction','pull','timeZone','Europe/Copenhagen');
when = plan.items(strcmp({plan.items.key},'session.date_time'));
verifyEqual(t,when.remote,'2026-03-03 02:30:00');
% A date that is not ISO is neither sent nor guessed.
session.general.date = '03/02/2026';
plan = ce.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
when = plan.items(strcmp({plan.items.key},'session.date_time'));
verifyEmpty(t,when.local); verifyNotEqual(t,when.action,'push');
verifyTrue(t,any(contains(plan.notes,'not an ISO date')));
end

function testInvalidPulledValuesChangeNothing(t)
[api,~] = seededServer(true);
session = pushed(t,api);
add(api,'epoch',struct('name','reversed','session',session.general.brainstem.session_id,'start','00:20:00','end','00:10:00'));
plan = ce.brainstem.planSync(session,'api',api,'direction','pull','timeZone','UTC');
before = size(writes(api),1);
verifyError(t,@() ce.brainstem.applyPlan(session,plan,'api',api),'ce:brainstem:InvalidCandidate');
verifyEqual(t,size(writes(api),1),before);
edited = plan; edited.items(1).action = 'delete';
verifyError(t,@() ce.brainstem.applyPlan(session,edited,'api',api),'ce:brainstem:InvalidPlan');
end

function testSyncFileIsDryByDefaultAndSavesWithRevisionGuard(t)
[api,~] = seededServer(true);
session = syntheticSession(t.TestData.folder);
file = fullfile(t.TestData.folder,'rat01_day1.session.mat');
save(file,'session');
[~,~,original] = ce.brainstem.readSessionFile(file);
result = ce.brainstem.sync(t.TestData.folder,'api',api,'verbose',false,'timeZone','UTC');
verifyFalse(t,result.applied); verifyEmpty(t,writes(api));
[~,~,unchanged] = ce.brainstem.readSessionFile(file);
verifyEqual(t,unchanged,original);

result = ce.brainstem.push(file,'api',api,'verbose',false,'timeZone','UTC','dryRun',false);
verifyTrue(t,result.applied); verifyTrue(t,result.changed);
[~,canonical] = ce.brainstem.readSessionFile(file);
verifyEqual(t,result.saved,canonical);
saved = ce.brainstem.readSessionFile(file);
verifyEqual(t,saved.general.brainstem.session_id,result.session.general.brainstem.session_id);
verifyEqual(t,saved.custom,session.custom);
verifyNotEmpty(t,dir(fullfile(t.TestData.folder,'revisions_session','*.mat')));

% An invalid session file is refused before BrainSTEM is touched.
broken = saved; broken.extracellular.nChannels = -1; broken.general.notes = 'changed';
session = broken; save(file,'session'); %#ok<NASGU>
before = size(writes(api),1);
verifyError(t,@() ce.brainstem.push(file,'api',api,'verbose',false,'timeZone','UTC','dryRun',false), ...
    'ce:brainstem:InvalidSession');
verifyEqual(t,size(writes(api),1),before);
verifyError(t,@() ce.brainstem.sync(fullfile(t.TestData.folder,'absent.session.mat'),'api',api), ...
    'ce:brainstem:MissingSessionFile');
end

function testConnectUsesTheClientWithPatchForUpdates(t)
stub = fullfile(t.TestData.folder,'client'); package = fullfile(stub,'+brainstem'); mkdir(package);
writeFunction(fullfile(package,'env_defaults.m'),'function [url,token] = env_defaults(), url = ''https://env.test''; token = ''''; end');
writeFunction(fullfile(package,'load.m'),['function out = load(varargin), calls = getappdata(0,''ceBrainstemStubCalls''); ', ...
    'calls{end+1} = [{''load''},varargin]; setappdata(0,''ceBrainstemStubCalls'',calls); out = struct(''sessions'',[]); end']);
writeFunction(fullfile(package,'save.m'),['function out = save(varargin), calls = getappdata(0,''ceBrainstemStubCalls''); ', ...
    'calls{end+1} = [{''save''},varargin]; setappdata(0,''ceBrainstemStubCalls'',calls); out = struct(''session'',struct(''id'',''x'')); end']);
addpath(stub,'-begin'); setappdata(0,'ceBrainstemStubCalls',{});
verifyError(t,@() ce.brainstem.connect('interactive',false),'ce:brainstem:NotAuthenticated');
api = ce.brainstem.connect('token','secret','interactive',false);
verifyEqual(t,api.url,'https://env.test/');
api.load('session','id','abc');
api.save('session',struct('name','new'));
api.save('session',struct('id','abc','name','renamed'));
calls = getappdata(0,'ceBrainstemStubCalls');
settings = struct('url','https://env.test/','token','secret');
verifyEqual(t,calls{1},{'load','model','session','settings',settings,'id','abc'});
verifyEqual(t,calls{2},{'save','data',struct('name','new'),'model','session','settings',settings});
verifyEqual(t,calls{3},{'save','data',struct('id','abc','name','renamed'),'model','session','settings',settings,'method','patch'});
end

% ---------------------------------------------------------------------------
% Fixtures

function session = syntheticSession(folder)
session = brainstemTestSession(folder);
end

function session = pushed(t,api)
session = syntheticSession(t.TestData.folder);
plan = ce.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
result = ce.brainstem.applyPlan(session,plan,'api',api);
session = result.session;
end

function list = actions(plan,keys)
list = cellfun(@(key) plan.items(strcmp({plan.items.key},key)).action,keys,'UniformOutput',false);
end

function [api,ids] = seededServer(withAnimal)
if withAnimal, [api,ids] = brainstemTestServer('animal'); else, [api,ids] = brainstemTestServer('taxonomy'); end
end

function api = fakeServer(~)
api = brainstemTestServer('empty');
end

function list = writes(api), list = api.settings('writes'); end
function id = add(api,model,record), id = api.add(model,record); end
function record = stored(api,model,id), record = api.records([model,'/',id]); end
function put(api,model,record), api.records([model,'/',record.id]) = record; end %#ok<NASGU>
function remove(api,model,id), api.records.remove([model,'/',id]); end

function writeFunction(file,text)
fid = fopen(file,'w'); cleanup = onCleanup(@() fclose(fid)); fprintf(fid,'%s\n',text);
end
