function changes=sessionChanges(before,after)
%SESSIONCHANGES Exact metadata comparison with bounded display summaries.
changes=cell(0,3); visit(before,after,'');
    function visit(a,b,path)
        if isequaln(a,b), return; end
        if isstruct(a) && isscalar(a) && isstruct(b) && isscalar(b)
            fields=union(fieldnames(a),fieldnames(b),'stable');
            for k=1:numel(fields)
                f=fields{k}; child=f; if ~isempty(path), child=[path,'.',f]; end
                if ~isfield(a,f), changes(end+1,:)={child,'<absent>',describe(b.(f))};
                elseif ~isfield(b,f), changes(end+1,:)={child,describe(a.(f)),'<absent>'};
                else, visit(a.(f),b.(f),child); end
            end
        elseif iscell(a) && iscell(b) && isequal(size(a),size(b))
            for k=1:numel(a), visit(a{k},b{k},sprintf('%s{%d}',path,k)); end
        else
            changes(end+1,:)={path,describe(a),describe(b)};
        end
    end
end
function text=describe(value)
shape=sprintf('%dx',size(value)); shape=shape(1:end-1);
if ischar(value) && (isrow(value) || isempty(value)), text=['''',value,''''];
elseif isstring(value) && isscalar(value), text=['"',char(value),'"'];
elseif (isnumeric(value) || islogical(value)) && numel(value)<=32, text=mat2str(value,17);
elseif isnumeric(value) || islogical(value)
    text=sprintf('%s %s; first 16: %s ...',shape,class(value),mat2str(value(1:16),8));
else, text=[shape,' ',class(value)]; end
if numel(text)>1200, text=[text(1:1200),' ...']; end
text=sprintf('%s (%s %s)',text,shape,class(value));
end
