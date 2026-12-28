function result = applyPlan(session,plan,varargin)
%APPLYPLAN Carry out a reviewed synchronization plan.
%
%   result = ce.brainstem.applyPlan(session,plan,'api',api)
%
% Order: (1) build and validate the session candidate from the pulled values,
% (2) refuse to send anything while plan.missing is not empty, (3) create and
% update BrainSTEM records, parents first, each write confirmed by the server's
% copy, (4) read BrainSTEM again and record the identities and the values both
% sides now hold. The session file is not written here: result.session is a
% candidate for the caller's own save path.
%
%   result.session   candidate with pulled values and session.general.brainstem
%   result.changed   true when the candidate differs from the input session
%   result.written   descriptions of the BrainSTEM writes, in order
%   result.items     plan items with an 'outcome' text each
%   result.url       address of the session in BrainSTEM
%
% Nothing is deleted or cleared on either side. An existing animal and the
% projects of an existing session are never changed, values the session file owns
% are never replaced from BrainSTEM, and data storage links are only added; a
% plan edited to do otherwise is refused. A merged list (data storages, channel
% tags) is given to both sides and removes nothing. If a BrainSTEM write fails, the
% error (ce:brainstem:PartialWrite) lists the writes already made;
% the session struct is returned only on success.
p = inputParser;
addParameter(p,'api',[],@(x) isempty(x) || isstruct(x));
% false when the plan is carried out unattended: what waits for a review is then
% the caller's to note (see reviewNote). After a review it is read from the plan.
addParameter(p,'reviewed',true,@(x) islogical(x) && isscalar(x));
parse(p,varargin{:});
api = p.Results.api;
if isempty(api), api = ce.brainstem.connect('url',plan.url); end
if ~strcmp(api.url,plan.url)
    error('ce:brainstem:ServerMismatch','The plan was made for %s, not %s.',plan.url,api.url);
end
items = plan.items; actions = {items.action};
if ~all(ismember(actions,{'push','pull','merge','skip','none'}))
    error('ce:brainstem:InvalidPlan','Plan actions must be push, pull, merge, skip or none.');
end
for index = find(strcmp(actions,'merge') & cellfun(@isempty,{items.merged}))
    error('ce:brainstem:InvalidPlan',['"%s" cannot be merged. Only lists that both sides hold and that differ ', ...
        '(data storages, channel tags) can be.'],items(index).label);
end
for index = find(strcmp(actions,'pull') & cellfun(@isempty,{items.remote}))
    error('ce:brainstem:InvalidPlan','"%s" has no BrainSTEM value to get.',items(index).label);
end
for index = find(strcmp(actions,'push') & cellfun(@isempty,{items.local}))
    error('ce:brainstem:InvalidPlan','"%s" has no session value to send.',items(index).label);
end
for index = find(strcmp(actions,'pull') & strcmp({items.owner},'local'))
    error('ce:brainstem:InvalidPlan','"%s": the session file holds this value. It is sent to BrainSTEM, never replaced from it.',items(index).label);
end
for index = find(~cellfun(@isempty,{items.forbidden}) & strcmp(actions,{items.forbidden}))
    error('ce:brainstem:InvalidPlan','"%s": %s',items(index).label,items(index).rule);
end
[missing,~,use] = planRequirements(plan);
if ~isempty(missing)
    error('ce:brainstem:PlanIncomplete','Nothing was sent. Still needed:\n- %s',strjoin({missing.message},[newline,'- ']));
end

[candidate,notes] = sessionWithPulls(session,items);
if any(ismember(actions,{'pull','merge'}))
    report = ce.brainstem.validateSession(candidate);
    if ~report.valid
        messages = arrayfun(@(entry) [entry.path,': ',entry.message],report.errors,'UniformOutput',false);
        error('ce:brainstem:InvalidCandidate', ...
            'Nothing was sent or changed: the BrainSTEM values do not make a valid session.\n%s',strjoin(messages,newline));
    end
end

written = {}; unsent = {}; remote = plan.remote; link = plan.link;
% A merge is carried out on both sides: the session takes the merged list, and
% BrainSTEM is sent it.
pushed = items(ismember(actions,{'push','merge'})); pushedKeys = {pushed.key};
executed = {items(ismember(actions,{'pull','merge'})).key};
localDoc = plan.local;
for index = find(strcmp(actions,'merge') & strcmp({items.key},'ephys.channelTags'))
    localDoc.ephys.channelTags = items(index).merged;
