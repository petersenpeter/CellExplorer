function layout=readLayoutPreferences(file)
%READLAYOUTPREFERENCES Validate personal layout data, including legacy v1 files.
layout=struct('layoutVersion',1,'tableHeights',struct,'collapsedSections',struct);
if ~isfile(file), return; end
stored=load(file);
if ~isfield(stored,'layoutVersion') || ~isequal(stored.layoutVersion,1) || ...
        ~isfield(stored,'tableHeights') || ~isstruct(stored.tableHeights) || ~isscalar(stored.tableHeights)
    error('ce:ui:InvalidTableLayout','Unsupported layout file: %s',file);
end
for key=fieldnames(stored.tableHeights)'
    value=stored.tableHeights.(key{1});
    if isnumeric(value) && isscalar(value) && isreal(value) && isfinite(value) && value>=80 && value<=2000
        layout.tableHeights.(key{1})=round(double(value));
    end
end
if isfield(stored,'collapsedSections')
    if ~isstruct(stored.collapsedSections) || ~isscalar(stored.collapsedSections)
        error('ce:ui:InvalidTableLayout','Invalid collapsed sections in layout file: %s',file);
    end
    for key=fieldnames(stored.collapsedSections)'
        value=stored.collapsedSections.(key{1});
        if islogical(value) && isscalar(value), layout.collapsedSections.(key{1})=value; end
    end
end
end
