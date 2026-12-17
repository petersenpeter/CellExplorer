function rows = summarize(plan,includeSame)
%SUMMARIZE Plan items as text rows: field, session value, BrainSTEM value, state, action.
%   rows = ce.integrations.brainstem.summarize(plan)        differing fields only
%   rows = ce.integrations.brainstem.summarize(plan,true)   every compared field
% Used by the review dialog and by the command-line report of sync.
if nargin < 2, includeSame = false; end
items = plan.items;
if ~includeSame, items = items(~strcmp({items.state},'same')); end
states = struct('same','In sync','localChanged','Changed in the session','remoteChanged','Changed in BrainSTEM', ...
    'conflict','Changed on both sides','localOnly','Only in the session','remoteOnly','Only in BrainSTEM', ...
    'remoteDeleted','Removed in BrainSTEM');
actions = struct('push','Send to BrainSTEM','pull','Copy to session','skip','Skip','none','');
rows = cell(numel(items),5);
for index = 1:numel(items)
    rows(index,:) = {items(index).label,describe(items(index).local),describe(items(index).remote), ...
        states.(items(index).state),actions.(items(index).action)};
end
end

function text = describe(value)
if isempty(value), text = '';
elseif ischar(value), text = strrep(value,newline,' / ');
elseif iscellstr(value), text = strjoin(value,', '); %#ok<ISCLSTR>
elseif isnumeric(value), text = mat2str(value,10);
elseif isstruct(value) && isfield(value,'start')
    text = sprintf('%s (%s to %s s)',value.name,mat2str(value.start,10),mat2str(value.stop,10));
elseif isstruct(value) && isfield(value,'label')
    text = sprintf('%d group(s), %d channel(s)',numel(value),numel([value.channels]));
elseif isstruct(value) && isfield(value,'tag')
    text = strjoin(arrayfun(@(tag) sprintf('%s: %d channel(s)',tag.tag,numel(tag.channels)),value,'UniformOutput',false),', ');
else, text = class(value);
end
if numel(text) > 200, text = [text(1:197),'...']; end
end
