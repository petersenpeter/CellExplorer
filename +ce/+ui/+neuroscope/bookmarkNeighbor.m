function index=bookmarkNeighbor(entries,selected,time,width,duration,direction)
%BOOKMARKNEIGHBOR Follow named positions even when their windows clamp at EOF.
validateattributes(time,{'numeric'},{'scalar','real','finite'});
validateattributes(width,{'numeric'},{'scalar','real','finite','nonnegative'});
validateattributes(duration,{'numeric'},{'scalar','real','finite','nonnegative'});
assert(isscalar(direction) && any(direction==[-1 1]),'ce:ui:BookmarkDirection','Direction must be -1 or 1.');
index=[]; reference=time; times=[entries.time]; tolerance=1e-6;
if isnumeric(selected) && isscalar(selected) && selected>=1 && selected<=numel(entries) && selected==fix(selected)
    selectedTime=times(selected);
    windowStart=max(0,min(selectedTime,max(0,duration-width)));
    if selectedTime>=0 && selectedTime<=duration && abs(time-windowStart)<=tolerance
        reference=selectedTime;
    end
end
if direction<0
    eligible=find(times<reference-tolerance & times>=0 & times<=duration);
    if ~isempty(eligible), [~,nearest]=max(times(eligible)); index=eligible(nearest); end
else
    eligible=find(times>reference+tolerance & times>=0 & times<=duration);
    if ~isempty(eligible), [~,nearest]=min(times(eligible)); index=eligible(nearest); end
end
end