end
for index = find(strcmp(actions,'merge') & strcmp({items.key},'session.description'))
    localDoc.session.description = items(index).merged;
end
try
    % Animal: created when BrainSTEM has none; an existing one is never changed.
    subjectData = struct;
    for index = find(strncmp(pushedKeys,'subject.',8))
        value = pushed(index).local;
        switch pushed(index).key
            case 'subject.sex', subjectData.sex = value(1);
            case 'subject.species', subjectData.species = remote.speciesId;
            case 'subject.strain', subjectData.strain = remote.strainId;
            case 'subject.genetic_line', subjectData.genetic_line = value;
            case 'subject.birth_date', subjectData.birth_date = value;
        end
    end
    if use.createSubject
        subjectData.name = plan.local.subject.name;
        subjectData.projects = use.projects;
        subjectData.species = remote.speciesId;
        if ~isfield(subjectData,'sex'), subjectData.sex = 'U'; end
        subjectData.status = 'unknown';
        remote.subject = writeRecord(api,'subject',subjectData);
        written{end+1} = sprintf('Created animal "%s"',plan.local.subject.name);
    end

    % Session
    sessionData = struct;
    if any(strcmp(pushedKeys,'session.description')), sessionData.description = richText(localDoc.session.description); end
    if any(strcmp(pushedKeys,'session.date_time'))
        sessionData.date_time = isoFromWallClock(plan.local.session.date_time,plan.options.timeZone);
    end
    if use.createSession
        sessionData.name = plan.local.session.name;
        sessionData.status = 'performed';
        sessionData.session_type = 'subject';
        sessionData.projects = use.projects;
        sessionData.subjects = {remote.subject.id};
        sessionData.name_used_in_storage = plan.local.session.name;
        if any(strcmp(pushedKeys,'session.datastorage')) && ~isempty(remote.storageIds)
            sessionData.datastorage = remote.storageIds;
        end
        remote.session = writeRecord(api,'session',sessionData);
        written{end+1} = sprintf('Created session "%s"',plan.local.session.name);
    elseif ~isempty(fieldnames(sessionData))
        sessionData.id = remote.session.id;
        writeRecord(api,'session',sessionData);
        written{end+1} = sprintf('Updated session "%s" (%s)',textValue(remote.session,'name'),strjoin(setdiff(fieldnames(sessionData),{'id'}),', '));
    end
    % Data storages of an existing session: one link record each, placed after the
    % ones it has. The session's list is not sent, so no link can be dropped.
    if ~use.createSession && any(strcmp(pushedKeys,'session.datastorage'))
        for index = 1:numel(remote.storageIds)
            writeRecord(api,'sessiondatastorage',struct('session',remote.session.id, ...
                'datastorage',remote.storageIds{index},'order',numel(remote.sessionStorages)+index-1));
            written{end+1} = sprintf('Linked data storage "%s"',remote.storageNames{index}); %#ok<AGROW>
        end
    end

    % Recording. 'details' is replaced as a whole, so it is rebuilt from every
    % value BrainSTEM holds, with the pushed fields taken from the session file.
    ephysKeys = pushedKeys(strncmp(pushedKeys,'ephys.',6));
    detailKeys = ephysKeys(~strcmp(ephysKeys,'ephys.nUnits'));
    if ~isempty(ephysKeys)
        ephys = plan.remoteDoc.ephys;
        for index = 1:numel(detailKeys)
            name = detailKeys{index}(7:end); ephys.(name) = localDoc.ephys.(name);
        end
        if use.createAcquisition
            for index = 1:numel(use.newInterfaces)
                entry = use.newInterfaces(index);
                data = struct('name',entry.name,'type',entry.type,'persistence',use.persistence, ...
                    'subject',remote.subject.id,'target_type','subject');
                if ~isempty(fieldnames(entry.details)), data.details = entry.details; end
                if ~isempty(entry.designId)
                    % What the probe is made of: the catalog design, saved with the record.
                    data.material_collection = struct('items',{{struct('type',entry.type,'consumable',entry.designId)}});
                end
                created = writeRecord(api,'experimentalinterface',data);
                use.interfaces{end+1} = created.id;
                written{end+1} = sprintf('Created %s interface "%s"',entry.type,entry.name); %#ok<AGROW>
            end
            acquisition = struct('session',remote.session.id,'type','ExtracellularEphys');
            acquisition.interfaces = use.interfaces;
            acquisition.details = ephysDetails(ephys);
            remote.acquisition = writeRecord(api,'dataacquisition',acquisition);
            written{end+1} = 'Created extracellular electrophysiology recording';
        elseif ~isempty(detailKeys)
            writeRecord(api,'dataacquisition',struct('id',remote.acquisition.id,'details',ephysDetails(ephys)));
            written{end+1} = sprintf('Updated extracellular electrophysiology recording (%s)',strjoin(cellfun(@(key) key(7:end),detailKeys,'UniformOutput',false),', '));
            if strcmp(plan.remoteDoc.ephys.channelNumbering,'Counted from 1')
                % 'details' is written as a whole, so every list is counted from 0 now
                written{end+1} = 'The channel numbers of the recording in BrainSTEM are counted from 0 now';
            end
        end
        % Number of units: the BrainSTEM standard field nUnits of the recording.
        % planSync has checked that a project of the session uses the field. The
        % value read back is what counts: a write that stored nothing is reported.
        if any(strcmp(ephysKeys,'ephys.nUnits'))
            stored = writeRecord(api,'dataacquisition',struct('id',remote.acquisition.id, ...
                'extra_fields',struct('nUnits',plan.local.ephys.nUnits)));
            if isfield(stored,'extra_fields') && isequal(numberValue(stored.extra_fields,'nUnits'),plan.local.ephys.nUnits)
                written{end+1} = sprintf('Set the number of units of the recording (%d)',plan.local.ephys.nUnits);
            else
                unsent{end+1} = 'ephys.nUnits';
                notes{end+1} = 'The number of units was not sent: BrainSTEM accepted the request and did not store the value.';
            end
        end
    end

    % Epochs
    for index = find(strncmp(pushedKeys,'epoch:',6))
        entry = pushed(index); value = entry.local;
        data = struct('name',value.name);
        if ~isempty(value.start), data.start = durationText(value.start); end
        if ~isempty(value.stop), data.end = durationText(value.stop); end
        if isempty(entry.epochId)
            % BrainSTEM counts the place of an epoch in its session from 0, as it does
            % for the data storages above; the session struct counts from 1.
            data.session = remote.session.id; data.order = entry.epochIndex-1;
            created = writeRecord(api,'epoch',data);
            candidate.epochs{entry.epochIndex}.brainstemID = created.id;
            executed{end+1} = ['epoch:',created.id]; %#ok<AGROW>
            written{end+1} = sprintf('Created epoch "%s"',value.name); %#ok<AGROW>
        else
            data.id = entry.epochId;
            writeRecord(api,'epoch',data);
            written{end+1} = sprintf('Updated epoch "%s"',value.name); %#ok<AGROW>
        end
    end
