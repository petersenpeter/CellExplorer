function [candidate,result] = synchronize(session,direction,varargin)
%SYNCHRONIZE Interactive BrainSTEM synchronization of a session draft.
%   [candidate,result] = ce.ui.brainstem.synchronize(session,direction)
% direction is 'both', 'pull' or 'push'. Signs in when needed, asks which BrainSTEM
% session to link when the name does not settle it, asks for what BrainSTEM
% requires and the session does not say (project, creating the animal, the
% probe), asks before linking a session that is linked to another BrainSTEM
% server, shows the plan for review, then applies it. candidate is the updated
% session draft, or [] when the review was canceled; nothing is written to disk.
% A small status window says what is being read from BrainSTEM before the review,
% and what is being sent after it.
%
%   'api'          handle from ce.brainstem.connect (default: sign in)
%   'beforeApply'  function called after the review and before anything is sent
%   'nUnits'       number of units of the session, when the caller knows it (see
%                  ce.brainstem.planSync)
%   'chooseSession'  function that stands in for the question which BrainSTEM
%                  session to link: id = f(candidates,canCreate), with candidates
%                  from ce.brainstem.sessionCandidates. It returns a
%                  session id, '' to create a new session, or [] to cancel.
%
% A session that is not linked is found by its name. When no BrainSTEM session has
% that name and the animal has other sessions there, or when several sessions
% have the name, the user is asked which one this recording is, before a new
% session is proposed beside one that exists.
p = inputParser;
addParameter(p,'chooseSession',@chooseSession,@(x) isa(x,'function_handle'));
addParameter(p,'api',[],@(x) isempty(x) || isstruct(x));
addParameter(p,'beforeApply',[],@(x) isempty(x) || isa(x,'function_handle'));
addParameter(p,'nUnits',[],@(x) isempty(x) || (isnumeric(x) && isscalar(x)));
parse(p,varargin{:});
candidate = []; result = [];
status = ce.ui.brainstem.statusWindow('Synchronize with BrainSTEM');
closeStatus = onCleanup(@() status.hide());
api = p.Results.api;
if isempty(api)
    status.show('Signing in to BrainSTEM ...');
    api = ce.brainstem.connect('interactive',true);
end
reading = reporting(api,status,'Reading from BrainSTEM');
options = {};
if ~isempty(p.Results.nUnits), options = {'nUnits',double(p.Results.nUnits)}; end
chosen = false;                              % whether the session to link has been settled
for attempt = 1:10
    try
        status.show('Reading from BrainSTEM ...');
        plan = ce.brainstem.planSync(session,'api',reading,'direction',direction,options{:});
        status.hide();
    catch exception
        status.hide();
        if strcmp(exception.identifier,'ce:brainstem:AmbiguousSession') && ~chosen
            % Several sessions have the name: one of them is chosen, none is created.
            [id,chosen] = whichSession(false);
            if ~chosen, return; end
            options = [options,{'sessionId',id}]; %#ok<AGROW>
            continue
        end
        if ~strcmp(exception.identifier,'ce:brainstem:OtherServer'), rethrow(exception); end
        answer = questdlg(sprintf(['This session is linked to a session on another BrainSTEM server:\n%s\n\n', ...
            'You are connected to %s. Nothing was read or sent.\n\nLink this session to the connected server instead? ', ...
            'The stored link is replaced when you apply.'],ce.brainstem.sessionUrl(session),api.url), ...
            'BrainSTEM','Link to this server','Cancel','Cancel');
        if ~strcmp(answer,'Link to this server'), return; end
        options = [options,{'relink',true}]; %#ok<AGROW>
        continue
    end
    if ~chosen && isempty(plan.remote.session)
        % No session of that name. If the animal has sessions in BrainSTEM, this
        % recording may be one of them under another name.
        [id,chosen] = whichSession(true);
        if ~chosen, return; end
        if ~isempty(id)
            options = [options,{'sessionId',id}]; %#ok<AGROW>
            continue
        end
    end
    chosen = true;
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

    function [linkTo,settled] = whichSession(mayCreate)
        % Id of the BrainSTEM session to link, '' for a new one. settled is false
        % when the user canceled. Without candidates nothing is asked.
        linkTo = ''; settled = true;
        status.show('Looking for the session in BrainSTEM ...');
        offered = ce.brainstem.sessionCandidates(session,'api',reading);
        status.hide();
        if isempty(offered), return; end
        reply = p.Results.chooseSession(offered,mayCreate);
        if isempty(reply) && ~ischar(reply), settled = false; return; end
        linkTo = char(reply);
        if isempty(linkTo) && ~mayCreate, settled = false; end
    end
end

function id = chooseSession(candidates,canCreate)
% Asks which BrainSTEM session a recording is. id is a session id, '' for a new
% session, [] when canceled.
id = [];
list = {candidates.text};
if canCreate
    list = [{'Create a new session in BrainSTEM'},list];
    prompt = {'No BrainSTEM session has the name of this session.', ...
        'Link it to one of the animal''s sessions, or create a new one:'};
else
    prompt = {'Several BrainSTEM sessions have the name of this session.','Which one is this recording?'};
end
[index,ok] = listdlg('Name','BrainSTEM','PromptString',prompt,'ListString',list,'SelectionMode','single', ...
    'ListSize',[520 260],'OKString','Continue');
if ~ok || isempty(index), return; end
if canCreate
    if index == 1, id = ''; else, id = candidates(index-1).id; end
else
    id = candidates(index).id;
end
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
