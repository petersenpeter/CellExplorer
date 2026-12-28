function [api,ids] = brainstemTestServer(seed)
%BRAINSTEMTESTSERVER In-memory BrainSTEM for tests. No network.
%   [api,ids] = brainstemTestServer(seed)   seed: 'empty' | 'taxonomy' | 'animal'
% api has the fields of ce.brainstem.connect (url, load, save) plus
% test access: api.records (containers.Map of 'model/id' records), api.settings
% (writes log, failOn, echoOn, wholeSeconds, extraFields) and api.add(model,record).
% settings('extraFields') lists the extra fields the project uses for data
% acquisitions (default {'nUnits'}); a value sent under another name is refused
% with the server's message.
% Records are kept as sent (lists as cells) and pass through JSON on the way out,
% like the real client. Only the behaviour the integration relies on is modelled:
% exact and .in/.iexact filters, partial updates, required fields on create, UTC
% date-times, and optional lossy durations and failures. An interface created with
% a material_collection gets one materialusage record per item, as the server
% saves what an interface is made of with the interface, and a list of interfaces
% comes with those records under a key of their own ('materialusages'). Every record carries
% updated_at, set when it is created or saved: one second later for each write,
% counted from settings('clock').
if nargin < 1, seed = 'empty'; end
records = containers.Map('KeyType','char','ValueType','any');
settings = containers.Map('KeyType','char','ValueType','any');
settings('writes') = cell(0,2); settings('count') = 0; settings('failOn') = ''; settings('echoOn') = '';
settings('wholeSeconds') = false; settings('extraFields') = {'nUnits'}; settings('clock') = 0;
api = struct('url','https://brainstem.test/','records',records,'settings',settings);
api.load = @(model,varargin) fakeLoad(records,model,varargin{:});
api.save = @(model,data) fakeSave(records,settings,model,data);
api.add = @(model,record) addRecord(records,settings,model,record);
ids = struct('project','','species','','strain','','subject','','interface','','unitsField','');
if any(strcmp(seed,{'taxonomy','animal'}))
    ids.project = api.add('project',struct('name','Place cells'));
    ids.species = api.add('species',struct('name','Rattus norvegicus','popular_name','Rat'));
    ids.strain = api.add('strain',struct('name','Long Evans','species',ids.species));
    % The project uses the standard field nUnits for extracellular recordings.
    ids.unitsField = api.add('extrafield',struct('key','nUnits','record_kind','data_acquisition', ...
        'record_types',{{'ExtracellularEphys'}},'projects',{{ids.project}},'is_standard',true));
end
if strcmp(seed,'animal')
    ids.subject = api.add('subject',struct('name','rat01','species',ids.species,'strain',ids.strain, ...
        'sex','M','genetic_line','Wild type','status','unknown'));
    ids.interface = api.add('experimentalinterface',struct('name','rat01 probe','type','SiliconProbe','subject',ids.subject));
    api.add('experimentalinterface',struct('name','rat01 fiber','type','OpticFiber','subject',ids.subject));
end
end

function id = addRecord(records,settings,model,record)
count = settings('count') + 1; settings('count') = count;
id = sprintf('00000000-0000-4000-8000-%012d',count);
record.id = id; record.updated_at = tick(settings); records([model,'/',id]) = record;
end

function stamp = tick(settings)
% BrainSTEM's clock: UTC, with a fraction of a second.
clock = settings('clock') + 1; settings('clock') = clock;
stamp = [char(datetime(2026,1,1,0,0,clock,'Format','yyyy-MM-dd''T''HH:mm:ss')),'.250000Z'];
end






function keys = responseKeys(model)
known = struct('epoch',{{'epochs','epochs'}},'dataacquisition',{{'data_acquisition','data_acquisitions'}}, ...
    'species',{{'species','species'}});
if isfield(known,model), keys = known.(model); else, keys = {model,[model,'s']}; end
end

function output = fakeLoad(records,model,varargin)
options = cell2struct(varargin(2:2:end)',varargin(1:2:end)',1);
keys = responseKeys(model);
if isfield(options,'id')
    name = [model,'/',options.id];
    if ~records.isKey(name), error('BrainSTEM:load','API error fetching %s: 404 Not Found',name); end
    output = jsondecode(jsonencode(struct(keys{1},records(name))));
    return
end
assert(isfield(options,'load_all') && options.load_all,'The integration must read every page.');
filter = {}; if isfield(options,'filter'), filter = options.filter; end
found = {};
names = sort(records.keys);
for index = 1:numel(names)
    if ~strncmp(names{index},[model,'/'],numel(model)+1), continue; end
    record = records(names{index});
    if matches(record,filter), found{end+1} = record; end %#ok<AGROW>
end
body = struct(keys{2},{found},'meta',struct('total_pages',1));
if strcmp(model,'experimentalinterface')
    % What the listed probes are made of comes along under its own key.
    made = {};
    for index = 1:numel(names)
        if ~strncmp(names{index},'materialusage/',14), continue; end
        row = records(names{index});
        if any(cellfun(@(record) strcmp(record.id,row.experimental_interface),found)), made{end+1} = row; end %#ok<AGROW>
    end
    if ~isempty(made), body.materialusages = made; end
end
output = jsondecode(jsonencode(body));
end

