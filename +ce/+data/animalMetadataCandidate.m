function candidate=animalMetadataCandidate(original,schema,values)
%ANIMALMETADATACANDIDATE Validate supplied fields before replacing a record.
% values contains literal edit text, resolved popup text, or a selected related
% record. Unspecified fields (including custom fields) are retained. Dialogs
% supply every field; table edits can validate just the changed field.
candidate=original;
for key=fieldnames(values)'
    name=key{1}; index=find(strcmp(schema.field_names,name),1);
    if isempty(index), error('ce:data:AnimalMetadataField','Unknown animal metadata field: %s.',name); end
    value=values.(name); label=schema.field_title{index};
    relation=schema.field_relationship{index};
    related=strcmp(schema.field_style{index},'popup') && ~strcmp(relation,'text') && ~strcmp(relation,'brainRegions');
    if related
        if ~isstruct(value) || ~isscalar(value) || ~isfield(value,name)
            error('ce:data:AnimalMetadataSelection','%s: select a valid related record.',label);
        end
        requiredValue=value.(name);
    else
        requiredValue=value;
    end
    if schema.field_required(index) && emptyValue(requiredValue)
        error('ce:data:AnimalMetadataRequired','%s: this field is required.',label);
    end
    if related
        fields=fieldnames(value); fields(strcmp(fields,'id'))=[];
        for k=1:numel(fields), candidate.(fields{k})=value.(fields{k}); end
    elseif isequal(schema.column_format{index},'numeric')
        if ischar(value) || isstring(value)
            value=ce.data.parseNumericText(value,label,~schema.field_required(index));
        elseif ~isnumeric(value) || ~isreal(value) || any(~isfinite(value(:)))
            error('ce:data:AnimalMetadataNumber','%s: enter finite numbers.',label);
        end
        candidate.(name)=value;
    else
        if isstring(value) && isscalar(value), value=char(value); end
        if ~ischar(value) || (~isempty(value) && ~isrow(value))
            error('ce:data:AnimalMetadataText','%s: enter a single text value.',label);
        end
        candidate.(name)=value;
    end
end
end

function result=emptyValue(value)
result=isempty(value);
if ischar(value) || isstring(value), result=all(strlength(strtrim(string(value)))==0); end
end
