function [missing,creates,use] = planRequirements(plan)
%PLANREQUIREMENTS What the plan's pushes need before anything is sent.
% Pure. Evaluated from the current actions, so it is repeated after a review
% changed them. Nothing scientific is guessed: an unknown project, animal,
% taxonomy entry or probe is reported as missing instead.
%   missing   struct array: code, message, choices
%   creates   descriptions of records that would be created
%   use       ids and settings resolved for the writes. use.newInterfaces lists the
%             probe records to create (name, type, designId, details)
% The probe of a new recording: the animal's one probe in BrainSTEM; of several,
% the ones of the designs the session file names (animal.probeImplants, chosen from
% the BrainSTEM catalog), else the user's choice; with none, one probe record per
% implant of the session file that names a BrainSTEM design, else a minimal record
% of a type the user chooses.
missing = struct('code',{},'message',{},'choices',{}); creates = {};
use = struct('projects',{{}},'interfaces',{{}},'createSubject',false,'createSession',false, ...
    'newInterfaces',struct('name',{},'type',{},'designId',{},'details',{}),'persistence','','createAcquisition',false);
items = plan.items; remote = plan.remote; local = plan.local; options = plan.options;
pushes = items(ismember({items.action},{'push','merge'}));   % a merge sends its side too
if isempty(pushes), return; end
keys = {pushes.key};
% An animal that the session has and this login cannot read is not created again.
subjectHidden = any(strcmp(remote.unreadable,'subject.'));
use.createSubject = isempty(remote.subject) && ~subjectHidden;
use.createSession = isempty(remote.session);
use.projects = cellfun(@(record) record.id,remote.projects,'UniformOutput',false);

if use.createSubject
    if isempty(local.subject.name)
        missing(end+1) = need('subjectName','The session file has no animal name.',{});
    elseif ~options.createSubject
        missing(end+1) = need('subject',sprintf(['BrainSTEM has no animal named "%s" that you can read. ', ...
            'Create it in BrainSTEM, or allow it to be created from the session file.'],local.subject.name),{});
    else
        creates{end+1} = sprintf('Animal "%s"',local.subject.name);
        if isempty(local.subject.species)
            missing(end+1) = need('species','A species is required to create the animal; the session file has none.',{});
        elseif isempty(remote.speciesId)
            missing(end+1) = need('species',taxonMessage('Species',local.subject.species),{});
        end
    end
end
% An existing animal is never changed, so a strain is only needed to create one.
if use.createSubject && options.createSubject && any(strcmp(keys,'subject.strain')) && isempty(remote.strainId)
    missing(end+1) = need('strain',taxonMessage('Strain',local.subject.strain),{});
end
if (use.createSubject || use.createSession) && isempty(use.projects)
    missing(end+1) = need('project','Choose the BrainSTEM project for the new records.',remote.projectChoices);
end
if use.createSession, creates{end+1} = sprintf('Session "%s"',local.session.name); end
if ~use.createSession && any(strcmp(keys,'session.datastorage')) && ~isempty(remote.storageNames)
    creates{end+1} = sprintf('Link to data storage "%s"',strjoin(remote.storageNames,'", "'));
end

if any(strncmp(keys,'ephys.',6)) && isempty(remote.acquisition) && subjectHidden
    missing(end+1) = need('subjectAccess',['A recording needs a probe of the animal, and the animal of the BrainSTEM ', ...
        'session cannot be read with your login. Ask for access to the animal''s project in BrainSTEM.'],{});
