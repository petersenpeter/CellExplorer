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
plan = ce.integrations.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
verifyEmpty(t,plan.missing);
verifyEqual(t,plan.creates,{'Session "rat01_day1"','Extracellular electrophysiology recording','2 epoch(s)'});
verifyEmpty(t,writes(api));

result = ce.integrations.brainstem.applyPlan(session,plan,'api',api);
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
verifyTrue(t,ce.data.validateSessionMetadata(linked).valid);
end

function testRepeatedSynchronizationIsIdempotent(t)
[api,~] = seededServer(true);
session = pushed(t,api);
before = size(writes(api),1);
plan = ce.integrations.brainstem.planSync(session,'api',api,'timeZone','UTC');
verifyTrue(t,all(strcmp({plan.items.state},'same')));
verifyEmpty(t,ce.integrations.brainstem.summarize(plan));
result = ce.integrations.brainstem.applyPlan(session,plan,'api',api);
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
plan = ce.integrations.brainstem.planSync(draft,'api',api,'direction','pull','timeZone','UTC');
state = containers.Map({plan.items.key},{plan.items.state});
verifyEqual(t,state('session.date_time'),'remoteOnly'); verifyEqual(t,state('ephys.sr'),'conflict');
% The sampling rate is what the data files say: it is reported, never copied.
verifyEqual(t,actions(plan,{'ephys.sr'}),{'skip'});
before = size(writes(api),1);
result = ce.integrations.brainstem.applyPlan(draft,plan,'api',api);
verifyEqual(t,size(writes(api),1),before);
pulled = result.session;
verifyEqual(t,pulled.general.date,'2026-03-02'); verifyEqual(t,pulled.general.time,'10:15:00');
verifyEqual(t,pulled.general.notes,['First line',newline,'a < b']);
verifyEqual(t,pulled.animal.sex,'Male'); verifyEqual(t,pulled.animal.species,'Rattus norvegicus');
verifyEqual(t,pulled.animal.strain,'Long Evans'); verifyEqual(t,pulled.animal.geneticLine,'Wild type');
verifyEqual(t,pulled.extracellular.sr,20000);
verifyEqual(t,pulled.channelTags.Bad.channels,4); verifyEqual(t,pulled.channelTags.Bad.electrodeGroups,2);
verifyEqual(t,numel(pulled.epochs),2);
verifyEqual(t,pulled.epochs{2}.name,'maze'); verifyEqual(t,pulled.epochs{2}.stopTime,1800.5);
verifyNotEmpty(t,pulled.epochs{2}.brainstemID);
verifyTrue(t,ce.data.validateSessionMetadata(pulled).valid);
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

plan = ce.integrations.brainstem.planSync(session,'api',api,'timeZone','UTC');
changed = plan.items(~strcmp({plan.items.state},'same'));
verifyEqual(t,{changed.key},{'session.description','session.date_time','ephys.nSamples','ephys.channelTags', ...
    ['epoch:',session.epochs{1}.brainstemID]});
verifyEqual(t,{changed.state},{'localChanged','remoteChanged','remoteChanged','conflict','conflict'});
verifyEqual(t,{changed.owner},{'both','both','local','both','local'});
verifyEqual(t,{changed.action},{'push','pull','skip','skip','skip'});

one = @(direction) actions(ce.integrations.brainstem.planSync(session,'api',api,'timeZone','UTC','direction',direction),{changed.key});
verifyEqual(t,one('pull'),{'skip','pull','skip','pull','skip'});
verifyEqual(t,one('push'),{'push','skip','skip','push','push'});
resolved = ce.integrations.brainstem.planSync(session,'api',api,'timeZone','UTC','resolve','remote');
verifyEqual(t,actions(resolved,{changed.key}),{'push','pull','skip','pull','skip'});

