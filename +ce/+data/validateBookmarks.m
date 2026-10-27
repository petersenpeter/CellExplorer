function validateBookmarks(entries)
%VALIDATEBOOKMARKS Shared bookmark contract for viewers and metadata editing.
assert(isstruct(entries) && isequal(sort(fieldnames(entries)),{'name';'time'}) && (isempty(entries) || isvector(entries)), ...
    'ce:ui:InvalidBookmarks','Bookmarks must be a struct array with name and time fields.');
names=cell(1,numel(entries));
for index=1:numel(entries)
    name=entries(index).name;
    if isstring(name) && isscalar(name), name=char(name); end
    assert(ischar(name) && isrow(name),'ce:ui:InvalidBookmarkName','Enter a bookmark name.');
    name=strtrim(name);
    assert(~isempty(name) && numel(name)<=120 && ~any(name<32), ...
        'ce:ui:InvalidBookmarkName','Use a bookmark name of 1 to 120 characters on one line.');
    names{index}=lower(name);
    validateattributes(entries(index).time,{'numeric'},{'scalar','real','finite','nonnegative'},'',sprintf('Bookmark %d time (seconds)',index));
end
assert(numel(unique(names))==numel(names),'ce:ui:DuplicateBookmark','Choose a different bookmark name.');
end
