function remote = readRemote(api,local,link,options,projectNames)
%READREMOTE Read the BrainSTEM records that correspond to one session. No writes.
% Identity comes from stored ids first. An unlinked session is looked up by the
% session's name as BrainSTEM's name in data storage, then as its name; an unlinked
% animal by its name. Several candidates are an error or a recorded ambiguity,
% never a guess.
% A session lists the ids of all its projects, data storages and animals, also of
% the ones this login may not read. Such a record is left out with a note, and
% remote.unreadable names what is then known only in part ('session.projects',
% 'session.datastorage', 'subject.'): planSync does not compare those fields.
remote = struct('session',[],'subject',[],'species',{{}},'strain',{{}},'speciesId','','strainId','', ...
    'acquisition',[],'acquisitionCount',0,'epochs',{{}},'interfaces',{{}},'interfaceDesigns',{{}},'projects',{{}}, ...
    'projectChoices',{{}},'notes',{{}},'sessionProjects',{{}},'sessionStorages',{{}},'storageIds',{{}},'storageNames',{{}}, ...
    'unitsProblem','','unreadable',{{}});

if ~isempty(options.sessionId)
    remote.session = getRecord(api,'session',options.sessionId);
elseif ~isempty(link.session)
    remote.session = getRecord(api,'session',link.session);
else
    % Lists hide planned sessions unless a status filter is sent. The BrainSTEM
    % name may differ from the folder name, which is then its name in data storage.
    status = {'status.in','planned','status.in','performed','status.in','cancelled'};
    found = [listRecords(api,'session',[{'name_used_in_storage',local.session.name},status]), ...
        listRecords(api,'session',[{'name',local.session.name},status])];
    [~,first] = unique(cellfun(@(record) record.id,found,'UniformOutput',false),'stable');
    found = found(first);
    if numel(found) > 1
        % The windows let the user choose (ce.brainstem.sessionCandidates).
        lines = cellfun(@(record) sprintf('  %s  "%s"',record.id,textValue(record,'name')),found,'UniformOutput',false);
        error('ce:brainstem:AmbiguousSession', ...
            '%d BrainSTEM sessions have the name or storage name "%s". Pass ''sessionId'' to choose one:\n%s', ...
            numel(found),local.session.name,strjoin(lines,newline));
    elseif numel(found) == 1
        remote.session = found{1};
        if ~strcmp(textValue(found{1},'name'),local.session.name)
            remote.notes{end+1} = sprintf(['Found by its name in data storage. The session is named "%s" in BrainSTEM; ', ...
                'names are not synchronized.'],textValue(found{1},'name'));
        end
    end
end

% Projects and data storages of the session, by name.
if ~isempty(remote.session)
    [names,hidden] = relatedNames(api,'project',remote.session,'projects');
    remote.sessionProjects = sort(names);
    if hidden > 0
        remote.unreadable{end+1} = 'session.projects';
        remote.notes{end+1} = sprintf(['The BrainSTEM session belongs to %d project(s) that you cannot read, so its ', ...
            'projects are not compared.'],hidden);
    end
    [remote.sessionStorages,hidden] = relatedNames(api,'datastorage',remote.session,'datastorage');
    if hidden > 0
        remote.unreadable{end+1} = 'session.datastorage';
        remote.notes{end+1} = sprintf(['The BrainSTEM session links %d data storage(s) that you cannot read, so its ', ...
            'data storages are not compared.'],hidden);
    end
end
% Data storages the session file names and the session does not link yet, found
% by exact name. A data storage is never created from here.
unlinked = setdiff(local.session.datastorage,remote.sessionStorages,'stable');
known = '';
for index = 1:numel(unlinked)
    found = listRecords(api,'datastorage',{'name',unlinked{index}});
    if numel(found) == 1
        remote.storageIds{end+1} = found{1}.id; remote.storageNames{end+1} = unlinked{index};
    else
        % The names BrainSTEM does have, so that the session's can be corrected.
        if isempty(known), known = storageNames(api); end
        remote.notes{end+1} = sprintf(['BrainSTEM has no data storage named "%s" that you can read, so it is not ', ...
            'linked. Data storages are created in BrainSTEM. %s'],unlinked{index},known);
    end
end

