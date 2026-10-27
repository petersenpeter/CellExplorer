classdef RecordingOverview < handle
    %RECORDINGOVERVIEW Extend the epoch strip with annotations and navigation.
    properties (SetAccess=private)
        Window
        Cursor
        Markers
        Panel
        PreferredHeight = 65
        LaneGraphics = gobjects(0)
        Lanes = struct('Name',{},'Intervals',{},'Targets',{},'Color',{})
        Aggregated = false(0,1)
        Series = struct('Name',{},'Times',{},'Values',{},'Peak',{})
        SeriesGraphics = gobjects(0)
    end
    properties (Access=private)
        Axes
        Jump
        Duration = 0
        Times = []
        SourceLanes = struct('Name',{},'Intervals',{},'Targets',{},'Color',{})
        Geometry = {}
    end
    events
        HeightChanged
    end
    methods
        function obj=RecordingOverview(ax,jump)
            obj.Axes=ax; obj.Panel=ax.Parent; obj.Jump=jump;
        end
        function setWindow(obj,start,width,duration)
            validateattributes(start,{'numeric'},{'scalar','real','finite'});
            validateattributes(width,{'numeric'},{'scalar','real','finite','nonnegative'});
            validateattributes(duration,{'numeric'},{'scalar','real','finite','nonnegative'});
            changed=duration~=obj.Duration;
            if changed || isempty(obj.Window) || ~isgraphics(obj.Window)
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
            if changed, obj.prepareLanes(); end
            obj.drawLanes();
            obj.drawSeries();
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
            bottom=-numel(obj.Lanes)-numel(obj.Series);
            obj.Window.YData=[bottom bottom 1 1];
            obj.Cursor.YData=[bottom 1];
            obj.drawMarkers();
        end
        function setLanes(obj,lanes)
            % Called on annotation changes, never on ordinary navigation.
            obj.SourceLanes=lanes; obj.prepareLanes(); obj.drawLanes();
        end
        function setSeries(obj,series)
            delete(obj.SeriesGraphics(isgraphics(obj.SeriesGraphics))); obj.SeriesGraphics=gobjects(0);
            obj.Series=series;
            obj.prepareLanes(); obj.drawLanes(); obj.drawSeries();
        end
        function jumpTime(obj,time)
            if isnumeric(time) && isscalar(time) && isfinite(time)
                obj.Jump(max(0,min(obj.Duration,time)));
            end
        end
        function jumpLane(obj,index,time)
            if ~isscalar(index) || index<1 || index>numel(obj.Lanes) || index~=fix(index) || ...
                    ~isnumeric(time) || ~isscalar(time) || ~isfinite(time), return; end
            lane=obj.Lanes(index);
            hit=find(lane.Intervals(:,1)<=time & lane.Intervals(:,2)>=time,1,'last');
            if isempty(hit), [~,hit]=min(abs(lane.Targets-time)); end
            if ~isempty(hit), obj.Jump(lane.Targets(hit)); end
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
        function prepareLanes(obj)
            delete(obj.LaneGraphics(isgraphics(obj.LaneGraphics)));
            obj.LaneGraphics=gobjects(0); obj.Lanes=obj.SourceLanes([]);
            obj.Geometry={}; obj.Aggregated=false(0,1);
            for k=1:numel(obj.SourceLanes)
                lane=obj.SourceLanes(k); values=lane.Intervals;
                valid=all(isfinite(values),2) & values(:,2)>=values(:,1) & ...
                    values(:,2)>=0 & values(:,1)<=obj.Duration;
                values=max(0,min(obj.Duration,values(valid,:)));
                if isempty(values) || obj.Duration<=0, continue; end
                targets=lane.Targets(valid);
                invalid=~isfinite(targets) | targets<values(:,1) | targets>values(:,2);
                targets(invalid)=values(invalid,1);
                [values,order]=sortrows(values,1); lane.Intervals=values; lane.Targets=targets(order);
                obj.Lanes(end+1)=lane;
                [obj.Geometry{end+1},obj.Aggregated(end+1,1)]=ce.ui.neuroscope.overviewGeometry(values,obj.Duration);
            end
            count=numel(obj.Lanes)+numel(obj.Series); height=65+26*count;
            obj.Axes.YLim=[-count 1];
            if isgraphics(obj.Window), obj.Window.YData=[-count -count 1 1]; end
            if isgraphics(obj.Cursor), obj.Cursor.YData=[-count 1]; end
            if count==0
                obj.Axes.Position=[.08 .28 .84 .66]; obj.Axes.YTick=[];
            else
                obj.Axes.Position=[.34 24/height .62 (height-35)/height];
                obj.Axes.YTick=fliplr(.5-(1:count));
                labels=[{obj.Series.Name},{obj.Lanes.Name}];
                for k=1:count
                    if numel(labels{k})>18, labels{k}=[labels{k}(1:15),'...']; end
                    lane=k-numel(obj.Series);
                    if lane>0 && obj.Aggregated(lane), labels{k}=[labels{k},' ~']; end
                end
                obj.Axes.YTickLabel=fliplr(labels); obj.Axes.TickLabelInterpreter='none';
                obj.Axes.FontSize=8; obj.Axes.TickLength=[0 0];
            end
            if height~=obj.PreferredHeight
                obj.PreferredHeight=height; notify(obj,'HeightChanged');
            end
        end
        function drawLanes(obj)
            created=false;
            for k=1:numel(obj.Lanes)
                if numel(obj.LaneGraphics)>=k && isgraphics(obj.LaneGraphics(k)), continue; end
                values=obj.Geometry{k}; lower=-k-numel(obj.Series)+.15; upper=lower+.7;
                obj.LaneGraphics(k)=patch(obj.Axes,'XData',values(:,[1 2 2 1])', ...
                    'YData',[lower;lower;upper;upper]*ones(1,size(values,1)), ...
                    'FaceColor',obj.Lanes(k).Color,'EdgeColor',obj.Lanes(k).Color,'LineWidth',.5, ...
                    'DisplayName',obj.Lanes(k).Name,'ButtonDownFcn',@(~,~) obj.clickLane(k));
                created=true;
            end
            if created
                if isgraphics(obj.Window), uistack(obj.Window,'top'); end
                if isgraphics(obj.Cursor), uistack(obj.Cursor,'top'); end
            end
        end
        function clickLane(obj,index)
            point=obj.Axes.CurrentPoint; obj.jumpLane(index,point(1,1));
        end
        function drawSeries(obj)
            created=false;
            for k=1:numel(obj.Series)
                if size(obj.SeriesGraphics,1)>=k && all(isgraphics(obj.SeriesGraphics(k,:))), continue; end
                if size(obj.SeriesGraphics,1)>=k, delete(obj.SeriesGraphics(k,isgraphics(obj.SeriesGraphics(k,:)))); end
                row=obj.Series(k); scale=max([row.Values(isfinite(row.Values)),row.Peak(isfinite(row.Peak)),eps]);
                base=-k+.12;
                obj.SeriesGraphics(k,1)=line(obj.Axes,row.Times,base+.76*row.Peak/scale, ...
                    'Color',[.55 .55 .55],'LineWidth',.5,'ButtonDownFcn',@(~,~) obj.clickSeries());
                obj.SeriesGraphics(k,2)=line(obj.Axes,row.Times,base+.76*row.Values/scale, ...
                    'Color',[.05 .35 .8],'LineWidth',1,'ButtonDownFcn',@(~,~) obj.clickSeries());
                created=true;
            end
            if created
                if isgraphics(obj.Window), uistack(obj.Window,'top'); end
                if isgraphics(obj.Cursor), uistack(obj.Cursor,'top'); end
            end
        end
        function clickSeries(obj)
            point=obj.Axes.CurrentPoint; obj.jumpTime(point(1,1));
        end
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
