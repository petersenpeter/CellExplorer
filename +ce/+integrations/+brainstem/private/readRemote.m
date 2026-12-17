function remote = readRemote(api,local,link,options,projectNames)
%READREMOTE Read the BrainSTEM records that correspond to one session. No writes.
% Identity comes from stored ids first. An unlinked session is looked up by the
% session's name as BrainSTEM's name in data storage, then as its name; an unlinked
% animal by its name. Several candidates are an error or a recorded ambiguity,
% never a guess.
remote = struct('session',[],'subject',[],'species',{{}},'strain',{{}},'speciesId','','strainId','', ...
    'acquisition',[],'acquisitionCount',0,'epochs',{{}},'interfaces',{{}},'projects',{{}}, ...
    'projectChoices',{{}},'notes',{{}},'sessionProjects',{{}},'sessionStorages',{{}},'storageIds',{{}},'storageNames',{{}});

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
        error('ce:integrations:brainstem:AmbiguousSession', ...
            '%d BrainSTEM sessions have the name or storage name "%s". Pass ''sessionId'' to choose one.', ...
            numel(found),local.session.name);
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
    remote.sessionProjects = sort(relatedNames(api,'project',remote.session,'projects'));
    remote.sessionStorages = relatedNames(api,'datastorage',remote.session,'datastorage');
end
% Data storages the session file names and the session does not link yet, found
% by exact name. A data storage is never created from here.
unlinked = setdiff(local.session.datastorage,remote.sessionStorages,'stable');
for index = 1:numel(unlinked)
    found = listRecords(api,'datastorage',{'name',unlinked{index}});
    if numel(found) == 1
        remote.storageIds{end+1} = found{1}.id; remote.storageNames{end+1} = unlinked{index};
    else
        remote.notes{end+1} = sprintf(['BrainSTEM has no data storage named "%s" that you can read, so it is not ', ...
            'linked. Data storages are created in BrainSTEM.'],unlinked{index});
    end
end

subjectIds = {};
if ~isempty(remote.session) && isfield(remote.session,'subjects'), subjectIds = idList(remote.session.subjects); end
if ~isempty(subjectIds)
    subjects = cellfun(@(id) getRecord(api,'subject',id),subjectIds,'UniformOutput',false);
    names = cellfun(@(record) textValue(record,'name'),subjects,'UniformOutput',false);
    pick = find(strcmp(subjectIds,link.subject));
    if isempty(pick), pick = find(strcmp(names,local.subject.name)); end
    if isempty(pick) && numel(subjects) == 1, pick = 1; end
    if numel(pick) ~= 1
        error('ce:integrations:brainstem:AmbiguousSubject', ...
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
    if ~isempty(speciesId), remote.species = taxonNames(getRecord(api,'species',speciesId)); end
    strainId = textValue(remote.subject,'strain');
    if ~isempty(strainId), remote.strain = taxonNames(getRecord(api,'strain',strainId)); end
end
if ~isempty(local.subject.species)
    if any(strcmpi(local.subject.species,remote.species)), remote.speciesId = speciesId;
    else, remote.speciesId = findTaxon(api,'species',local.subject.species,{});
    end
end
if ~isempty(local.subject.strain)
    if any(strcmpi(local.subject.strain,remote.strain)), remote.strainId = textValue(remote.subject,'strain');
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
end

function names = relatedNames(api,model,record,field)
% Names of the records a relation lists, in the order BrainSTEM gives them.
names = cell(1,0);
if ~isfield(record,field), return; end
ids = idList(record.(field));
for index = 1:numel(ids)
    names{end+1} = textValue(getRecord(api,model,ids{index}),'name'); %#ok<AGROW>
end
end

function names = taxonNames(record)
names = {textValue(record,'name'),textValue(record,'popular_name')};
names = names(~cellfun(@isempty,names));
end

function id = findTaxon(api,model,name,scope)
% One exact name, else one popular name. Taxonomy entries are never created here.
id = '';
found = listRecords(api,model,[{'name',name},scope]);
if isempty(found), found = listRecords(api,model,[{'popular_name.iexact',name},scope]); end
if numel(found) == 1, id = found{1}.id; end
end
