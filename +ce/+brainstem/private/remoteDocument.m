function doc = remoteDocument(remote,timeZone,local)
%REMOTEDOCUMENT BrainSTEM records in the same comparable form as localDocument.
% Pure. Species and strain take the session file's spelling when it is one of the
% names BrainSTEM lists for that entry (scientific or popular name), whatever its
% case, spaces or punctuation; otherwise the first name listed, which for a species
% is its popular name. Projects and
% data storages take the session file's list when it names the same records.
doc.session = struct('name','','description','','date_time','','projects',{cell(1,0)},'datastorage',{cell(1,0)});
if ~isempty(remote.session)
    doc.session.name = textValue(remote.session,'name');
    doc.session.description = htmlText(textValue(remote.session,'description'));
    doc.session.date_time = wallClockFromIso(textValue(remote.session,'date_time'),timeZone);
    doc.session.projects = sameRecords(remote.sessionProjects,local.session.projects);
    doc.session.datastorage = sameRecords(remote.sessionStorages,local.session.datastorage);
end
doc.subject = struct('name','','sex','','species','','strain','','genetic_line','','birth_date','');
if ~isempty(remote.subject)
    doc.subject.name = textValue(remote.subject,'name');
    codes = {'M','Male';'F','Female'};
    match = strcmp(textValue(remote.subject,'sex'),codes(:,1));
    if any(match), doc.subject.sex = codes{match,2}; end
    doc.subject.species = spelling(remote.species,local.subject.species);
    doc.subject.strain = spelling(remote.strain,local.subject.strain);
    doc.subject.genetic_line = textValue(remote.subject,'genetic_line');
    doc.subject.birth_date = textValue(remote.subject,'birth_date');
end
details = [];
if ~isempty(remote.acquisition) && isfield(remote.acquisition,'details'), details = remote.acquisition.details; end
doc.ephys = ephysFromDetails(details,local.ephys);
% Number of units: a BrainSTEM standard field of the recording, outside 'details'.
doc.ephys.nUnits = [];
if ~isempty(remote.acquisition) && isfield(remote.acquisition,'extra_fields')
    doc.ephys.nUnits = numberValue(remote.acquisition.extra_fields,'nUnits');
end
doc.epochs = struct('id',{},'name',{},'start',{},'stop',{},'index',{});
for index = 1:numel(remote.epochs)
    record = remote.epochs{index};
    start = []; stop = [];
    if isfield(record,'start'), start = durationSeconds(record.start); end
    if isfield(record,'end'), stop = durationSeconds(record.end); end
    doc.epochs(end+1) = struct('id',record.id,'name',textValue(record,'name'),'start',start,'stop',stop,'index',0);
end
end

function names = sameRecords(names,localNames)
% The session's own list when it names the same records: the same names in any
% order, or text that only differs because a name holds a comma and was split.
names = reshape(names,1,[]);
same = isequal(sort(names),sort(localNames)) ...
    || (~isempty(names) && strcmp(strjoin(names,', '),strjoin(localNames,', ')));
if same, names = localNames; end
end

function value = spelling(names,localValue)
value = '';
if isempty(names), return; end
value = names{1};
if ~isempty(localValue) && any(strcmp(nameKey(localValue),cellfun(@nameKey,names,'UniformOutput',false))), value = localValue; end
end
