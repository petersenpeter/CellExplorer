function items = compareDocuments(local,remote,base,direction,resolve)
%COMPAREDOCUMENTS Field-level comparison with a three-way decision per field.
% Pure. base holds, per key, the local and the remote value at the last
% synchronization. Both are kept because the server may store a value differently
% from what was sent (sanitized text, rounded times); a difference that existed
% and was accepted at the last synchronization is not a change.
%
%   state    same | localChanged | remoteChanged | conflict | localOnly | remoteOnly | remoteDeleted
%   action   push | pull | merge | skip | none
%   owner    both | local | remote
%   merged   for a list both sides hold and may edit (data storages, channel tags),
%            where the lists differ: the list with everything from both sides. For
%            the session notes, where both sides hold different text: the text with
%            every line of both (ce.brainstem.textDifference). Such an item can be
%            merged; nothing is removed by a merge. Empty otherwise.
%   effects  for those items, what each action would add, replace or remove, in words
% Ownership limits the actions. The session file owns what the data files say
% (owner 'local': recording details, the times of a paired epoch): such a value is
% sent, never replaced from BrainSTEM. BrainSTEM owns the animal and the session's
% projects (owner 'remote'): they are taken from BrainSTEM and sent only to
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
    'ephys.electrodeGroups','Electrode groups','local'; 'ephys.channelTags','Channel tags','both'; ...
    'ephys.channelNumbering','Channel numbers in BrainSTEM','local'; ...
    'ephys.nUnits','Number of units','local'};
items = struct('key',{},'label',{},'local',{},'remote',{},'state',{},'action',{},'note',{},'epochIndex',{},'epochId',{},'owner',{},'forbidden',{},'rule',{},'merged',{},'effects',{});
for row = 1:size(fields,1)
    path = strsplit(fields{row,1},'.');
    items(end+1) = item(fields{row,1},fields{row,2},local.(path{1}).(path{2}),remote.(path{1}).(path{2}),0,''); %#ok<AGROW>
    items(end).owner = fields{row,3};
    if any(strcmp(fields{row,1},{'session.datastorage','ephys.channelTags','session.description'}))
        [items(end).merged,items(end).effects] = combine(fields{row,1},items(end).local,items(end).remote);
    end
end
animalExists = ~isempty(remote.subject.name); sessionExists = ~isempty(remote.session.name);
rules = struct('local','The session file holds what the data files say. This value is sent to BrainSTEM, never replaced from it.', ...
    'subject','BrainSTEM holds the animal record. An existing animal is not changed from CellExplorer.', ...
    'session','Projects are managed in BrainSTEM. They are taken from BrainSTEM, and set from the session file only when the session is created.');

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
    if strcmp(entry.key,'ephys.channelNumbering') && ~strcmp(items(index).state,'same')
        % One finding in place of a difference in every list (see ephysFromDetails).
        % It is settled by sending, whatever was synchronized before.
        items(index).note = ['BrainSTEM counts channels from 0, and this recording holds them counted from 1 there. ', ...
            'They are read as they are, so its lists are not shown as different. Sending corrects the numbers in BrainSTEM.'];
        items(index).action = 'push';
        if strcmp(direction,'pull'), items(index).action = 'skip'; end
    end
end
end

function entry = item(key,label,localValue,remoteValue,epochIndex,epochId)
entry = struct('key',key,'label',label,'local',{localValue},'remote',{remoteValue}, ...
    'state','','action','none','note','','epochIndex',epochIndex,'epochId',epochId,'owner','both','forbidden','','rule','', ...
    'merged',[],'effects',struct('push','','pull','','merge',''));
end

