function tests = testBrainstemCatalog
%TESTBRAINSTEMCATALOG Pick lists from the BrainSTEM catalog, against brainstemTestServer.
% No network. The saved copy is redirected to a temporary file, so the copy on this
% computer is never read or changed.
tests = functiontests(localfunctions);
end

function setup(t)
t.TestData.previous = getenv('CELLEXPLORER_BRAINSTEM_CATALOG_FILE');
t.TestData.folder = tempname; mkdir(t.TestData.folder);
setenv('CELLEXPLORER_BRAINSTEM_CATALOG_FILE',fullfile(t.TestData.folder,'catalog.mat'));
end

function teardown(t)
setenv('CELLEXPLORER_BRAINSTEM_CATALOG_FILE',t.TestData.previous);
if isfolder(t.TestData.folder), rmdir(t.TestData.folder,'s'); end
end

function testCatalogIsReadMappedSavedAndReused(t)
[api,ids] = seeded;
counted = counting(api);
said = {};
catalog = ce.brainstem.catalog('api',counted.api,'refresh',true,'status',@(text) note(text));
verifyEqual(t,catalog.source,'BrainSTEM');
verifyTrue(t,all(startsWith(said,'Reading the BrainSTEM catalog: ')));
verifyEqual(t,numel(said),4);

% Probe designs in CellExplorer's terms: micrometres, its layout names, a description.
verifyEqual(t,numel(catalog.probes),2);
names = cellfun(@(entry) entry.probe,catalog.probes,'UniformOutput',false);
probe = catalog.probes{strcmp(names,'Buzsaki64')};
verifyEqual(t,probe,struct('probe','Buzsaki64','supplier','NeuroNexus','nShanks',8,'nChannels',64,'shankSpacing',200, ...
    'layout','staggered','verticalSpacing',20,'descriptiveName','Buzsaki64 (64 ch, 8 shanks, staggered)','brainstemDesignID',ids.buzsaki));
linear = catalog.probes{strcmp(names,'A1x32')};
verifyEqual(t,{linear.layout,linear.shankSpacing,linear.verticalSpacing,linear.descriptiveName}, ...
    {'linear',[],50,'A1x32 (32 ch, 1 shank, linear)'});                      % millimetres converted; an absent pitch stays empty

fiber = catalog.opticfibers{1};
verifyEqual(t,fiber,struct('opticFiber','FT200UMT','supplier','Thorlabs','fiber_core_diameter',200,'outer_diameter',225, ...
    'numerical_aperture',0.39,'product_id','FT200UMT','brainstemDesignID',ids.fiber));

% Species by the common name CellExplorer uses, strains with their species.
species = cellfun(@(entry) entry.species,catalog.species,'UniformOutput',false);
verifyEqual(t,species,{'Rat'});
verifyEqual(t,catalog.species{1}.binomial_name,'Rattus norvegicus');
verifyEqual(t,rmfield(catalog.strains{1},'brainstemID'),struct('strain','Long Evans','species','Rat'));

% Saved: from then on that copy is used, and no request is made.
before = counted.count();
again = ce.brainstem.catalog('api',counted.api);
verifyEqual(t,again.source,'saved copy'); verifyEqual(t,counted.count(),before);
verifyEqual(t,rmfield(again,'source'),rmfield(catalog,'source'));
verifyEqual(t,getfield(ce.brainstem.catalog,'source'),'saved copy'); %#ok<GFLD>

% Read again only when asked to.
ce.brainstem.catalog('api',counted.api,'refresh',true);
verifyGreaterThan(t,counted.count(),before);
    function note(text), said{end+1} = text; end
end

function testTheCopyThatComesWithCellExplorerIsUsedWithoutAnyRequest(t)
unreachable = struct('url','https://brainstem.test/','load',@noConnection);
% Nothing read on this computer yet: the copy that comes with CellExplorer. No
% request, no error and nothing printed, with or without a connection or a client.
text = evalc('catalog = ce.brainstem.catalog(''api'',unreachable);');
verifyEmpty(t,text);
verifyEqual(t,catalog.source,'CellExplorer');
verifyGreaterThan(t,numel(catalog.probes),300);
verifyTrue(t,all(isfield(catalog.probes{1},{'probe','supplier','descriptiveName','layout','brainstemDesignID'})));
verifyTrue(t,all(cellfun(@(entry) ~isempty(entry.brainstemDesignID),catalog.probes)));
verifyGreaterThan(t,numel(catalog.opticfibers),100);
species = cellfun(@(entry) entry.species,catalog.species,'UniformOutput',false);
verifyTrue(t,all(ismember({'Rat','Mouse'},species)));
verifyNotEmpty(t,catalog.strains); verifyNotEmpty(t,catalog.fetched);
verifyEqual(t,getfield(ce.brainstem.catalog,'source'),'CellExplorer'); %#ok<GFLD>
% An explicit refresh says that it failed, and leaves no copy behind.
verifyError(t,@() ce.brainstem.catalog('api',unreachable,'refresh',true),'ce:brainstem:CatalogUnavailable');
verifyFalse(t,isfile(getenv('CELLEXPLORER_BRAINSTEM_CATALOG_FILE')));

