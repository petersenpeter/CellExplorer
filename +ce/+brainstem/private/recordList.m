function records = recordList(response,model)
%RECORDLIST Records of one API response as a cell row of scalar structs.
%   records = recordList(response,model)
% A response holds the record list (or the one record) of the model that was asked
% for, next to an optional 'meta'. Its key differs per resource and is not always
% regular ('data_acquisition', 'epochs' for one epoch), so with a single key that
% key is taken. BrainSTEM can add the records a relation points to under keys of
% their own: a probe comes with what it is made of ('materialusages'). Then the
% key that spells the model is the one, with or without underscores and a plural s.
if ~isstruct(response) || ~isscalar(response)
    error('ce:brainstem:UnexpectedResponse','BrainSTEM returned an unexpected response.');
end
keys = setdiff(fieldnames(response),{'meta'},'stable');
if numel(keys) > 1 && nargin > 1
    spelled = lower(strrep(keys,'_',''));
    keys = keys(ismember(spelled,{lower(model),[lower(model),'s']}));
end
if numel(keys) ~= 1
    error('ce:brainstem:UnexpectedResponse', ...
        'BrainSTEM returned an unexpected response (%d record keys).',numel(keys));
end
value = response.(keys{1});
if isstruct(value)
    records = reshape(num2cell(value),1,[]);
elseif iscell(value)
    records = reshape(value(cellfun(@(item) isstruct(item) && isscalar(item),value)),1,[]);
elseif isempty(value)
    records = {};
else
    error('ce:brainstem:UnexpectedResponse','BrainSTEM returned an unexpected record list.');
end
end
