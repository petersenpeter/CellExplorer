function catalog = catalog(varargin)
%CATALOG Probe designs, optic fiber designs, species and strains from BrainSTEM.
%
%   catalog = ce.brainstem.catalog
%   catalog = ce.brainstem.catalog('refresh',true)
%
% The lists the session editor offers come from BrainSTEM's public catalog, so a
% probe, species or strain chosen in CellExplorer is one BrainSTEM knows. Reading
% the catalog needs no BrainSTEM account and no login.
%
% A copy is saved on this computer (in the MATLAB preferences folder) and used from
% then on. It is read again from BrainSTEM when it is more than a week old, and
% always with 'refresh',true. If BrainSTEM cannot be reached, the saved copy is
% used, and without one the lists that come with CellExplorer; BrainSTEM is then
% not tried again for an hour unless 'refresh' asks for it.
%
%   'refresh'   true to read the catalog from BrainSTEM now. An error is raised if
%               that fails. Default false.
%   'fetch'     false to use only what is on this computer and make no request.
%               Default true.
%   'maxAge'    age in days after which the saved copy is read again (default 7)
%   'status'    function called with a line of text when a request is about to be
%               made, for a progress display
%   'verbose'   true (default) to print one line when BrainSTEM could not be read
%   'api'       connection to read from (default: ce.brainstem.connect('anonymous',true))
%
% catalog.probes       cell array of structs: probe, supplier, nShanks, nChannels,
%                      shankSpacing and verticalSpacing (µm), layout,
%                      descriptiveName, brainstemDesignID
% catalog.opticfibers  cell array of structs: opticFiber, supplier,
%                      fiber_core_diameter and outer_diameter (µm),
%                      numerical_aperture, product_id, brainstemDesignID
% catalog.species      cell array of structs: species (the common name, as CellExplorer
%                      uses it), binomial_name, brainstemID
% catalog.strains      cell array of structs: strain, species, brainstemID
% catalog.source       'BrainSTEM' (just read), 'saved copy' or 'built-in'
% catalog.fetched      when the lists were read from BrainSTEM ('' for built-in)
%
% The probe layouts are named as CellExplorer names them where it has a name for
% them (BrainSTEM's 'buzsaki' is 'staggered'), so channel coordinates can be
% generated from a chosen probe.
%
% See also ce.brainstem.connect.
persistent lastFailure
p = inputParser;
addParameter(p,'refresh',false,@(x) islogical(x) && isscalar(x));
addParameter(p,'fetch',true,@(x) islogical(x) && isscalar(x));
addParameter(p,'maxAge',7,@(x) isnumeric(x) && isscalar(x) && x >= 0);
addParameter(p,'status',[],@(x) isempty(x) || isa(x,'function_handle'));
addParameter(p,'verbose',true,@(x) islogical(x) && isscalar(x));
addParameter(p,'api',[],@(x) isempty(x) || isstruct(x));
parse(p,varargin{:});
options = p.Results;

file = catalogFile;
saved = readSaved(file);
stale = isempty(saved) || (now - saved.fetchedOn) > options.maxAge;
% After BrainSTEM could not be reached, it is not tried again for an hour on its
% own, so that working without a connection is not slowed down by every call.
recentlyFailed = isempty(options.api) && ~isempty(lastFailure) && (now - lastFailure) < 1/24;
if options.refresh || (options.fetch && stale && ~recentlyFailed)
    try
        api = options.api;
        if isempty(api), api = ce.brainstem.connect('anonymous',true); end
        catalog = readCatalog(api,options.status);
        catalog.fetchedOn = now;
        catalog.fetched = char(datetime('now','Format','yyyy-MM-dd HH:mm'));
        try
            save(file,'catalog');
        catch
            % The lists are still returned when they cannot be saved.
        end
        catalog = rmfield(catalog,'fetchedOn'); catalog.source = 'BrainSTEM';
        if isempty(options.api), lastFailure = []; end
        return
    catch exception
        if isempty(options.api), lastFailure = now; end
        if options.refresh
            error('ce:brainstem:CatalogUnavailable','The BrainSTEM catalog could not be read: %s',exception.message);
        end
        if options.verbose
            if isempty(saved), fallback = 'the lists that come with CellExplorer';
            else, fallback = ['the copy saved on ',saved.fetched];
            end
            fprintf('The BrainSTEM catalog could not be read (%s). Using %s.\n',firstLine(exception.message),fallback);
        end
    end
end
if ~isempty(saved)
    catalog = rmfield(saved,'fetchedOn'); catalog.source = 'saved copy';
else
    catalog = builtIn;
end
end

function catalog = readCatalog(api,status)
% One request per list (each follows its pages); names are resolved here.
say(status,'Reading the BrainSTEM catalog: suppliers ...');
suppliers = listRecords(api,'supplier',{});
supplierNames = containers.Map('KeyType','char','ValueType','char');
for index = 1:numel(suppliers), supplierNames(suppliers{index}.id) = textValue(suppliers{index},'name'); end

say(status,'Reading the BrainSTEM catalog: probe designs ...');
designs = listRecords(api,'consumable',{'type','SiliconProbeDesign'});
probes = cell(1,0);
for index = 1:numel(designs)
    record = designs{index}; details = part(record,'details');
    entry = struct('probe',textValue(record,'name'),'supplier',named(supplierNames,textValue(record,'supplier')), ...
        'nShanks',numberValue(details,'nShanks'),'nChannels',numberValue(details,'nChannels'), ...
        'shankSpacing',micrometres(details,'shankPitch'),'layout',layoutName(textValue(details,'layout')), ...
        'verticalSpacing',micrometres(details,'siteVerticalPitch'),'descriptiveName','','brainstemDesignID',record.id);
    if isempty(entry.probe), continue; end
    entry.descriptiveName = describeProbe(entry);
    probes{end+1} = entry; %#ok<AGROW>
end

say(status,'Reading the BrainSTEM catalog: optic fiber designs ...');
designs = listRecords(api,'consumable',{'type','OpticFiberDesign'});
fibers = cell(1,0);
for index = 1:numel(designs)
    record = designs{index}; details = part(record,'details');
    entry = struct('opticFiber',textValue(record,'name'),'supplier',named(supplierNames,textValue(record,'supplier')), ...
        'fiber_core_diameter',micrometres(details,'coreDiameter'),'outer_diameter',micrometres(details,'claddingDiameter'), ...
        'numerical_aperture',numberValue(details,'numericalAperture'),'product_id',textValue(details,'productId'), ...
        'brainstemDesignID',record.id);
    if isempty(entry.opticFiber), continue; end
    fibers{end+1} = entry; %#ok<AGROW>
end

say(status,'Reading the BrainSTEM catalog: species and strains ...');
records = listRecords(api,'species',{});
species = cell(1,0); speciesNames = containers.Map('KeyType','char','ValueType','char');
for index = 1:numel(records)
    record = records{index};
    name = textValue(record,'popular_name'); if isempty(name), name = textValue(record,'name'); end
    if isempty(name), continue; end
    speciesNames(record.id) = name;
    species{end+1} = struct('species',name,'binomial_name',textValue(record,'name'),'brainstemID',record.id); %#ok<AGROW>
end
records = listRecords(api,'strain',{});
strains = cell(1,0);
for index = 1:numel(records)
    record = records{index}; name = textValue(record,'name');
    if isempty(name), continue; end
    strains{end+1} = struct('strain',name,'species',named(speciesNames,textValue(record,'species')),'brainstemID',record.id); %#ok<AGROW>
end
catalog = struct('probes',{probes},'opticfibers',{fibers},'species',{species},'strains',{strains}, ...
    'source','BrainSTEM','fetched','','url',api.url);
end

function catalog = builtIn
% The probe and optic fiber lists that come with CellExplorer (a snapshot of the
% Buzsaki lab database); the editor has its own species and strains.
catalog = struct('probes',{cell(1,0)},'opticfibers',{cell(1,0)},'species',{cell(1,0)},'strains',{cell(1,0)}, ...
    'source','built-in','fetched','','url','');
try
    stored = load(ce.buzlabdb.dataFile('db_metadata_model.mat'),'db_metadata_model');
    catalog.probes = reshape(stored.db_metadata_model.probes,1,[]);
    catalog.opticfibers = reshape(stored.db_metadata_model.opticfibers,1,[]);
catch
end
end

function saved = readSaved(file)
saved = [];
if ~isfile(file), return; end
try
    stored = load(file,'catalog');
    candidate = stored.catalog;
    if all(isfield(candidate,{'probes','opticfibers','species','strains','fetchedOn','fetched'})) && iscell(candidate.probes)
        saved = candidate;
    end
catch
    % An unreadable file is the same as no saved copy.
end
end

function say(status,text)
if ~isempty(status)
    try, status(text); catch, end
end
end

function value = part(record,name)
value = struct;
if isfield(record,name) && isstruct(record.(name)) && isscalar(record.(name)), value = record.(name); end
end

function name = named(names,id)
name = '';
if ~isempty(id) && names.isKey(id), name = names(id); end
end

function value = micrometres(details,name)
% A length given as {value, unit}, in micrometres; [] when absent.
value = [];
quantity = part(details,name);
amount = numberValue(quantity,'value');
if isempty(amount), return; end
unit = textValue(quantity,'unit');
units = {'nm',[char(181),'m'],[char(956),'m'],'um','mm','m'}; factors = [1e-3 1 1 1 1e3 1e6];
match = strcmp(unit,units);
if any(match), value = amount*factors(find(match,1)); elseif isempty(unit), value = amount; end
end

function name = layoutName(layout)
% CellExplorer's name for a BrainSTEM recording-site layout, where it has one.
name = layout;
if strcmp(layout,'buzsaki'), name = 'staggered'; end
end

function text = describeProbe(entry)
text = entry.probe; parts = {};
if ~isempty(entry.nChannels), parts{end+1} = sprintf('%d ch',entry.nChannels); end
if ~isempty(entry.nShanks), parts{end+1} = sprintf('%d shank%s',entry.nShanks,repmat('s',1,entry.nShanks ~= 1)); end
if ~isempty(entry.layout) && ~strcmp(entry.layout,'unknown'), parts{end+1} = entry.layout; end
if ~isempty(parts), text = sprintf('%s (%s)',text,strjoin(parts,', ')); end
end

function text = firstLine(text)
text = strtrim(regexprep(text,'[\r\n].*$',''));
end
