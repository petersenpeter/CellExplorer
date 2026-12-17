function record = getRecord(api,model,id)
%GETRECORD One record by id.
records = recordList(api.load(model,'id',id));
if numel(records) ~= 1 || ~isfield(records{1},'id')
    error('ce:integrations:brainstem:UnexpectedResponse','BrainSTEM did not return %s %s.',model,id);
end
record = records{1};
end