function tf = matches(record,filter)
tf = true; fields = unique(filter(1:2:end),'stable');
for index = 1:numel(fields)
    wanted = filter(find(strcmp(filter(1:2:end),fields{index}))*2);
    parts = strsplit(fields{index},'.'); name = parts{1};
    insensitive = numel(parts) > 1 && strcmp(parts{2},'iexact');
    if ~isfield(record,name), tf = false; return; end
    value = record.(name); if ischar(value), value = {value}; end
    if ~iscellstr(value), tf = false; return; end %#ok<ISCLSTR>
    if insensitive, hit = any(ismember(lower(value),lower(wanted)));
    else, hit = any(ismember(value,wanted)); end
    if ~hit, tf = false; return; end
end
end

function output = fakeSave(records,settings,model,data)
list = settings('writes'); list(end+1,:) = {model,jsonencode(data)};
if strcmp(settings('failOn'),model), error('BrainSTEM:save','API error saving %s: 400 Bad Request',model); end
settings('writes') = list;
if strcmp(settings('echoOn'),model), output = data; return; end
keys = responseKeys(model);
if isfield(data,'id')
    name = [model,'/',data.id];
    if ~records.isKey(name), error('BrainSTEM:save','API error saving %s: 404 Not Found',model); end
    record = records(name);
else
    required = struct('session',{{'name','status','projects','session_type','subjects'}}, ...
        'subject',{{'name','projects','species','sex','status'}},'epoch',{{'name','session'}}, ...
        'dataacquisition',{{'session','type','interfaces'}}, ...
        'sessiondatastorage',{{'session','datastorage'}}, ...
        'experimentalinterface',{{'name','type','persistence','subject','target_type'}});
    absent = setdiff(required.(model),fieldnames(data));
    if ~isempty(absent) || any(cellfun(@(name) isempty(data.(name)),intersect(required.(model),fieldnames(data))))
        error('BrainSTEM:save','API error saving %s: 400 Bad Request required field',model);
    end
    count = settings('count') + 1; settings('count') = count;
    record = struct('id',sprintf('00000000-0000-4000-8000-%012d',count));
    name = [model,'/',record.id];
end
if isfield(data,'extra_fields')
    % Named values are set one by one; a name the record has no field for is refused.
    names = fieldnames(data.extra_fields); unknown = setdiff(names,settings('extraFields'));
    if ~strcmp(model,'dataacquisition') || ~isempty(unknown)
        error('BrainSTEM:save','API error saving %s: 400 {"__all__":["extra_fields: %s names no field of this record. It has no fields to set."]}', ...
            model,strjoin(unknown,', '));
    end
    held = struct; if isfield(record,'extra_fields'), held = record.extra_fields; end
    for index = 1:numel(names), held.(names{index}) = data.extra_fields.(names{index}); end
    record.extra_fields = held;
end
fields = setdiff(fieldnames(data),{'id','extra_fields','material_collection'});
for index = 1:numel(fields), record.(fields{index}) = data.(fields{index}); end
if isfield(record,'target_type'), record = rmfield(record,'target_type'); end
if strcmp(model,'session') && isfield(data,'date_time')
    moment = datetime(data.date_time,'InputFormat','yyyy-MM-dd''T''HH:mm:ssXXX','TimeZone','UTC');
    moment.Format = 'yyyy-MM-dd''T''HH:mm:ss''Z'''; record.date_time = char(moment);
end
if strcmp(model,'epoch') && settings('wholeSeconds')
    for field = {'start','end'}
        if isfield(record,field{1}), record.(field{1}) = regexprep(record.(field{1}),'\.\d+$',''); end
    end
end
if strcmp(model,'sessiondatastorage') && ~isfield(data,'id')
    % The link shows in the session's own list; a pair can be linked once.
    owner = ['session/',data.session];
    if ~records.isKey(owner) || ~records.isKey(['datastorage/',data.datastorage])
        error('BrainSTEM:save','API error saving %s: 400 Bad Request unknown record',model);
    end
    session = records(owner); linked = {};
    if isfield(session,'datastorage'), linked = session.datastorage; if ischar(linked), linked = {linked}; end, end
    if any(strcmp(linked,data.datastorage)), error('BrainSTEM:save','API error saving %s: 400 Bad Request already linked',model); end
    session.datastorage = [reshape(linked,1,[]),{data.datastorage}]; records(owner) = session;
end
if strcmp(model,'experimentalinterface') && isfield(data,'material_collection') && ~isfield(data,'id')
    % What the interface is made of: one row per item, each from one source.
    items = data.material_collection.items; if isstruct(items), items = num2cell(items); end
    for index = 1:numel(items)
        entry = items{index};
        if ~isfield(entry,'type') || ~isfield(entry,'consumable') || ~records.isKey(['consumable/',entry.consumable])
            error('BrainSTEM:save','API error saving %s: 400 {"0":["consumable: Unknown or inaccessible catalog material."]}',model);
        end
        addRecord(records,settings,'materialusage',struct('experimental_interface',record.id, ...
            'consumable',entry.consumable,'type',entry.type,'order',index*10));
    end
end
record.updated_at = tick(settings);
records(name) = record;
output = jsondecode(jsonencode(struct(keys{1},record)));
end