subjectIds = {};
if ~isempty(remote.session) && isfield(remote.session,'subjects'), subjectIds = idList(remote.session.subjects); end
subjects = cellfun(@(id) readable(api,'subject',id),subjectIds,'UniformOutput',false);
hidden = cellfun(@isempty,subjects);
subjects = subjects(~hidden); readableIds = subjectIds(~hidden);
if ~isempty(subjectIds) && isempty(subjects)
    % The session has an animal, and it is not this login's to read: it is not
    % looked up by name, compared or created.
    remote.unreadable{end+1} = 'subject.';
    remote.notes{end+1} = 'The animal of the BrainSTEM session cannot be read with your login, so it is not compared.';
elseif ~isempty(subjects)
    names = cellfun(@(record) textValue(record,'name'),subjects,'UniformOutput',false);
    pick = find(strcmp(readableIds,link.subject));
    if isempty(pick), pick = find(strcmp(names,local.subject.name)); end
    % The only animal of the session is the one; not so the only one that can be read.
    if isempty(pick) && numel(subjectIds) == 1, pick = 1; end
    if numel(pick) ~= 1
        error('ce:brainstem:AmbiguousSubject', ...
            'The BrainSTEM session has %d subjects and none is named "%s".',numel(subjects),local.subject.name);
    end
    remote.subject = subjects{pick};
    if ~isempty(local.subject.name) && ~strcmp(names{pick},local.subject.name)
        remote.notes{end+1} = sprintf('The animal is named "%s" in BrainSTEM and "%s" in the session file. Names are not synchronized.', ...
            names{pick},local.subject.name);
    end
elseif ~isempty(local.subject.name)
    found = listRecords(api,'subject',{'name',local.subject.name});
    if numel(found) == 1, remote.subject = found{1}; end
end

speciesId = '';
if ~isempty(remote.subject)
    speciesId = textValue(remote.subject,'species');
    % The popular name first ("Rat"): it is the one CellExplorer and the catalog's
    % species list use, so it is the spelling a session without a species receives.
    if ~isempty(speciesId), remote.species = flip(taxonNames(getRecord(api,'species',speciesId))); end
    strainId = textValue(remote.subject,'strain');
    if ~isempty(strainId), remote.strain = taxonNames(getRecord(api,'strain',strainId)); end
end
if ~isempty(local.subject.species)
    if any(strcmp(nameKey(local.subject.species),cellfun(@nameKey,remote.species,'UniformOutput',false))), remote.speciesId = speciesId;
    else, remote.speciesId = findTaxon(api,'species',local.subject.species,{});
    end
end
if ~isempty(local.subject.strain)
    if any(strcmp(nameKey(local.subject.strain),cellfun(@nameKey,remote.strain,'UniformOutput',false))), remote.strainId = textValue(remote.subject,'strain');
    else
        scope = {}; if ~isempty(remote.speciesId), scope = {'species',remote.speciesId}; end
        remote.strainId = findTaxon(api,'strain',local.subject.strain,scope);
    end
end

if ~isempty(remote.session)
    sessionId = remote.session.id;
    remote.epochs = listRecords(api,'epoch',{'session',sessionId});
    found = listRecords(api,'dataacquisition',{'session',sessionId,'type','ExtracellularEphys'});
    remote.acquisitionCount = numel(found);
    pick = find(cellfun(@(record) strcmp(record.id,link.dataAcquisition),found));
    if isempty(pick) && numel(found) == 1, pick = 1; end
    if numel(pick) == 1
        remote.acquisition = found{pick};
    elseif numel(found) > 1
        remote.notes{end+1} = sprintf(['The BrainSTEM session has %d extracellular recordings and none is linked to this ', ...
            'session file, so recording details are left out.'],numel(found));
    end
end
if ~isempty(remote.subject)
    found = listRecords(api,'experimentalinterface',{'subject',remote.subject.id});
    keep = cellfun(@(record) any(strcmp(textValue(record,'type'),ephysInterfaceTypes)),found);
    remote.interfaces = found(keep);
    % Which design each probe is, where the session file says which design the
    % recording used and the animal has several probes to choose from.
    designs = {};
    if isfield(local,'probes'), designs = {local.probes.designId}; designs = designs(~cellfun(@isempty,designs)); end
    if isempty(remote.acquisition) && numel(remote.interfaces) > 1 && ~isempty(designs)
        for index = 1:numel(remote.interfaces)
            materials = listRecords(api,'materialusage',{'experimental_interface',remote.interfaces{index}.id});
            remote.interfaceDesigns{index} = cellfun(@(record) textValue(record,'consumable'),materials,'UniformOutput',false);
        end
    end
