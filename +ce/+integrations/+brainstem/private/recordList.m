function records = recordList(response)
%RECORDLIST Records of one API response as a cell row of scalar structs.
% A response holds one record list (or one record) next to an optional 'meta'.
% The key differs per resource and is not always regular, so it is not assumed.
if ~isstruct(response) || ~isscalar(response)
    error('ce:integrations:brainstem:UnexpectedResponse','BrainSTEM returned an unexpected response.');
end
keys = setdiff(fieldnames(response),{'meta'},'stable');
if numel(keys) ~= 1
    error('ce:integrations:brainstem:UnexpectedResponse', ...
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
    error('ce:integrations:brainstem:UnexpectedResponse','BrainSTEM returned an unexpected record list.');
end
end
