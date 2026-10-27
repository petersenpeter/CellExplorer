function candidate=mergeSessionTemplate(draft,template)
%MERGESESSIONTEMPLATE Overlay supplied fields; retain identity and custom data.
assert(isstruct(draft) && isscalar(draft) && isstruct(template) && isscalar(template), ...
    'ce:data:InvalidTemplate','Session and template must be scalar structs.');
protected={'name','baseName','basePath','sessionName','entryID','repositories','projects', ...
    'repositoriesDataOrganization','duration','entryCreated','entryCreatedBy','entryUpdated','entryUpdatedBy'};
if isfield(template,'general')
    assert(isstruct(template.general) && isscalar(template.general),'ce:data:InvalidTemplate','Template general must be a scalar struct.');
    template.general=rmfield(template.general,intersect(fieldnames(template.general),protected));
end
candidate=overlay(draft,template);
end
function out=overlay(out,values)
for field=fieldnames(values)'
    key=field{1}; value=values.(key);
    if isfield(out,key) && isstruct(out.(key)) && isscalar(out.(key)) && isstruct(value) && isscalar(value)
        out.(key)=overlay(out.(key),value);
    else
        out.(key)=value;
    end
end
end
