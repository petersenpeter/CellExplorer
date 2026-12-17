function items = compareDocuments(local,remote,base,direction,resolve)
%COMPAREDOCUMENTS Field-level comparison with a three-way decision per field.
% Pure. base holds, per key, the local and the remote value at the last
% synchronization. Both are kept because the server may store a value differently
% from what was sent (sanitized text, rounded times); a difference that existed
% and was accepted at the last synchronization is not a change.
%
%   state    same | localChanged | remoteChanged | conflict | localOnly | remoteOnly | remoteDeleted
%   action   push | pull | skip | none
%   owner    both | local | remote
% Ownership limits the actions. The session file owns what the data files say
% (owner 'local': recording details, the times of a paired epoch): such a value is
% sent, never replaced from BrainSTEM. BrainSTEM owns the animal and the session's
% projects (owner 'remote'): they are copied to the session and sent only to
% create an animal or a session that BrainSTEM does not have. Each item says
% which action its owner rules out (forbidden: 'pull', 'push' or '') and why
% (rule). Where the two sides differ at the first comparison, the owner's value
% is proposed. Data storages belong to both: sending adds links and never
% removes one, so at the first comparison the list that holds all of the other
% is proposed.
% Empty values are never copied over known ones, and nothing is ever deleted.
fields = { ...
    'session.description','Session notes','both'; 'session.date_time','Session date and time','both'; ...
    'session.projects','Projects','remote'; 'session.datastorage','Data storages (repositories)','both'; ...
    'subject.sex','Animal sex','remote'; 'subject.species','Animal species','remote'; ...
    'subject.strain','Animal strain','remote'; 'subject.genetic_line','Animal genetic line','remote'; ...
    'subject.birth_date','Animal birth date','remote'; ...
    'ephys.fileName','Recording file name','local'; 'ephys.format','Recording file format','local'; ...
    'ephys.type','Recording data type','local'; 'ephys.nChannels','Number of channels','local'; ...
    'ephys.nSamples','Number of samples','local'; 'ephys.sr','Sampling rate (Hz)','local'; ...
    'ephys.lsb',['Least significant bit (',char(181),'V)'],'local'; ...
    'ephys.electrodeGroups','Electrode groups','local'; 'ephys.channelTags','Channel tags','both'};
items = struct('key',{},'label',{},'local',{},'remote',{},'state',{},'action',{},'note',{},'epochIndex',{},'epochId',{},'owner',{},'forbidden',{},'rule',{});
for row = 1:size(fields,1)
    path = strsplit(fields{row,1},'.');
    items(end+1) = item(fields{row,1},fields{row,2},local.(path{1}).(path{2}),remote.(path{1}).(path{2}),0,''); %#ok<AGROW>
    items(end).owner = fields{row,3};
end
animalExists = ~isempty(remote.subject.name); sessionExists = ~isempty(remote.session.name);
rules = struct('local','The session file holds what the data files say. This value is sent to BrainSTEM, never replaced from it.', ...
    'subject','BrainSTEM holds the animal record. An existing animal is not changed from CellExplorer.', ...
    'session','Projects are managed in BrainSTEM. They are copied to the session, and set from it only when the session is created.');

% Epochs: stored id first; otherwise a name that is unique among the unlinked epochs
% on both sides. Counts and positions never establish identity.
remoteUsed = false(1,numel(remote.epochs)); localUsed = false(1,numel(local.epochs));
for index = 1:numel(local.epochs)
    if isempty(local.epochs(index).id), continue; end
    localUsed(index) = true;
    match = find(strcmp({remote.epochs.id},local.epochs(index).id),1);
    if isempty(match)
        items(end+1) = item(['epoch:',local.epochs(index).id],epochLabel(local.epochs(index)), ...
            epochValue(local.epochs(index)),[],local.epochs(index).index,local.epochs(index).id); %#ok<AGROW>
        items(end).state = 'remoteDeleted';
    else
        remoteUsed(match) = true;
        items(end+1) = item(['epoch:',remote.epochs(match).id],epochLabel(local.epochs(index)), ...
            epochValue(local.epochs(index)),epochValue(remote.epochs(match)),local.epochs(index).index,remote.epochs(match).id); %#ok<AGROW>
    end
end
localNames = {local.epochs(~localUsed).name}; remoteNames = {remote.epochs(~remoteUsed).name};
for index = find(~localUsed)
    name = local.epochs(index).name;
    match = find(~remoteUsed & strcmp({remote.epochs.name},name));
    if sum(strcmp(localNames,name)) == 1 && sum(strcmp(remoteNames,name)) == 1 && numel(match) == 1
        remoteUsed(match) = true;
        items(end+1) = item(['epoch:',remote.epochs(match).id],epochLabel(local.epochs(index)), ...
            epochValue(local.epochs(index)),epochValue(remote.epochs(match)),local.epochs(index).index,remote.epochs(match).id); %#ok<AGROW>
    else
        items(end+1) = item(sprintf('epoch:local:%d',local.epochs(index).index),epochLabel(local.epochs(index)), ...
            epochValue(local.epochs(index)),[],local.epochs(index).index,''); %#ok<AGROW>
    end
