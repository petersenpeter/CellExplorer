function result = sync(source,varargin)
%SYNC Synchronize session metadata with BrainSTEM from a script.
%
%   result = ce.integrations.brainstem.sync(source,Name,Value)
%
% source is a session struct, a basepath, or a *.session.mat file. By default this
% is a dry run: it reads both sides, prints the proposed changes and writes nothing.
%
%   'dryRun'     true (default). false sends the changes and returns the candidate.
%   'save'       true (default) to write the session file when source is a path and
%                something changed; the write is revision-guarded and keeps a backup.
%   'verbose'    true (default) to print the plan and the outcome
%   'api'        handle from ce.integrations.brainstem.connect
% and every option of ce.integrations.brainstem.planSync ('direction', 'resolve',
% 'project', 'createSubject', 'createInterface', 'interfaces', 'timeZone', 'relink', ...).
%
% Recording details and epoch times are sent and never replaced from BrainSTEM; an
% animal that exists in BrainSTEM is read and never changed.
%
% Examples
%   % What would change, in either direction?
%   ce.integrations.brainstem.sync(basepath);
%   % Create or update the BrainSTEM session from a recording folder
%   ce.integrations.brainstem.sync(basepath,'direction','push','project','My project','dryRun',false);
%   % Fill a session struct from BrainSTEM without touching a file
%   result = ce.integrations.brainstem.sync(session,'direction','pull','dryRun',false);
%   session = result.session;
%
% result: plan, applied, session, changed, written, saved (file or ''), url, notes.
% See also ce.integrations.brainstem.pull, ce.integrations.brainstem.push.
own = {'dryRun',true;'save',true;'verbose',true;'api',[]};
settings = cell2struct(own(:,2),own(:,1),1); forwarded = {};
if mod(numel(varargin),2) ~= 0
    error('ce:integrations:brainstem:InvalidArguments','Options must be name-value pairs.');
end
for index = 1:2:numel(varargin)
    name = char(varargin{index});
    if isfield(settings,name), settings.(name) = varargin{index+1};
    else, forwarded = [forwarded,varargin(index:index+1)]; %#ok<AGROW>
    end
end

file = ''; hash = '';
if isstruct(source)
    session = source;
else
    file = char(source);
    if isfolder(file), file = fullfile(file,[ce.io.basenameFromBasepath(file),'.session.mat']); end
    if ~isfile(file)
        error('ce:integrations:brainstem:MissingSessionFile','No session file: %s',file);
    end
    file = ce.io.canonicalPath(file);
    hash = ce.pipeline.fileFingerprint(file);
    session = ce.io.readSession(file);
end
api = settings.api;
if isempty(api), api = ce.integrations.brainstem.connect('interactive',usejava('desktop')); end

plan = ce.integrations.brainstem.planSync(session,'api',api,forwarded{:});
result = struct('plan',plan,'applied',false,'session',session,'changed',false,'written',{{}}, ...
    'saved','','url',ce.integrations.brainstem.sessionUrl(session),'notes',{plan.notes});
if settings.verbose, report(plan); end
if settings.dryRun
    if settings.verbose, fprintf('Dry run: nothing was sent or saved. Pass ''dryRun'',false to apply.\n'); end
    return
end
willSave = ~isempty(file) && settings.save;
if willSave
    % Check the destination before BrainSTEM is changed, not after.
    check = ce.data.validateSessionMetadata(session);
    if ~check.valid
        error('ce:integrations:brainstem:InvalidSession', ...
            'Nothing was sent: the session file does not pass validation (%s: %s). Correct it in the session editor first.', ...
            check.errors(1).path,check.errors(1).message);
    end
    ce.curation.verifyFileRevision(file,hash);
end
applied = ce.integrations.brainstem.applyPlan(session,plan,'api',api);
result.applied = true; result.session = applied.session; result.changed = applied.changed;
result.written = applied.written; result.url = applied.url; result.notes = applied.notes;
result.plan.items = applied.items;
if willSave && applied.changed
    try
        receipt = ce.curation.saveSessionMetadata(applied.session,file,hash);
        result.saved = receipt.file;
    catch exception
        error('ce:integrations:brainstem:LocalSaveFailed', ...
            ['BrainSTEM was updated (%d write(s)) but the session file was not saved: %s\n', ...
            'Synchronize again to store the link; records are found by name.'],numel(applied.written),exception.message);
    end
end
if settings.verbose
    cellfun(@(line) fprintf('  %s\n',line),applied.written);
    if isempty(applied.written), fprintf('Nothing was sent to BrainSTEM.\n'); end
    if ~isempty(result.saved), fprintf('Session file saved: %s\n',result.saved);
    elseif applied.changed, fprintf('The session struct changed; it is returned in result.session and was not saved.\n');
    end
    if ~isempty(result.url), fprintf('BrainSTEM: %s\n',result.url); end
end
end

function report(plan)
rows = ce.integrations.brainstem.summarize(plan);
fprintf('BrainSTEM synchronization of "%s" with %s (%s)\n',plan.local.session.name,plan.url,plan.direction);
if isempty(rows), fprintf('  The compared fields are in sync.\n'); end
for index = 1:size(rows,1)
    fprintf('  %-28s %-24s %s\n      session:   %s\n      BrainSTEM: %s\n',rows{index,1},['[',rows{index,4},']'],rows{index,5},rows{index,2},rows{index,3});
end
cellfun(@(line) fprintf('  Would create: %s\n',line),plan.creates);
for index = 1:numel(plan.missing)
    fprintf('  Needed first: %s\n',plan.missing(index).message);
    if ~isempty(plan.missing(index).choices), fprintf('      choices: %s\n',strjoin(plan.missing(index).choices,', ')); end
end
cellfun(@(line) fprintf('  Note: %s\n',line),plan.notes);
end
