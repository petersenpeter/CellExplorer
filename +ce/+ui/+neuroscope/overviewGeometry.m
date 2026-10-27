function [shown,aggregated]=overviewGeometry(intervals,duration)
%OVERVIEWGEOMETRY Bound dense lane graphics to 1024 occupancy bins.
% Inputs are finite, clipped intervals. Original times remain in the viewer.
bins=1024; aggregated=size(intervals,1)>bins;
shown=intervals;
if isempty(intervals) || duration<=0, shown=zeros(0,2); return; end
if aggregated
    first=min(bins,floor(intervals(:,1)/duration*bins)+1);
    last=max(first,min(bins,ceil(intervals(:,2)/duration*bins)));
    delta=accumarray([first;last+1],[ones(size(first));-ones(size(last))],[bins+1 1]);
    occupied=cumsum(delta(1:bins))>0;
    edges=diff([false;occupied;false]);
    shown=[(find(edges==1)-1),find(edges==-1)-1]/bins*duration;
else
    % Give timestamp-only events a visible stroke in the whole-recording view.
    points=shown(:,1)==shown(:,2);
    shown(points,1)=max(0,shown(points,1)-duration/(2*bins));
    shown(points,2)=min(duration,shown(points,2)+duration/(2*bins));
end
end