before = size(writes(api),1);
result = ce.integrations.brainstem.applyPlan(session,plan,'api',api);
sent = writes(api);
verifyEqual(t,sent(before+1:end,1)',{'session'});
verifyEqual(t,result.session.general.time,'11:00:00');
verifyEqual(t,result.session.extracellular.nSamples,600000);
verifyEqual(t,result.session.epochs{1}.stopTime,650);
% The applied fields are settled; what was skipped is reported again.
again = ce.integrations.brainstem.planSync(result.session,'api',api,'timeZone','UTC');
open = again.items(~strcmp({again.items.state},'same'));
verifyEqual(t,{open.state},{'remoteChanged','conflict','conflict'});
end

function testOwnershipLimitsWhatEachSideMayChange(t)
[api,ids] = seededServer(true);
animal = stored(api,'subject',ids.subject); animal.sex = 'F'; animal.genetic_line = '';
put(api,'subject',animal);
session = syntheticSession(t.TestData.folder);
% BrainSTEM owns the animal: its value is proposed, a session-only value is reported.
plan = ce.integrations.brainstem.planSync(session,'api',api,'timeZone','UTC');
keys = {plan.items.key};
sex = plan.items(strcmp(keys,'subject.sex')); line = plan.items(strcmp(keys,'subject.genetic_line'));
verifyEqual(t,{sex.owner,sex.state,sex.action},{'remote','conflict','pull'});
verifyEqual(t,{line.owner,line.state,line.action},{'remote','localOnly','skip'});
verifySubstring(t,line.note,'existing animal is not changed');
push = ce.integrations.brainstem.planSync(session,'api',api,'timeZone','UTC','direction','push');
verifyEqual(t,actions(push,{'subject.sex','subject.genetic_line'}),{'skip','skip'});
edited = push; edited.items(strcmp(keys,'subject.sex')).action = 'push';
verifyError(t,@() ce.integrations.brainstem.applyPlan(session,edited,'api',api),'ce:integrations:brainstem:InvalidPlan');
verifyEmpty(t,writes(api));

result = ce.integrations.brainstem.applyPlan(session,plan,'api',api);
sent = writes(api);
verifyFalse(t,any(strcmp(sent(:,1),'subject')));
verifyEqual(t,stored(api,'subject',ids.subject),animal);
verifyEqual(t,result.session.animal.sex,'Female'); verifyEqual(t,result.session.animal.geneticLine,'Wild type');

% The session file owns what the data files say: a BrainSTEM edit is reported, never copied.
linked = result.session;
acquisition = stored(api,'dataacquisition',linked.general.brainstem.data_acquisition_id);
acquisition.details.nChannels = 8; put(api,'dataacquisition',acquisition);
pull = ce.integrations.brainstem.planSync(linked,'api',api,'timeZone','UTC','direction','pull');
channels = pull.items(strcmp({pull.items.key},'ephys.nChannels'));
verifyEqual(t,{channels.owner,channels.state,channels.action},{'local','remoteChanged','skip'});
verifySubstring(t,channels.note,'never replaced');
edited = pull; edited.items(strcmp({pull.items.key},'ephys.nChannels')).action = 'pull';
verifyError(t,@() ce.integrations.brainstem.applyPlan(linked,edited,'api',api),'ce:integrations:brainstem:InvalidPlan');
result = ce.integrations.brainstem.applyPlan(linked,pull,'api',api);
verifyEqual(t,result.session.extracellular.nChannels,4);
end

function testUnlinkedSessionIsFoundByStorageNameThenName(t)
[api,ids] = seededServer(true);
id = add(api,'session',struct('name','Day 1 on the track','name_used_in_storage','rat01_day1','status','performed', ...
    'session_type','subject','projects',{{ids.project}},'subjects',{{ids.subject}}));
session = syntheticSession(t.TestData.folder);
plan = ce.integrations.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
verifyEqual(t,plan.remote.session.id,id);
verifyFalse(t,any(contains(plan.creates,'Session')));
verifyTrue(t,any(contains(plan.notes,'named "Day 1 on the track" in BrainSTEM')));
result = ce.integrations.brainstem.applyPlan(session,plan,'api',api);
verifyEqual(t,nnz(strncmp(api.records.keys,'session/',8)),1);
verifyEqual(t,getfield(stored(api,'session',id),'name'),'Day 1 on the track'); %#ok<GFLD>
verifyEqual(t,result.session.general.brainstem.session_id,id);
% Another session carries the folder name as its own name: reported, not guessed.
add(api,'session',struct('name','rat01_day1','status','performed','session_type','subject', ...
    'projects',{{ids.project}},'subjects',{{ids.subject}}));
verifyError(t,@() ce.integrations.brainstem.planSync(session,'api',api,'timeZone','UTC'),'ce:integrations:brainstem:AmbiguousSession');
% The stored link still identifies the session.
plan = ce.integrations.brainstem.planSync(result.session,'api',api,'timeZone','UTC');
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
verifyEqual(t,ce.integrations.brainstem.sessionUrl(session),session.general.brainstem.url);
plan = ce.integrations.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
verifyEqual(t,plan.remote.session.id,id);
verifyFalse(t,any(contains(plan.creates,'Session')));

% Connected to another server: refused before anything is read, in every direction.
staging = api; staging.url = 'https://staging.test/';
staging.load = @(varargin) error('test:NoRead','Nothing may be read from the other server.');
for direction = {'both','pull','push'}
    verifyError(t,@() ce.integrations.brainstem.planSync(session,'api',staging,'direction',direction{1}), ...
        'ce:integrations:brainstem:OtherServer');
end
verifyEmpty(t,writes(api));
% Linking to the connected server instead has to be asked for.
relinked = ce.integrations.brainstem.planSync(session,'api',setfield(api,'url','https://staging.test/'), ...
    'direction','push','timeZone','UTC','relink',true);
verifyEmpty(t,relinked.link.session);
verifyTrue(t,any(contains(relinked.notes,'another BrainSTEM server')));

result = ce.integrations.brainstem.applyPlan(session,plan,'api',api);
block = result.session.general.brainstem;
verifyEqual(t,block.server,api.url); verifyEqual(t,block.session_id,id);
verifyEqual(t,block.name_used_in_storage,'rat01_day1');
verifyNotEmpty(t,block.data_acquisition_id); verifyNotEqual(t,block.fetched,'2026-10-25T13:00:00');
verifyTrue(t,ce.data.validateSessionMetadata(result.session).valid);
end

function testProjectsAndStoragesAreSetOnCreateThenReadFromBrainstem(t)
[api,ids] = seededServer(true);
first = add(api,'datastorage',struct('name','NYUshare_Peter'));
add(api,'datastorage',struct('name','PeterSetup_DataDrive3'));
cooling = add(api,'project',struct('name','Cooling, focal'));
session = syntheticSession(t.TestData.folder);
session.general.repositories = {'NYUshare_Peter','Unknown drive'};

% A new session is linked to the data storages BrainSTEM has under those names.
plan = ce.integrations.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
storage = plan.items(strcmp({plan.items.key},'session.datastorage'));
verifyEqual(t,{storage.owner,storage.state,storage.action,storage.forbidden},{'both','localOnly','push',''});
verifyTrue(t,any(contains(plan.notes,'no data storage named "Unknown drive"')));
result = ce.integrations.brainstem.applyPlan(session,plan,'api',api);
sent = writes(api);
verifyEqual(t,sent(:,1)',{'session','dataacquisition','epoch','epoch'});
verifyNotEmpty(t,strfind(sent{1,2},['"datastorage":["',first,'"]']));
verifyNotEmpty(t,strfind(sent{1,2},['"projects":["',ids.project,'"]']));
verifyEqual(t,nnz(strncmp(api.records.keys,'datastorage/',12)),2);
linked = result.session; id = linked.general.brainstem.session_id;

% Projects of an existing session are read from BrainSTEM and never sent.
record = stored(api,'session',id); record.projects = {ids.project,cooling};
put(api,'session',record);
plan = ce.integrations.brainstem.planSync(linked,'api',api,'timeZone','UTC');
projects = plan.items(strcmp({plan.items.key},'session.projects'));
verifyEqual(t,{projects.state,projects.action,projects.forbidden},{'remoteChanged','pull','push'});
verifyEqual(t,projects.remote,{'Cooling, focal','Place cells'});
push = ce.integrations.brainstem.planSync(linked,'api',api,'timeZone','UTC','direction','push');
verifyEqual(t,actions(push,{'session.projects'}),{'skip'});
edited = push; edited.items(strcmp({push.items.key},'session.projects')).action = 'push';
verifyError(t,@() ce.integrations.brainstem.applyPlan(linked,edited,'api',api),'ce:integrations:brainstem:InvalidPlan');
result = ce.integrations.brainstem.applyPlan(linked,plan,'api',api);
verifyEqual(t,result.session.general.projects,'Cooling, focal, Place cells');   % text stays text
verifyEqual(t,size(writes(api),1),4);
% The same projects written another way are not a difference.
other = result.session; other.general.projects = {'Place cells','Cooling, focal'};
again = ce.integrations.brainstem.planSync(other,'api',api,'timeZone','UTC');
verifyEqual(t,again.items(strcmp({again.items.key},'session.projects')).state,'same');
end

function testPushAddsDataStorageLinksToAnExistingSessionAndNeverRemoves(t)
[api,~] = seededServer(true);
first = add(api,'datastorage',struct('name','NYUshare_Peter'));
second = add(api,'datastorage',struct('name','PeterSetup_DataDrive3'));
third = add(api,'datastorage',struct('name','Archive'));
session = syntheticSession(t.TestData.folder); session.general.repositories = {'NYUshare_Peter'};
plan = ce.integrations.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
linked = getfield(ce.integrations.brainstem.applyPlan(session,plan,'api',api),'session'); %#ok<GFLD>
id = linked.general.brainstem.session_id;
verifyEqual(t,getfield(stored(api,'session',id),'datastorage'),{first}); %#ok<GFLD>
base = size(writes(api),1);

% The session file names more than BrainSTEM links: the missing links are added,
% one link record each, and the session's own list is never sent.
linked.general.repositories = {'NYUshare_Peter','Unknown drive','PeterSetup_DataDrive3'};
plan = ce.integrations.brainstem.planSync(linked,'api',api,'timeZone','UTC');
storage = plan.items(strcmp({plan.items.key},'session.datastorage'));
verifyEqual(t,{storage.state,storage.action,storage.forbidden},{'localChanged','push',''});
% With nothing stored from an earlier synchronization, the fuller list is proposed.
fresh = linked; fresh.general.brainstem.base = fresh.general.brainstem.base([]);
storage = getfield(ce.integrations.brainstem.planSync(fresh,'api',api,'timeZone','UTC'),'items'); %#ok<GFLD>
storage = storage(strcmp({storage.key},'session.datastorage'));
verifyEqual(t,{storage.state,storage.action},{'conflict','push'});
verifyEqual(t,plan.creates,{'Link to data storage "PeterSetup_DataDrive3"'});
verifyTrue(t,any(contains(plan.notes,'no data storage named "Unknown drive"')));
result = ce.integrations.brainstem.applyPlan(linked,plan,'api',api);
sent = writes(api);
verifyEqual(t,sent(base+1:end,1)',{'sessiondatastorage'});
verifyEqual(t,jsondecode(sent{end,2}),struct('session',id,'datastorage',second,'order',1));
verifyEqual(t,result.written,{'Linked data storage "PeterSetup_DataDrive3"'});
verifyEqual(t,reshape(getfield(stored(api,'session',id),'datastorage'),1,[]),{first,second}); %#ok<GFLD>
verifyEqual(t,result.session.general.repositories,linked.general.repositories);

% Nothing is left to add: sending is ruled out, and the difference stays visible.
linked = result.session;
plan = ce.integrations.brainstem.planSync(linked,'api',api,'timeZone','UTC','direction','push');
storage = plan.items(strcmp({plan.items.key},'session.datastorage'));
verifyEqual(t,{storage.state,storage.action,storage.forbidden},{'conflict','skip','push'});
edited = plan; edited.items(strcmp({plan.items.key},'session.datastorage')).action = 'push';
verifyError(t,@() ce.integrations.brainstem.applyPlan(linked,edited,'api',api),'ce:integrations:brainstem:InvalidPlan');
linked.general.repositories = {'PeterSetup_DataDrive3','NYUshare_Peter'};   % same names, other order
plan = ce.integrations.brainstem.planSync(linked,'api',api,'timeZone','UTC');
verifyTrue(t,all(strcmp({plan.items.state},'same')));
linked = getfield(ce.integrations.brainstem.applyPlan(linked,plan,'api',api),'session'); %#ok<GFLD>

% A link added in BrainSTEM is copied to the session, in BrainSTEM's order.
record = stored(api,'session',id); record.datastorage = {third,first,second}; put(api,'session',record);
plan = ce.integrations.brainstem.planSync(linked,'api',api,'timeZone','UTC');
storage = plan.items(strcmp({plan.items.key},'session.datastorage'));
verifyEqual(t,{storage.state,storage.action},{'remoteChanged','pull'});
before = size(writes(api),1);
result = ce.integrations.brainstem.applyPlan(linked,plan,'api',api);
verifyEqual(t,result.session.general.repositories,{'Archive','NYUshare_Peter','PeterSetup_DataDrive3'});
verifyEqual(t,size(writes(api),1),before);

% A name removed from the session file removes nothing in BrainSTEM.
linked = result.session; linked.general.repositories = {'NYUshare_Peter','PeterSetup_DataDrive3'};
plan = ce.integrations.brainstem.planSync(linked,'api',api,'timeZone','UTC','direction','push');
storage = plan.items(strcmp({plan.items.key},'session.datastorage'));
verifyEqual(t,{storage.state,storage.action,storage.forbidden},{'localChanged','skip','push'});
ce.integrations.brainstem.applyPlan(linked,plan,'api',api);
verifyEqual(t,size(writes(api),1),before);
verifyEqual(t,reshape(getfield(stored(api,'session',id),'datastorage'),1,[]),{third,first,second}); %#ok<GFLD>
end

function testLinkStatusDescribesTheStoredLinkWithoutARequest(t)
session = syntheticSession(t.TestData.folder);
status = ce.integrations.brainstem.linkStatus(session);
verifyFalse(t,status.linked); verifyEqual(t,status.text,'Not linked'); verifyEmpty(t,status.url);
[api,~] = seededServer(true);
linked = pushed(t,api);
status = ce.integrations.brainstem.linkStatus(linked);
verifyTrue(t,status.linked); verifyEqual(t,status.server,api.url);
verifyEqual(t,status.url,linked.general.brainstem.url);
verifyEqual(t,status.text,['Linked (',linked.general.brainstem.fetched(1:10),')']);
verifySubstring(t,status.detail,'Last synchronized');
% A link written without a time, and something that is not a session.
linked.general.brainstem.fetched = '';
verifyEqual(t,getfield(ce.integrations.brainstem.linkStatus(linked),'text'),'Linked'); %#ok<GFLD>
verifyFalse(t,getfield(ce.integrations.brainstem.linkStatus(struct),'linked')); %#ok<GFLD>
end

function testMissingRequirementsBlockEveryWrite(t)
api = fakeServer(false);
session = syntheticSession(t.TestData.folder);
plan = ce.integrations.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
verifyEqual(t,{plan.missing.code},{'subject','project','interface'});
verifyError(t,@() ce.integrations.brainstem.applyPlan(session,plan,'api',api),'ce:integrations:brainstem:PlanIncomplete');
verifyEmpty(t,writes(api));
% A pull with nothing to read is a note, not an error, and changes nothing.
pull = ce.integrations.brainstem.planSync(session,'api',api,'direction','pull','timeZone','UTC');
verifyTrue(t,any(contains(pull.notes,'no session with the name')));
result = ce.integrations.brainstem.applyPlan(session,pull,'api',api);
verifyFalse(t,result.changed); verifyEmpty(t,writes(api));
end

function testCreatesAnimalAndProbeOnlyWhenAllowed(t)
[api,ids] = seededServer(false);
session = syntheticSession(t.TestData.folder);
options = {'api',api,'direction','push','timeZone','UTC','createSubject',true};
plan = ce.integrations.brainstem.planSync(session,options{:});
verifyEqual(t,{plan.missing.code},{'interface'});
verifyEqual(t,plan.missing.choices{1},'SiliconProbe');
bad = ce.integrations.brainstem.planSync(session,options{:},'createInterface','OpticFiber');
verifyEqual(t,{bad.missing.code},{'interface'});
plan = ce.integrations.brainstem.planSync(session,options{:},'createInterface','SiliconProbe');
verifyEmpty(t,plan.missing);
ce.integrations.brainstem.applyPlan(session,plan,'api',api);
sent = writes(api);
verifyEqual(t,sent(:,1)',{'subject','session','experimentalinterface','dataacquisition','epoch','epoch'});
animal = jsondecode(sent{1,2});
verifyEqual(t,animal.species,ids.species); verifyEqual(t,animal.sex,'M'); verifyEqual(t,animal.status,'unknown');
verifyEqual(t,animal.strain,ids.strain); verifyNotEmpty(t,strfind(sent{1,2},['"projects":["',ids.project,'"]']));
probe = jsondecode(sent{3,2});
verifyEqual(t,probe.type,'SiliconProbe'); verifyEqual(t,probe.persistence,'chronic'); verifyEqual(t,probe.target_type,'subject');
% Unknown session type: persistence is asked for, not assumed.
session.general.sessionType = 'Unknown'; session.general.name = 'rat02_day1'; session.animal.name = 'rat02';
plan = ce.integrations.brainstem.planSync(session,options{:},'createInterface','SiliconProbe');
verifyEqual(t,{plan.missing.code},{'persistence'});
% A species BrainSTEM does not list is never created.
session.animal.species = 'Axolotl';
plan = ce.integrations.brainstem.planSync(session,options{:},'createInterface','SiliconProbe','interfacePersistence','session');
verifyEqual(t,{plan.missing.code},{'species'});
end

function testServerStoringValuesDifferentlyIsNotARecurringChange(t)
[api,~] = seededServer(true);
api.settings('wholeSeconds') = true;
session = syntheticSession(t.TestData.folder);
plan = ce.integrations.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
result = ce.integrations.brainstem.applyPlan(session,plan,'api',api);
maze = result.items(strcmp({result.items.label},'Epoch "maze"'));
verifyEqual(t,maze.outcome,'Created in BrainSTEM');
again = ce.integrations.brainstem.planSync(result.session,'api',api,'timeZone','UTC');
verifyTrue(t,all(strcmp({again.items.state},'same')));
% A later local edit is still seen against the value that was sent.
edited = result.session; edited.epochs{2}.stopTime = 1900;
again = ce.integrations.brainstem.planSync(edited,'api',api,'timeZone','UTC');
verifyEqual(t,{again.items(~strcmp({again.items.state},'same')).state},{'localChanged'});
end

function testFailedWriteReportsWhatWasWrittenAndReturnsNoCandidate(t)
[api,~] = seededServer(true);
api.settings('failOn') = 'epoch';
session = syntheticSession(t.TestData.folder);
plan = ce.integrations.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
try
    ce.integrations.brainstem.applyPlan(session,plan,'api',api);
    verifyFail(t,'A failed write must raise an error.');
catch exception
    verifyEqual(t,exception.identifier,'ce:integrations:brainstem:PartialWrite');
    verifySubstring(t,exception.message,'Created session "rat01_day1"');
    verifySubstring(t,exception.message,'The session file was not changed');
end
% The next attempt finds the records by name and only sends what is still missing.
api.settings('failOn') = '';
before = size(writes(api),1);
plan = ce.integrations.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
verifyEqual(t,plan.creates,{'2 epoch(s)'});
ce.integrations.brainstem.applyPlan(session,plan,'api',api);
sent = writes(api);
verifyEqual(t,sent(before+1:end,1)',{'epoch','epoch'});
end

function testUnconfirmedWriteIsNotSuccess(t)
[api,~] = seededServer(true);
api.settings('echoOn') = 'session';   % the client returning its input instead of the stored record
session = syntheticSession(t.TestData.folder);
plan = ce.integrations.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
try
    ce.integrations.brainstem.applyPlan(session,plan,'api',api);
    verifyFail(t,'An unconfirmed write must raise an error.');
catch exception
    verifyEqual(t,exception.identifier,'ce:integrations:brainstem:UnconfirmedWrite');
    verifySubstring(t,exception.message,'did not confirm the session write');
end
end

function testAmbiguousIdentityIsReportedNotGuessed(t)
[api,ids] = seededServer(true);
session = pushed(t,api);
% A second recording in the same session, and no stored link: details are left out.
unlinked = session; unlinked.general = rmfield(session.general,'brainstem');
add(api,'dataacquisition',struct('session',session.general.brainstem.session_id,'type','ExtracellularEphys','interfaces',{{ids.interface}}));
plan = ce.integrations.brainstem.planSync(unlinked,'api',api,'timeZone','UTC');
verifyFalse(t,any(strncmp({plan.items.key},'ephys.',6)));
verifyTrue(t,any(contains(plan.notes,'2 extracellular recordings')));
% The stored link still identifies the right one.
plan = ce.integrations.brainstem.planSync(session,'api',api,'timeZone','UTC');
verifyTrue(t,any(strncmp({plan.items.key},'ephys.',6)));
% Two session epochs share a name: neither is matched to the single remote one by count.
twin = unlinked; twin.epochs = {rmfield(session.epochs{1},'brainstemID'),rmfield(session.epochs{1},'brainstemID')};
plan = ce.integrations.brainstem.planSync(twin,'api',api,'timeZone','UTC');
keys = {plan.items(strncmp({plan.items.key},'epoch:',6)).key};
verifyEqual(t,nnz(strncmp(keys,'epoch:local:',12)),2); verifyEqual(t,numel(keys),4);
% Two animals on the session and neither has the session's animal name.
other = add(api,'subject',struct('name','rat99','species',ids.species,'sex','U','status','unknown'));
record = stored(api,'session',session.general.brainstem.session_id); record.subjects = {ids.subject,other};
put(api,'session',record);
renamed = unlinked; renamed.animal.name = 'someone else';
verifyError(t,@() ce.integrations.brainstem.planSync(renamed,'api',api,'timeZone','UTC'),'ce:integrations:brainstem:AmbiguousSubject');
end

function testRemoteDeletionAndClearedValuesAreNeverPropagated(t)
[api,~] = seededServer(true);
session = pushed(t,api);
remove(api,'epoch',session.epochs{2}.brainstemID);
record = stored(api,'session',session.general.brainstem.session_id); record.description = '';
put(api,'session',record);
session.animal.geneticLine = '';
plan = ce.integrations.brainstem.planSync(session,'api',api,'timeZone','UTC');
open = plan.items(~strcmp({plan.items.state},'same'));
verifyEqual(t,{open.state},{'remoteChanged','localChanged','remoteDeleted'});
verifyEqual(t,{open.action},{'skip','skip','skip'});
before = size(writes(api),1);
result = ce.integrations.brainstem.applyPlan(session,plan,'api',api);
verifyEqual(t,size(writes(api),1),before);
verifyEqual(t,result.session.general.notes,session.general.notes);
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
plan = ce.integrations.brainstem.planSync(session,'api',api,'direction','pull','timeZone','UTC');
result = ce.integrations.brainstem.applyPlan(session,plan,'api',api);
verifyEqual(t,result.session.epochs{3}.startTime,93784.5); verifyEqual(t,result.session.epochs{3}.stopTime,97200);
% Units are converted when read; the recording details themselves are not copied.
read = @(key) plan.items(strcmp({plan.items.key},key)).remote;
verifyEqual(t,read('ephys.sr'),20000); verifyEqual(t,read('ephys.lsb'),0.195,'AbsTol',1e-12);
verifyEqual(t,result.session.extracellular.sr,30000);
verifyEqual(t,result.session.general.date,'2026-03-03'); verifyEqual(t,result.session.general.time,'01:30:00');
% The same instant read in another zone gives that zone's wall clock.
plan = ce.integrations.brainstem.planSync(session,'api',api,'direction','pull','timeZone','Europe/Copenhagen');
when = plan.items(strcmp({plan.items.key},'session.date_time'));
verifyEqual(t,when.remote,'2026-03-03 02:30:00');
% A date that is not ISO is neither sent nor guessed.
session.general.date = '03/02/2026';
plan = ce.integrations.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
when = plan.items(strcmp({plan.items.key},'session.date_time'));
verifyEmpty(t,when.local); verifyNotEqual(t,when.action,'push');
verifyTrue(t,any(contains(plan.notes,'not an ISO date')));
end

function testInvalidPulledValuesChangeNothing(t)
[api,~] = seededServer(true);
session = pushed(t,api);
add(api,'epoch',struct('name','reversed','session',session.general.brainstem.session_id,'start','00:20:00','end','00:10:00'));
plan = ce.integrations.brainstem.planSync(session,'api',api,'direction','pull','timeZone','UTC');
before = size(writes(api),1);
verifyError(t,@() ce.integrations.brainstem.applyPlan(session,plan,'api',api),'ce:integrations:brainstem:InvalidCandidate');
verifyEqual(t,size(writes(api),1),before);
edited = plan; edited.items(1).action = 'delete';
verifyError(t,@() ce.integrations.brainstem.applyPlan(session,edited,'api',api),'ce:integrations:brainstem:InvalidPlan');
end

function testSyncFileIsDryByDefaultAndSavesWithRevisionGuard(t)
[api,~] = seededServer(true);
session = syntheticSession(t.TestData.folder);
file = fullfile(t.TestData.folder,'rat01_day1.session.mat');
save(file,'session');
original = ce.pipeline.fileFingerprint(file);
result = ce.integrations.brainstem.sync(t.TestData.folder,'api',api,'verbose',false,'timeZone','UTC');
verifyFalse(t,result.applied); verifyEmpty(t,writes(api));
verifyEqual(t,ce.pipeline.fileFingerprint(file),original);

result = ce.integrations.brainstem.push(file,'api',api,'verbose',false,'timeZone','UTC','dryRun',false);
verifyTrue(t,result.applied); verifyTrue(t,result.changed);
verifyEqual(t,result.saved,ce.io.canonicalPath(file));
saved = ce.io.readSession(file);
verifyEqual(t,saved.general.brainstem.session_id,result.session.general.brainstem.session_id);
verifyEqual(t,saved.custom,session.custom);
verifyNotEmpty(t,dir(fullfile(t.TestData.folder,'revisions_session','*.mat')));

% An invalid session file is refused before BrainSTEM is touched.
broken = saved; broken.extracellular.nChannels = -1; broken.general.notes = 'changed';
session = broken; save(file,'session'); %#ok<NASGU>
before = size(writes(api),1);
verifyError(t,@() ce.integrations.brainstem.push(file,'api',api,'verbose',false,'timeZone','UTC','dryRun',false), ...
    'ce:integrations:brainstem:InvalidSession');
verifyEqual(t,size(writes(api),1),before);
verifyError(t,@() ce.integrations.brainstem.sync(fullfile(t.TestData.folder,'absent.session.mat'),'api',api), ...
    'ce:integrations:brainstem:MissingSessionFile');
end

function testConnectUsesTheClientWithPatchForUpdates(t)
stub = fullfile(t.TestData.folder,'client'); package = fullfile(stub,'+brainstem'); mkdir(package);
writeFunction(fullfile(package,'env_defaults.m'),'function [url,token] = env_defaults(), url = ''https://env.test''; token = ''''; end');
writeFunction(fullfile(package,'load.m'),['function out = load(varargin), calls = getappdata(0,''ceBrainstemStubCalls''); ', ...
    'calls{end+1} = [{''load''},varargin]; setappdata(0,''ceBrainstemStubCalls'',calls); out = struct(''sessions'',[]); end']);
writeFunction(fullfile(package,'save.m'),['function out = save(varargin), calls = getappdata(0,''ceBrainstemStubCalls''); ', ...
    'calls{end+1} = [{''save''},varargin]; setappdata(0,''ceBrainstemStubCalls'',calls); out = struct(''session'',struct(''id'',''x'')); end']);
addpath(stub,'-begin'); setappdata(0,'ceBrainstemStubCalls',{});
verifyError(t,@() ce.integrations.brainstem.connect('interactive',false),'ce:integrations:brainstem:NotAuthenticated');
api = ce.integrations.brainstem.connect('token','secret','interactive',false);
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
plan = ce.integrations.brainstem.planSync(session,'api',api,'direction','push','timeZone','UTC');
result = ce.integrations.brainstem.applyPlan(session,plan,'api',api);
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
