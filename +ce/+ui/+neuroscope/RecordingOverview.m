classdef RecordingOverview < handle
    %RECORDINGOVERVIEW Reuse the epoch strip for the window and named positions.
    properties (SetAccess=private)
        Window
        Cursor
        Markers
    end
    properties (Access=private)
        Axes
        Jump
        Duration = 0
        Times = []
    end
    methods
        function obj=RecordingOverview(ax,jump)
            obj.Axes=ax; obj.Jump=jump;
        end
        function setWindow(obj,start,width,duration)
            validateattributes(start,{'numeric'},{'scalar','real','finite'});
            validateattributes(width,{'numeric'},{'scalar','real','finite','nonnegative'});
            validateattributes(duration,{'numeric'},{'scalar','real','finite','nonnegative'});
            if duration~=obj.Duration || isempty(obj.Window) || ~isgraphics(obj.Window)
                limit=duration; if limit==0, limit=1; end
                obj.Axes.XLim=[0 limit];
                if duration>0
                    ticks=[0 duration/2 duration];
                    obj.Axes.XTick=ticks;
                    obj.Axes.XTickLabel=arrayfun(@(time) sprintf('%.3g s',time),ticks,'UniformOutput',false);
                else
                    obj.Axes.XTick=[];
                end
            end
            obj.Duration=duration;
            start=max(0,min(start,max(0,duration-width))); stop=min(duration,start+width);
            if isempty(obj.Window) || ~isgraphics(obj.Window)
                obj.Window=patch(obj.Axes,'XData',[0 0 0 0],'YData',[0 0 1 1], ...
                    'FaceColor',[1 .65 .1],'FaceAlpha',.32,'EdgeColor',[.8 .35 0], ...
                    'LineWidth',1.5,'HitTest','off','PickableParts','none');
            end
            if isempty(obj.Cursor) || ~isgraphics(obj.Cursor)
                obj.Cursor=line(obj.Axes,[0 0],[0 1],'Color','k','LineWidth',1,'HitTest','off');
            end
            obj.Window.XData=[start stop stop start]; obj.Cursor.XData=[start start];
            obj.drawMarkers();
        end
        function setBookmarks(obj,entries)
            obj.Times=[entries.time]; obj.drawMarkers();
        end
        function jumpNearest(obj,time)
            valid=obj.Times(obj.Times>=0 & obj.Times<=obj.Duration);
            if isempty(valid) || ~isscalar(time) || ~isfinite(time), return; end
            [~,index]=min(abs(valid-time)); obj.Jump(valid(index));
        end
    end
    methods (Access=private)
        function drawMarkers(obj)
            if isempty(obj.Markers) || ~isgraphics(obj.Markers)
                obj.Markers=line(obj.Axes,NaN,NaN,'LineStyle','none','Marker','v', ...
                    'Color',[.65 .1 .65],'MarkerFaceColor',[.65 .1 .65],'MarkerSize',7, ...
                    'ButtonDownFcn',@(~,~) obj.click());
            end
            times=obj.Times(obj.Times>=0 & obj.Times<=obj.Duration);
            if isequal(obj.Markers.XData,times), return; end
            obj.Markers.XData=times; obj.Markers.YData=.85*ones(size(times));
        end
        function click(obj)
            point=obj.Axes.CurrentPoint; obj.jumpNearest(point(1,1));
        end
    end
end
