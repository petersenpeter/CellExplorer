function [candidate,result] = synchronize(session,direction,varargin)
%SYNCHRONIZE Interactive BrainSTEM synchronization of a session draft.
%   [candidate,result] = ce.ui.brainstem.synchronize(session,direction)
% direction is 'both', 'pull' or 'push'. Signs in when needed, asks for what
% BrainSTEM requires and the session does not say (project, creating the animal,
% the probe), asks before linking a session that is linked to another BrainSTEM
% server, shows the plan for review, then applies it. candidate is the updated
% session draft, or [] when the review was canceled; nothing is written to disk.
% A small status window says what is being read from BrainSTEM before the review,
% and what is being sent after it.
%
%   'api'          handle from ce.brainstem.connect (default: sign in)
%   'beforeApply'  function called after the review and before anything is sent
%   'nUnits'       number of units of the session, when the caller knows it (see
%                  ce.brainstem.planSync)
p = inputParser;
addParameter(p,'api',[],@(x) isempty(x) || isstruct(x));
addParameter(p,'beforeApply',[],@(x) isempty(x) || isa(x,'function_handle'));
addParameter(p,'nUnits',[],@(x) isempty(x) || (isnumeric(x) && isscalar(x)));
parse(p,varargin{:});
candidate = []; result = [];
status = ce.ui.brainstem.statusWindow('Synchronize with BrainSTEM');
closeStatus = onCleanup(@() status.hide()); %#ok<NASGU>
api = p.Results.api;
if isempty(api)
    status.show('Signing in to BrainSTEM ...');
    api = ce.brainstem.connect('interactive',true);
end
reading = reporting(api,status,'Reading from BrainSTEM');
options = {};
if ~isempty(p.Results.nUnits), options = {'nUnits',double(p.Results.nUnits)}; end
for attempt = 1:8 %#ok<NASGU>
    try
        status.show('Reading from BrainSTEM ...');
        plan = ce.brainstem.planSync(session,'api',reading,'direction',direction,options{:});
        status.hide();
    catch exception
        status.hide();
        if ~strcmp(exception.identifier,'ce:brainstem:OtherServer'), rethrow(exception); end
        answer = questdlg(sprintf(['This session is linked to a session on another BrainSTEM server:\n%s\n\n', ...
            'You are connected to %s. Nothing was read or sent.\n\nLink this session to the connected server instead? ', ...
            'The stored link is replaced when you apply.'],ce.brainstem.sessionUrl(session),api.url), ...
            'BrainSTEM','Link to this server','Cancel','Cancel');
        if ~strcmp(answer,'Link to this server'), return; end
        options = [options,{'relink',true}]; %#ok<AGROW>
        continue
    end
    [options,answered] = ask(plan,options);
    if ~answered, break; end
end
[plan,accepted] = ce.ui.brainstem.reviewPlan(plan);
if ~accepted, return; end
if ~isempty(p.Results.beforeApply), p.Results.beforeApply(); end
status.show('Synchronizing with BrainSTEM ...');
result = ce.brainstem.applyPlan(session,plan,'api',reporting(api,status,'Checking what BrainSTEM now holds'));
status.hide();
candidate = result.session;
end

function api = reporting(api,status,reading)
% The same connection, saying in the status window what each request is for.
inner = api;
api.load = @(model,varargin) request(status,[reading,': ',words(model),' ...'],@() inner.load(model,varargin{:}));
api.save = @(model,data) request(status,['Sending to BrainSTEM: ',words(model),' ...'],@() inner.save(model,data));
end

function output = request(status,text,call)
status.show(text);
output = call();
end

function text = words(model)
known = struct('session','session','subject','animal','species','species','strain','strain','project','projects', ...
    'datastorage','data storages','sessiondatastorage','data storage link','epoch','epochs','dataacquisition','recording', ...
    'experimentalinterface','probes','extrafield','extra fields');
text = model;
if isfield(known,model), text = known.(model); end
end

function [options,answered] = ask(plan,options)
% One question per round; an unanswered question is left for the review, where
% the fields that need it can be skipped.
answered = false;
for index = 1:numel(plan.missing)
    need = plan.missing(index);
    switch need.code
        case 'subject'
            answer = questdlg(sprintf('%s\n\nCreate the animal in BrainSTEM from the session file?',need.message), ...
                'BrainSTEM','Create animal','Not now','Not now');
            if strcmp(answer,'Create animal'), options = [options,{'createSubject',true}]; answered = true; end
        case 'project'
            choice = pick(need,'single');
            if ~isempty(choice), options = [options,{'project',choice{1}}]; answered = true; end
        case 'interface'
            choice = pick(need,'single');
            if ~isempty(choice), options = [options,{'createInterface',choice{1}}]; answered = true; end
        case 'persistence'
            choice = pick(need,'single');
            if ~isempty(choice), options = [options,{'interfacePersistence',choice{1}}]; answered = true; end
        case 'interfaceChoice'
            choice = pick(need,'multiple');
            if ~isempty(choice), options = [options,{'interfaces',choice}]; answered = true; end
    end
    if answered, return; end
end
end

function choice = pick(need,mode)
choice = {};
if isempty(need.choices), return; end
[index,ok] = listdlg('Name','BrainSTEM','PromptString',need.message,'ListString',need.choices, ...
    'SelectionMode',mode,'ListSize',[420 220]);
if ok, choice = reshape(need.choices(index),1,[]); end
end
