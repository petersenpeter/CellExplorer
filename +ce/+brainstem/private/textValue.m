function value = textValue(container,name)
%TEXTVALUE Field as one char row; '' when absent or not text.
value = '';
if ~isstruct(container) || ~isscalar(container) || ~isfield(container,name), return; end
raw = container.(name);
if isstring(raw), raw = cellstr(raw); end
if iscellstr(raw), raw = strjoin(reshape(raw,1,[]),newline); end %#ok<ISCLSTR>
if ischar(raw) && ~isrow(raw) && ~isempty(raw), raw = strjoin(cellstr(raw)',newline); end
if ischar(raw), value = strtrim(reshape(raw,1,[])); end
end