elseif any(strncmp(keys,'ephys.',6)) && isempty(remote.acquisition)
    use.createAcquisition = true;
    creates{end+1} = 'Extracellular electrophysiology recording';
    names = cellfun(@(record) textValue(record,'name'),remote.interfaces,'UniformOutput',false);
    ids = cellfun(@(record) record.id,remote.interfaces,'UniformOutput',false);
    if ~isempty(options.interfaces)
        chosen = ismember(ids,options.interfaces) | ismember(names,options.interfaces);
        use.interfaces = ids(chosen);
        if nnz(chosen) ~= numel(unique(options.interfaces))
            missing(end+1) = need('interfaceChoice','A chosen probe is not among this animal''s electrophysiology interfaces in BrainSTEM.',names);
        end
    elseif numel(ids) == 1
        use.interfaces = ids;
    elseif numel(ids) > 1
        % The probes of the designs the session file names, when that settles it.
        named = designIds(local);
        ofDesign = false(size(ids));
        for index = 1:min(numel(ids),numel(remote.interfaceDesigns))
            ofDesign(index) = ~isempty(intersect(remote.interfaceDesigns{index},named));
        end
        if any(ofDesign), use.interfaces = ids(ofDesign);
        else
            missing(end+1) = need('interfaceChoice','The animal has several probes in BrainSTEM. Choose the ones this recording used.',names);
        end
    elseif ~isempty(options.createInterface) && ~any(strcmp(options.createInterface,ephysInterfaceTypes))
        missing(end+1) = need('interface',sprintf('"%s" is not an interface type that can record extracellular electrophysiology.', ...
            options.createInterface),ephysInterfaceTypes);
    elseif isempty(options.createInterface) && isempty(designIds(local))
        missing(end+1) = need('interface',['The animal has no electrophysiology probe in BrainSTEM, and a recording needs one. ', ...
            'Add the implant in BrainSTEM, add the probe implant in the session editor (Animal subject), ', ...
            'or choose the type of a minimal probe record to create.'],ephysInterfaceTypes);
    else
        if ~isempty(options.createInterface)
            use.newInterfaces(1) = struct('name',sprintf('%s %s',local.subject.name,options.createInterface), ...
                'type',options.createInterface,'designId','','details',struct);
        else
            % One probe record per implant of the session file, of its BrainSTEM design.
            probes = local.probes(~cellfun(@isempty,{local.probes.designId}));
            for index = 1:numel(probes)
                name = sprintf('%s %s',local.subject.name,probes(index).name);
                if nnz(strcmp({probes.name},probes(index).name)) > 1
                    name = sprintf('%s (%d)',name,nnz(strcmp({probes(1:index).name},probes(index).name)));
                end
                details = struct;
                if ~isempty(probes(index).nChannels), details.channelCount = probes(index).nChannels; end
                if ~isempty(probes(index).nShanks), details.shankCount = probes(index).nShanks; end
                use.newInterfaces(end+1) = struct('name',name,'type','SiliconProbe','designId',probes(index).designId,'details',details);
            end
        end
        use.persistence = options.interfacePersistence;
        if isempty(use.persistence)
            known = {'Chronic','chronic';'Acute','session'};
            match = strcmpi(plan.sessionType,known(:,1));
            if any(match), use.persistence = known{match,2}; end
        end
        if isempty(use.persistence)
            missing(end+1) = need('persistence','Say whether the probe is implanted chronically or only for this session.', ...
                {'chronic','session','transient'});
        end
        for index = 1:numel(use.newInterfaces)
            entry = use.newInterfaces(index);
            creates{end+1} = sprintf('%s interface "%s"',entry.type,entry.name); %#ok<AGROW>
            if ~isempty(entry.designId), creates{end} = [creates{end},' (the probe design of the session file)']; end
        end
    end
end
created = nnz(strncmp(keys,'epoch:local:',12));
if created > 0, creates{end+1} = sprintf('%d epoch(s)',created); end
end

function ids = designIds(local)
% BrainSTEM probe designs the session file names for the animal's implants.
ids = {};
if isfield(local,'probes') && ~isempty(local.probes)
    ids = {local.probes.designId}; ids = unique(ids(~cellfun(@isempty,ids)),'stable');
end
end

function entry = need(code,message,choices)
entry = struct('code',code,'message',message,'choices',{choices});
end

function message = taxonMessage(kind,name)
message = sprintf(['%s "%s" was not found in BrainSTEM (one exact or popular name is required). Taxonomy entries are ', ...
    'requested in BrainSTEM, not created from CellExplorer. Skip the field or correct the name.'],kind,name);
end