function [merged,effects] = combine(key,localValue,remoteValue)
% The list with everything from both sides, and what each action would do, for a
% list field whose two sides differ. A merge only adds: nothing is removed.
merged = []; effects = struct('push','','pull','','merge','');
if isempty(localValue) || isempty(remoteValue) || sameValue(localValue,remoteValue), return; end
switch key
    case 'session.datastorage'
        onlyLocal = setdiff(localValue,remoteValue,'stable'); onlyRemote = setdiff(remoteValue,localValue,'stable');
        merged = [reshape(localValue,1,[]),reshape(onlyRemote,1,[])];
        effects.push = 'Sending adds links in BrainSTEM for the session file''s data storages that BrainSTEM has under that name. No link is removed.';
        effects.pull = ['Getting replaces the session file''s list with BrainSTEM''s.',removed(onlyLocal,'the session file')];
        effects.merge = ['Merging keeps every data storage of both sides.',gained(onlyRemote,'The session file gains'), ...
            gained(onlyLocal,'BrainSTEM gains links, where it has a data storage of that name, for'),' Nothing is removed.'];
    case 'session.description'
        difference = ce.brainstem.textDifference(localValue,remoteValue);
        if difference.same, return; end
        merged = difference.merged;
        effects.push = 'Sending replaces the notes in BrainSTEM with the session file''s.';
        effects.pull = 'Getting replaces the notes in the session file with BrainSTEM''s.';
        effects.merge = ['Merging keeps every line of both: lines only one side has are added to the other, and where a line ', ...
            'differs both versions are kept. Nothing is removed. The merged text can be edited before it is applied.'];
    case 'ephys.channelTags'
        localNames = {localValue.tag}; remoteNames = {remoteValue.tag};
        names = union(localNames,remoteNames); differing = {};
        merged = struct('tag',{},'channels',{},'groups',{});
        for index = 1:numel(names)
            mine = localValue(strcmp(localNames,names{index})); theirs = remoteValue(strcmp(remoteNames,names{index}));
            if isempty(mine), merged(end+1) = theirs(1); %#ok<AGROW>
            elseif isempty(theirs), merged(end+1) = mine(1); %#ok<AGROW>
            else
                merged(end+1) = struct('tag',names{index},'channels',reshape(union(mine(1).channels,theirs(1).channels),1,[]), ...
                    'groups',reshape(union(mine(1).groups,theirs(1).groups),1,[])); %#ok<AGROW>
                if ~sameValue(mine(1).channels,theirs(1).channels) || ~sameValue(mine(1).groups,theirs(1).groups)
                    differing{end+1} = names{index}; %#ok<AGROW>
                end
            end
        end
        onlyLocal = setdiff(localNames,remoteNames,'stable'); onlyRemote = setdiff(remoteNames,localNames,'stable');
        effects.push = ['Sending replaces BrainSTEM''s channel tags with the session file''s.',removed(onlyRemote,'BrainSTEM'), ...
            gained(differing,'Replaced in BrainSTEM')];
        effects.pull = ['Getting adds BrainSTEM''s channel tags to the session file, which keeps its other tags.', ...
            gained(onlyRemote,'The session file gains'),gained(differing,'Replaced in the session file')];
        effects.merge = ['Merging keeps every channel tag of both sides.',gained(onlyRemote,'The session file gains'), ...
            gained(onlyLocal,'BrainSTEM gains'),gained(differing,'Given the channels of both sides'),' Nothing is removed.'];
end
end

function text = gained(names,lead)
text = ''; if ~isempty(names), text = sprintf(' %s: %s.',lead,strjoin(names,', ')); end
end

function text = removed(names,side)
text = ''; if ~isempty(names), text = sprintf(' Removed from %s: %s.',side,strjoin(names,', ')); end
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
        % Two lists that each hold entries the other lacks: merging loses nothing. It
        % is proposed at the first comparison, and for later conflicts when asked for.
        % Notes are merged only on request: merged text is worth reading first.
        lists = ~strcmp(entry.key,'session.description');
        if strcmp(direction,'both') && ~isempty(entry.merged) && ((isempty(previous) && isempty(first{1}) && lists) || strcmp(resolve,'merge'))
            wanted = 'merge'; note = 'Each side holds entries the other lacks, so merging is proposed.';
        end
        if strcmp(direction,'pull') || (strcmp(direction,'both') && strcmp(resolve,'remote')), wanted = 'pull'; end
        if strcmp(direction,'push') || (strcmp(direction,'both') && strcmp(resolve,'local')), wanted = 'push'; end
end
% BrainSTEM owns the record and it cannot be changed from here: the only way to
% settle a difference is to take BrainSTEM's value, so that is proposed instead of
% a row that can only be skipped. Skipping stays possible in the review.
if strcmp(entry.owner,'remote') && strcmp(entry.forbidden,'push') && ~isempty(remoteValue) ...
        && any(strcmp(wanted,{'push','skip'})) && ~(strcmp(state,'conflict') && strcmp(resolve,'local'))
    wanted = 'pull'; note = [entry.rule,' BrainSTEM''s value is proposed; to keep the session file''s value, skip this row and change the record in BrainSTEM.'];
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