catch exception
    if isempty(written), rethrow(exception); end
    error('ce:brainstem:PartialWrite', ...
        ['A BrainSTEM write failed: %s\nAlready written, and not undone:\n- %s\n', ...
        'The session file was not changed. Synchronizing again finds these records by name.'], ...
        exception.message,strjoin(written,[newline,'- ']));
end
% Sending data storages only adds links, so it settles the field only when both
% sides then hold the same names; otherwise the difference stays visible.
executed = [executed,pushedKeys(~strncmp(pushedKeys,'epoch:local:',12) & ~strcmp(pushedKeys,'session.datastorage') ...
    & ~ismember(pushedKeys,unsent))];

result = struct('session',session,'changed',false,'written',{written},'items',items,'url','','notes',{[plan.notes,notes]});
[result.items.outcome] = deal('');
linked = ~isempty(remote.session);
if linked
    % Read back what BrainSTEM now holds; it is the base for the next comparison.
    % The animal's id stays while the animal only cannot be read with this login.
    link.session = remote.session.id; link.dataAcquisition = '';
    if ~isempty(remote.subject), link.subject = remote.subject.id;
    elseif ~any(strcmp(remote.unreadable,'subject.')), link.subject = '';
    end
    if ~isempty(remote.acquisition), link.dataAcquisition = remote.acquisition.id; end
    localNow = ce.brainstem.localDocument(candidate);
    localNow.ephys.nUnits = plan.local.ephys.nUnits;
    options = plan.options; options.sessionId = '';
    remoteNow = readRemote(api,localNow,link,options,{});
    after = compareDocuments(localNow,remoteDocument(remoteNow,options.timeZone,localNow),link.base,'both','skip');
    base = struct('key',{},'local',{},'remote',{});
    for index = 1:numel(after)
        entry = after(index);
        if sameValue(entry.local,entry.remote) || any(strcmp(entry.key,executed))
            base(end+1) = struct('key',entry.key,'local',{entry.local},'remote',{entry.remote}); %#ok<AGROW>
        else
            kept = link.base(strcmp({link.base.key},entry.key));
            if ~isempty(kept), base(end+1) = kept(1); end %#ok<AGROW>
        end
    end
    % The link block of session.general.brainstem. Fields other tools keep there
    % stay, unless the block belonged to another server.
    [previous,previousServer] = storedLink(session);
    stored = struct;
    if strcmp(previousServer,plan.url), stored = previous; end
    stored.server = plan.url;
    stored.session_id = link.session;
    stored.subject_id = link.subject;
    stored.project_ids = {};
    if isfield(remoteNow.session,'projects'), stored.project_ids = idList(remoteNow.session.projects); end
    stored.data_acquisition_id = link.dataAcquisition;
    stored.url = [plan.url,'private/stem/session/',link.session,'/'];
    % When BrainSTEM last changed the session, its animal, its recording or an
    % epoch: what ce.brainstem.remoteStatus compares with later.
    stored.updated_at = latestUpdate([{remoteNow.session,remoteNow.subject,remoteNow.acquisition},reshape(remoteNow.epochs,1,[])]);
    % The time zone the session's date and time were read in. Later comparisons use
    % it, on whatever computer, so the same instant gives the same date and time.
    stored.time_zone = plan.options.timeZone;
    if strcmp(stored.time_zone,'local'), stored.time_zone = char(datetime('now','TimeZone','local').TimeZone); end
    stored.fetched = ''; stored.base = base;
    % What the review left as it is still differs, and the link says so.
    if p.Results.reviewed
        if isfield(stored,'needs_review'), stored = rmfield(stored,'needs_review'); end
        [here,there] = reviewWaiting(items);
        if ~isempty(here) || ~isempty(there), stored.needs_review = struct('session',{here},'brainstem',{there}); end
    end
    previous.fetched = '';
    if ~isequaln(previous,stored) || ~isequaln(withoutLink(candidate),withoutLink(session))
        stored.fetched = char(datetime('now','Format','yyyy-MM-dd''T''HH:mm:ss'));
        candidate.general.brainstem = stored;
        result.session = candidate; result.changed = true;
    end
    result.url = ce.brainstem.sessionUrl(result.session);
    for index = 1:numel(result.items)
        key = result.items(index).key;
        switch result.items(index).action
            case 'pull', result.items(index).outcome = 'Session updated from BrainSTEM';
            case 'merge', result.items(index).outcome = 'Merged: both sides hold everything';
            case 'push'
                current = after(strcmp({after.key},key));
                if any(strcmp(key,unsent)), result.items(index).outcome = 'Not sent (see the notes)';
                elseif strncmp(key,'epoch:local:',12), result.items(index).outcome = 'Created in BrainSTEM';
                elseif ~isempty(current) && ~sameValue(current(1).local,current(1).remote)
                    result.items(index).outcome = 'BrainSTEM updated; it stores the value differently';
                else, result.items(index).outcome = 'BrainSTEM updated';
                end
            case 'skip', result.items(index).outcome = 'Left as it is';
        end
    end
end
end

function html = richText(text)
% Plain notes as the minimal rich text BrainSTEM stores; htmlText is its inverse.
text = strrep(strrep(strrep(text,'&','&amp;'),'<','&lt;'),'>','&gt;');
html = ['<p>',strrep(text,newline,'<br>'),'</p>'];
end

function session = withoutLink(session)
if isfield(session.general,'brainstem'), session.general = rmfield(session.general,'brainstem'); end
end
