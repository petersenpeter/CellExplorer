function ids = idList(value)
%IDLIST Relation ids of a decoded record field as a cell row of char.
if isempty(value), ids = {};
elseif ischar(value), ids = {value};
elseif isstring(value), ids = reshape(cellstr(value),1,[]);
elseif iscellstr(value), ids = reshape(value,1,[]); %#ok<ISCLSTR>
else, ids = {};
end
end
