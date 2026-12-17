function record = writeRecord(api,model,data)
%WRITERECORD Create or partially update one record and require the server's copy back.
% A response without the stored record is not accepted as success: the write is
% reported as unconfirmed rather than assumed.
try
    records = recordList(api.save(model,data));
catch exception
    if strcmp(exception.identifier,'ce:integrations:brainstem:UnexpectedResponse')
        error('ce:integrations:brainstem:UnconfirmedWrite', ...
            'BrainSTEM did not confirm the %s write. Check the record there before retrying.',model);
    end
    rethrow(exception);
end
if numel(records) ~= 1 || ~isfield(records{1},'id') || isempty(records{1}.id)
    error('ce:integrations:brainstem:UnconfirmedWrite', ...
        'BrainSTEM did not confirm the %s write. Check the record there before retrying.',model);
end
record = records{1};
end