end
for index = find(~remoteUsed)
    items(end+1) = item(['epoch:',remote.epochs(index).id],epochLabel(remote.epochs(index)), ...
        [],epochValue(remote.epochs(index)),0,remote.epochs(index).id); %#ok<AGROW>
end

for index = 1:numel(items)
    if strcmp(items(index).state,'remoteDeleted')
        items(index).action = 'skip';
        items(index).note = 'No longer in BrainSTEM. It is not created again or removed here.';
        continue
    end
    entry = items(index);
    if strncmp(entry.key,'epoch:',6) && ~isempty(entry.local) && ~isempty(entry.remote) ...
            && ~(sameValue(entry.local.start,entry.remote.start) && sameValue(entry.local.stop,entry.remote.stop))
        items(index).owner = 'local';   % epoch times are measured from the recording
    end
    if strcmp(items(index).owner,'local')
        items(index).forbidden = 'pull'; items(index).rule = rules.local;
    elseif strcmp(items(index).owner,'remote') && strncmp(entry.key,'subject.',8) && animalExists
        items(index).forbidden = 'push'; items(index).rule = rules.subject;
    elseif strcmp(items(index).owner,'remote') && strncmp(entry.key,'session.',8) && sessionExists
        items(index).forbidden = 'push'; items(index).rule = rules.session;
    end
    % What is proposed where the sides differ and nothing says which is newer
    first = {'',''};
    if strcmp(items(index).owner,'local')
        first = {'push','Different values. The session file holds what the data files say, so its value is proposed.'};
    elseif strcmp(items(index).owner,'remote')
        first = {'pull','Different values. BrainSTEM holds this record, so its value is proposed.'};
    elseif strcmp(entry.key,'session.datastorage') && all(ismember(entry.remote,entry.local))
        first = {'push','The session file names every data storage BrainSTEM links, and more. Adding the missing links is proposed.'};
    elseif strcmp(entry.key,'session.datastorage') && all(ismember(entry.local,entry.remote))
        first = {'pull','BrainSTEM links every data storage the session file names, and more. Its list is proposed.'};
    end
    previous = base(strcmp({base.key},entry.key));
    [items(index).state,items(index).action,items(index).note] = ...
        decide(entry.local,entry.remote,previous,direction,resolve,items(index),first);
end
end

function entry = item(key,label,localValue,remoteValue,epochIndex,epochId)
entry = struct('key',key,'label',label,'local',{localValue},'remote',{remoteValue}, ...
    'state','','action','none','note','','epochIndex',epochIndex,'epochId',epochId,'owner','both','forbidden','','rule','');
end

function value = epochValue(epoch)
value = struct('name',epoch.name,'start',epoch.start,'stop',epoch.stop);
end

function label = epochLabel(epoch)
label = sprintf('Epoch "%s"',epoch.name);
end

function [state,action,note] = decide(localValue,remoteValue,previous,direction,resolve,entry,first)
note = '';
if sameValue(localValue,remoteValue), state = 'same'; action = 'none'; return; end
if isempty(previous)
    if isempty(localValue), state = 'remoteOnly';
    elseif isempty(remoteValue), state = 'localOnly';
    else, state = 'conflict'; note = 'Different values and no earlier synchronization to tell which is newer.';
    end
else
    localChanged = ~sameValue(localValue,previous(1).local);
    remoteChanged = ~sameValue(remoteValue,previous(1).remote);
    if localChanged && remoteChanged, state = 'conflict'; note = 'Changed on both sides since the last synchronization.';
    elseif localChanged, state = 'localChanged';
    elseif remoteChanged, state = 'remoteChanged';
    else, state = 'same'; action = 'none'; return % stored differently by BrainSTEM, as accepted before
    end
end
switch state
    case {'remoteOnly','remoteChanged'}, wanted = 'pull';
    case {'localOnly','localChanged'}, wanted = 'push';
    otherwise
        wanted = 'skip';
        if isempty(previous) && ~isempty(first{1}), wanted = first{1}; note = first{2}; end
        if strcmp(direction,'pull') || (strcmp(direction,'both') && strcmp(resolve,'remote')), wanted = 'pull'; end
        if strcmp(direction,'push') || (strcmp(direction,'both') && strcmp(resolve,'local')), wanted = 'push'; end
end
action = wanted;
if (strcmp(direction,'pull') && strcmp(wanted,'push')) || (strcmp(direction,'push') && strcmp(wanted,'pull'))
    action = 'skip';
end
if ~isempty(entry.forbidden) && strcmp(action,entry.forbidden)
    action = 'skip'; note = entry.rule;
end
if strcmp(action,'pull') && isempty(remoteValue)
    action = 'skip'; note = 'Cleared in BrainSTEM. Known values are not erased here.';
elseif strcmp(action,'push') && isempty(localValue)
    action = 'skip'; note = 'Cleared in the session file. Known values are not erased in BrainSTEM.';
end
end