% A copy read on this computer is used once it is the newer one.
[api,~] = seeded;
ce.brainstem.catalog('api',api,'refresh',true);
catalog = ce.brainstem.catalog('api',unreachable);
verifyEqual(t,catalog.source,'saved copy'); verifyEqual(t,numel(catalog.probes),2);
% A copy older than the one CellExplorer comes with is not.
stored = load(getenv('CELLEXPLORER_BRAINSTEM_CATALOG_FILE'),'catalog'); catalog = stored.catalog;
catalog.fetchedOn = datenum(2020,1,1); save(getenv('CELLEXPLORER_BRAINSTEM_CATALOG_FILE'),'catalog');
verifyEqual(t,getfield(ce.brainstem.catalog,'source'),'CellExplorer'); %#ok<GFLD>
% An unreadable saved file is no saved copy.
fid = fopen(getenv('CELLEXPLORER_BRAINSTEM_CATALOG_FILE'),'w'); fprintf(fid,'not a MAT file'); fclose(fid);
verifyEqual(t,getfield(ce.brainstem.catalog,'source'),'CellExplorer'); %#ok<GFLD>
end

function testAnonymousConnectionReadsThePublicPortalAndCannotWrite(t)
stub = fullfile(t.TestData.folder,'client'); package = fullfile(stub,'+brainstem'); mkdir(package);
writeFunction(fullfile(package,'env_defaults.m'),'function [url,token] = env_defaults(), url = ''https://env.test''; token = ''secret''; end');
writeFunction(fullfile(package,'load.m'),'function out = load(varargin), out = struct(''called'',{varargin}); end');
writeFunction(fullfile(package,'save.m'),'function out = save(varargin), out = struct; end');
before = path; restore = onCleanup(@() path(before));
addpath(stub,'-begin');
api = ce.brainstem.connect('anonymous',true);
called = api.load('consumable','filter',{'type','SiliconProbeDesign'},'load_all',true);
% The public portal, and no token although the environment holds one.
verifyEqual(t,called.called,{'model','consumable','portal','public','settings',struct('url','https://env.test/','token',''), ...
    'filter',{'type','SiliconProbeDesign'},'load_all',true});
verifyError(t,@() api.save('session',struct('name','x')),'ce:brainstem:ReadOnly');
end

% ---------------------------------------------------------------------------

function [api,ids] = seeded
[api,ids] = brainstemTestServer('taxonomy');
nexus = api.add('supplier',struct('name','NeuroNexus')); thorlabs = api.add('supplier',struct('name','Thorlabs'));
ids.buzsaki = api.add('consumable',struct('name','Buzsaki64','supplier',nexus,'type','SiliconProbeDesign','details', ...
    struct('nShanks',8,'nChannels',64,'layout','buzsaki','shankPitch',struct('value',200,'unit',[char(181),'m']), ...
    'siteVerticalPitch',struct('value',20,'unit',[char(181),'m']))));
api.add('consumable',struct('name','A1x32','supplier',nexus,'type','SiliconProbeDesign','details', ...
    struct('nShanks',1,'nChannels',32,'layout','linear','siteVerticalPitch',struct('value',0.05,'unit','mm'))));
ids.fiber = api.add('consumable',struct('name','FT200UMT','supplier',thorlabs,'type','OpticFiberDesign','details', ...
    struct('fiberType','Multimode','productId','FT200UMT','numericalAperture',0.39, ...
    'coreDiameter',struct('value',200,'unit',[char(181),'m']),'claddingDiameter',struct('value',225,'unit',[char(181),'m']))));
api.add('consumable',struct('name','Dental cement','supplier',thorlabs,'type','AdhesiveCement','details',struct('subtype','acrylic')));
end

function counted = counting(api)
% The same server, counting its read requests.
requests = containers.Map({'n'},{0});
inner = api;
api.load = @(model,varargin) counted_load(requests,inner,model,varargin{:});
counted = struct('api',api,'count',@() requests('n'));
end

function output = counted_load(requests,inner,model,varargin)
requests('n') = requests('n') + 1;
output = inner.load(model,varargin{:});
end

function output = noConnection(varargin) %#ok<STOUT>
error('test:Network','no connection');
end

function writeFunction(file,text)
fid = fopen(file,'w'); cleanup = onCleanup(@() fclose(fid)); fprintf(fid,'%s\n',text);
end
