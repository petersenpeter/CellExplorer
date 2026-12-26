function [missing,creates,use] = planRequirements(plan)
%PLANREQUIREMENTS What the plan's pushes need before anything is sent.
% Pure. Evaluated from the current actions, so it is repeated after a review
% changed them. Nothing scientific is guessed: an unknown project, animal,
% taxonomy entry or probe is reported as missing instead.
%   missing   struct array: code, message, choices
%   creates   descriptions of records that would be created
%   use       ids and settings resolved for the writes
missing = struct('code',{},'message',{},'choices',{}); creates = {};
use = struct('projects',{{}},'interfaces',{{}},'createSubject',false,'createSession',false, ...
    'createInterface','','interfaceName','','persistence','','createAcquisition',false);
items = plan.items; remote = plan.remote; local = plan.local; options = plan.options;
pushes = items(ismember({items.action},{'push','merge'}));   % a merge sends its side too
if isempty(pushes), return; end
keys = {pushes.key};
use.createSubject = isempty(remote.subject);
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

if any(strncmp(keys,'ephys.',6)) && isempty(remote.acquisition)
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
        missing(end+1) = need('interfaceChoice','The animal has several probes in BrainSTEM. Choose the ones this recording used.',names);
    elseif isempty(options.createInterface)
        missing(end+1) = need('interface',['The animal has no electrophysiology probe in BrainSTEM, and a recording needs one. ', ...
            'Add the implant in BrainSTEM, or choose the type of a minimal probe record to create.'],ephysInterfaceTypes);
    elseif ~any(strcmp(options.createInterface,ephysInterfaceTypes))
        missing(end+1) = need('interface',sprintf('"%s" is not an interface type that can record extracellular electrophysiology.', ...
            options.createInterface),ephysInterfaceTypes);
    else
        use.createInterface = options.createInterface;
        use.interfaceName = sprintf('%s %s',local.subject.name,options.createInterface);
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
        creates{end+1} = sprintf('%s interface "%s"',use.createInterface,use.interfaceName);
    end
end
created = nnz(strncmp(keys,'epoch:local:',12));
if created > 0, creates{end+1} = sprintf('%d epoch(s)',created); end
end

function entry = need(code,message,choices)
entry = struct('code',code,'message',message,'choices',{choices});
end

function message = taxonMessage(kind,name)
message = sprintf(['%s "%s" was not found in BrainSTEM (one exact or popular name is required). Taxonomy entries are ', ...
    'requested in BrainSTEM, not created from CellExplorer. Skip the field or correct the name.'],kind,name);
end
