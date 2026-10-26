function saveLayoutPreference(file,group,key,value)
%SAVELAYOUTPREFERENCE Merge one layout key and stage the replacement atomically.
assert(ischar(key) && isvarname(key),'ce:ui:InvalidTableKey','Invalid layout key.');
assert(ismember(group,{'tableHeights','collapsedSections'}),'ce:ui:InvalidLayoutGroup','Invalid layout group.');
if ~isempty(value)
    if strcmp(group,'tableHeights')
        validateattributes(value,{'numeric'},{'scalar','real','finite','>=',80,'<=',2000});
        value=round(double(value));
    else
        validateattributes(value,{'logical'},{'scalar'});
    end
end
layout=ce.ui.neuroscope.readLayoutPreferences(file);
if isempty(value)
    if isfield(layout.(group),key), layout.(group)=rmfield(layout.(group),key); end
else
    layout.(group).(key)=value;
end
folder=fileparts(file);
if ~isempty(folder) && ~isfolder(folder)
    [ok,message]=mkdir(folder);
    if ~ok, error('ce:ui:LayoutDirectory','%s',message); end
end
ce.io.writeMat(file,layout);
end