end

if isempty(remote.session) || isempty(remote.subject)
    for index = 1:numel(projectNames)
        found = listRecords(api,'project',{'name',projectNames{index}});
        if numel(found) == 1, remote.projects{end+1} = found{1}; end
    end
    if isempty(remote.projects)
        available = listRecords(api,'project',{});
        remote.projectChoices = sort(cellfun(@(record) textValue(record,'name'),available,'UniformOutput',false));
    end
end

% Number of units: a value of the standard field nUnits, which a recording has
% only where a project of its session uses that field. Known before anything is sent.
if ~isempty(local.ephys.nUnits)
    if ~isempty(remote.session) && isfield(remote.session,'projects'), projects = idList(remote.session.projects);
    else, projects = cellfun(@(record) record.id,remote.projects,'UniformOutput',false);
    end
    remote.unitsProblem = unitsFieldProblem(api,projects);
end
end

function problem = unitsFieldProblem(api,projects)
% '' when a project uses the standard field for extracellular recordings; else why
% the count cannot be stored. The client does not know this resource's app yet.
problem = '';
try
    found = recordList(api.load('extrafield','app','stem', ...
        'filter',{'key','nUnits','record_kind','data_acquisition'},'load_all',true),'extrafield');
catch
    problem = ['This BrainSTEM server does not offer the standard field "Number of units" (nUnits) for data ', ...
        'acquisitions, so the count is not sent.'];
    return
end
for index = 1:numel(found)
    types = {}; linked = {};
    if isfield(found{index},'record_types'), types = idList(found{index}.record_types); end
    if isfield(found{index},'projects'), linked = idList(found{index}.projects); end
    if ~isempty(intersect(linked,projects)) && (isempty(types) || any(strcmp(types,'ExtracellularEphys'))), return; end
end
problem = ['The BrainSTEM project does not use the standard field "Number of units" (nUnits) for data acquisitions, ', ...
    'so the count is not sent. Add it in BrainSTEM (the project''s extra fields, Add standard field), then synchronize again.'];
end

function text = storageNames(api)
% The data storages this login can read, as a sentence.
names = sort(cellfun(@(record) textValue(record,'name'),listRecords(api,'datastorage',{}),'UniformOutput',false));
names = names(~cellfun(@isempty,names));
if isempty(names), text = 'You can read no data storage there.'; return; end
more = '';
if numel(names) > 12, more = sprintf(' and %d more',numel(names)-12); names = names(1:12); end
text = sprintf('The ones you can read there: %s%s.',strjoin(names,', '),more);
end

function [names,hidden] = relatedNames(api,model,record,field)
% Names of the records a relation lists, in the order BrainSTEM gives them.
% hidden counts the listed records that this login cannot read.
names = cell(1,0); hidden = 0;
if ~isfield(record,field), return; end
ids = idList(record.(field));
for index = 1:numel(ids)
    related = readable(api,model,ids{index});
    if isempty(related), hidden = hidden + 1; else, names{end+1} = textValue(related,'name'); end %#ok<AGROW>
end
end

function record = readable(api,model,id)
% One record by id; [] when BrainSTEM does not give it to this login (not found,
% or not permitted). Any other failure, such as a server that cannot be reached,
% is raised.
record = [];
try
    record = getRecord(api,model,id);
catch exception
    % The status 403 or 404, or the server's words; never digits inside the record's id.
    if isempty(regexpi(exception.message,'(?<![\w-])40[34](?![\w-])|not found|forbidden|permission|did not return','once'))
        rethrow(exception);
    end
end
end

function names = taxonNames(record)
names = {textValue(record,'name'),textValue(record,'popular_name')};
names = names(~cellfun(@isempty,names));
end

function id = findTaxon(api,model,name,scope)
% One exact name, else one popular name, else the one entry whose name or popular
% name differs only in case, spaces or punctuation ("Long Evans", "Long-Evans").
% Taxonomy entries are never created here.
id = '';
found = listRecords(api,model,[{'name',name},scope]);
if isempty(found), found = listRecords(api,model,[{'popular_name.iexact',name},scope]); end
if isempty(found)
    every = listRecords(api,model,scope);
    same = cellfun(@(record) any(strcmp(nameKey(name),cellfun(@nameKey,taxonNames(record),'UniformOutput',false))),every);
    found = every(same);
end
if numel(found) == 1, id = found{1}.id; end
end
