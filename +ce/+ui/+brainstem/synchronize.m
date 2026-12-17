function [candidate,result] = synchronize(session,direction,varargin)
%SYNCHRONIZE Interactive BrainSTEM synchronization of a session draft.
%   [candidate,result] = ce.ui.brainstem.synchronize(session,direction)
% direction is 'both', 'pull' or 'push'. Signs in when needed, asks for what
% BrainSTEM requires and the session does not say (project, creating the animal,
% the probe), asks before linking a session that is linked to another BrainSTEM
% server, shows the plan for review, then applies it. candidate is the updated
% session draft, or [] when the review was canceled; nothing is written to disk.
%
%   'api'          handle from ce.integrations.brainstem.connect (default: sign in)
%   'beforeApply'  function called after the review and before anything is sent
p = inputParser;
addParameter(p,'api',[],@(x) isempty(x) || isstruct(x));
addParameter(p,'beforeApply',[],@(x) isempty(x) || isa(x,'function_handle'));
parse(p,varargin{:});
candidate = []; result = [];
api = p.Results.api;
if isempty(api), api = ce.integrations.brainstem.connect('interactive',true); end
options = {};
for attempt = 1:8 %#ok<NASGU>
    try
        plan = ce.integrations.brainstem.planSync(session,'api',api,'direction',direction,options{:});
    catch exception
        if ~strcmp(exception.identifier,'ce:integrations:brainstem:OtherServer'), rethrow(exception); end
        answer = questdlg(sprintf(['This session is linked to a session on another BrainSTEM server:\n%s\n\n', ...
            'You are connected to %s. Nothing was read or sent.\n\nLink this session to the connected server instead? ', ...
            'The stored link is replaced when you apply.'],ce.integrations.brainstem.sessionUrl(session),api.url), ...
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
result = ce.integrations.brainstem.applyPlan(session,plan,'api',api);
candidate = result.session;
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
