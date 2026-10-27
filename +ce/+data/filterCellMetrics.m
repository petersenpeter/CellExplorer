function [indices,freeText]=filterCellMetrics(metrics,query,freeText,resolveRegion)
%FILTERCELLMETRICS Parse literal indices, text and scalar metric comparisons.
% Preserve legacy grouping: contiguous OR terms form groups joined by AND.
if nargin<3, freeText={}; end
if nargin<4, resolveRegion=@(name) {name}; end
n=metrics.general.cellCount; query=strtrim(char(query));
if isempty(query) || strcmp(query,'Filter'), indices=1:n; return; end
if ~isempty(regexp(query,'(^|\s)(OR|AND|[&|])$|^(OR|AND|[&|])(\s|$)','once'))
    invalid('A filter term is missing.');
end
numbers=[];
try, numbers=ce.data.parseNumericText(query); catch, end
if ~isempty(numbers)
    if ~isvector(numbers) || any(numbers(:)<1 | numbers(:)>n | numbers(:)~=fix(numbers(:))), invalid('Cell indices must be integers within this collection.'); end
    indices=unique(reshape(numbers,1,[]),'stable'); return
end
if isempty(freeText)
    freeText=repmat({''},1,n);
    for key=fieldnames(metrics)'
        value=metrics.(key{1});
        if iscell(value) && numel(value)==n && all(cellfun(@(v) ischar(v) && (isrow(v) || isempty(v)),value(:)))
            freeText=strcat(freeText,{' '},reshape(value,1,[]));
        end
    end
end
[terms,operators]=split(query,[" & "," | "," OR "," AND "]);
masks=false(numel(terms),n);
for k=1:numel(terms)
    term=strtrim(terms{k}); if isempty(term), invalid('A filter term is missing.'); end
    if startsWith(term,'.brainRegion ')
        region=strtrim(term(14:end));
        if isempty(region) || ~isfield(metrics,'brainRegion'), invalid('Brain region is unavailable or missing.'); end
        masks(k,:)=ismember(lower(reshape(metrics.brainRegion,1,[])),lower(resolveRegion(region)));
    elseif startsWith(term,'.')
        parts=regexp(term,'^\.([A-Za-z]\w*)\s+(==|~=|>|<)\s+(\S+)$','tokens','once');
        if isempty(parts) || ~isfield(metrics,parts{1}), invalid('Use .metric > value (or <, ==, ~=) with an existing metric.'); end
        value=metrics.(parts{1}); target=ce.data.parseScalarInput(parts{3},'Filter comparison',-inf,inf,false);
        if ~isnumeric(value) || ~isreal(value) || ~isvector(value) || numel(value)~=n, invalid('Comparison requires one real numeric value per cell.'); end
        value=reshape(value,1,[]);
        switch parts{2}
            case '>', masks(k,:)=value>target;
            case '<', masks(k,:)=value<target;
            case '==', masks(k,:)=value==target;
            case '~=', masks(k,:)=value~=target;
        end
    else
        masks(k,:)=contains(freeText,term,'IgnoreCase',true);
    end
end
result=true(1,n); group=masks(1,:);
for k=1:numel(operators)
    if ismember(strtrim(operators{k}),{'|','OR'}), group=group | masks(k+1,:);
    else, result=result & group; group=masks(k+1,:); end
end
indices=find(result & group);
end
function invalid(message)
error('ce:data:InvalidCellFilter','%s',message);
end
