classdef ChannelActivityInset < ce.ui.neuroscope.InsetView
    %CHANNELACTIVITYINSET Persistent overlay linked by physical channel ID.
    properties (SetAccess=private)
        Points
        MissingPoints
        Selection
        Result = []
        SelectedChannel = []
        Computations = 0
        Palette = 1
    end
    properties (Access=private)
        Selected
        Key = []
        XY = []
        Visible = []
        LockedLimits = []
        LastMetric = []
    end
    methods
        function obj=ChannelActivityInset(owner,traceAxes,selected)
            obj@ce.ui.neuroscope.InsetView(owner,traceAxes,'ceChannelActivityInset');
            obj.Selected=selected;
            obj.Background.FaceAlpha=.8;
            obj.Points=scatter(obj.Axes,NaN,NaN,44,0,'filled','MarkerEdgeColor',[.85 .9 1], ...
                'LineWidth',.6,'ButtonDownFcn',@(src,event) obj.pick(src,event));
            obj.MissingPoints=scatter(obj.Axes,NaN,NaN,44,[.65 .65 .65],'filled','MarkerEdgeColor',[.85 .9 1], ...
                'LineWidth',.6,'ButtonDownFcn',@(src,event) obj.pick(src,event));
            obj.Selection=plot(obj.Axes,NaN,NaN,'o','Color',[1 .4 0],'MarkerSize',12,'LineWidth',2,'HitTest','on','PickableParts','visible','ButtonDownFcn',@(~,~) obj.selectChannel([]));
            obj.setPalette(1); obj.Colorbar=colorbar(obj.Axes);
            obj.Colorbar.FontSize=8; obj.Colorbar.Color='w'; obj.Colorbar.Box='off';
            obj.resize(); obj.hide();
        end
        function refresh(obj,samples,key,sr,metric,threshold,coordinates,visibleChannels,lockScale,description,polarity)
            if nargin<11, polarity='negative'; end
            calculation=struct('window',key,'metric',metric,'threshold',threshold,'sr',sr,'polarity',polarity);
            if isempty(obj.Result) || ~isequaln(calculation,obj.Key)
                obj.Result=ce.processing.channelActivity(samples,sr,metric,threshold,polarity);
                obj.Computations=obj.Computations+1; obj.Key=calculation;
            end
            n=size(samples,2); xy=nan(n,2);
            if isstruct(coordinates) && all(isfield(coordinates,{'x','y'})) && ...
                    isnumeric(coordinates.x) && isnumeric(coordinates.y) && isreal(coordinates.x) && isreal(coordinates.y)
                count=min([n,numel(coordinates.x),numel(coordinates.y)]);
                xy(1:count,:)=[reshape(coordinates.x(1:count),[],1),reshape(coordinates.y(1:count),[],1)];
            end
            layout='Probe coordinates (independent x/y scales)';
            if ~any(all(isfinite(xy),2))
                xy=[(1:n)',zeros(n,1)];
                layout='Physical channel order (no coordinates)';
            end
            obj.XY=xy; obj.Visible=visibleChannels;
            ids=(1:n)'; placed=all(isfinite(xy),2); finite=placed & isfinite(obj.Result.values);
            missing=placed & ~isfinite(obj.Result.values);
            set(obj.Points,'XData',xy(finite,1),'YData',xy(finite,2),'CData',obj.Result.values(finite),'UserData',ids(finite));
            set(obj.MissingPoints,'XData',xy(missing,1),'YData',xy(missing,2),'UserData',ids(missing));
            if ~lockScale || ~isequal(metric,obj.LastMetric), obj.LockedLimits=[]; end
            limits=[0 1];
            if any(finite)
                values=obj.Result.values(finite); limits=[min(values),max(values)];
                if limits(1)==limits(2), limits=[max(0,limits(1)-.01*max(1,limits(1))),limits(2)+.01*max(1,limits(2))]; end
                if metric==6, limits=[0 100]; end
                if lockScale && isempty(obj.LockedLimits), obj.LockedLimits=limits; end
            end
            if ~isempty(obj.LockedLimits), limits=obj.LockedLimits; end
            obj.LastMetric=metric; caxis(obj.Axes,limits); obj.Colorbar.Label.String='';
            if any(placed)
                x=xy(placed,1); y=xy(placed,2);
                px=max(1,.06*(max(x)-min(x))); py=max(1,.06*(max(y)-min(y)));
                xlim(obj.Axes,[min(x)-px max(x)+px]); ylim(obj.Axes,[min(y)-py max(y)+py]);
            end
            heading=obj.Result.label;
            if ~any(isfinite(obj.Result.values)), heading=[heading,' (unavailable)']; end
            title(obj.Axes,heading,'FontWeight','normal','Interpreter','none','Color','w');
            % Detailed provenance stays available to the sidebar, not over traces.
            obj.Panel.UserData=struct('description',description,'measurement',obj.Result.message, ...
                'placedChannels',find(placed),'coordinates',xy,'layout',layout);
            if ~isempty(obj.SelectedChannel) && obj.SelectedChannel>n, obj.SelectedChannel=[]; end
            obj.renderSelection(); obj.setVisible('on'); obj.resize();
        end
        function selectChannel(obj,ch,notify)
            if nargin<3, notify=true; end
            if isempty(ch)
                obj.SelectedChannel=[];
                if ~isempty(obj.Result), obj.renderSelection(); end
                if notify, obj.Selected([]); end
                return
            end
            if isempty(obj.Result) || ~isscalar(ch) || ch<1 || ch>numel(obj.Result.values) || ch~=fix(ch), return; end
            obj.SelectedChannel=ch; obj.renderSelection(); if notify, obj.Selected(ch); end
        end
        function setPalette(obj,index)
            map=ce.ui.neuroscope.activityPalette(index);
            colormap(obj.Axes,map); obj.Palette=index;
        end
        function clear(obj)
            obj.Result=[]; obj.Key=[]; obj.XY=[]; obj.SelectedChannel=[]; obj.LockedLimits=[]; obj.LastMetric=[]; obj.hide();
        end
    end
    methods (Access=private)
        function pick(obj,src,event)
            channel=obj.pickChannel(src,event);
            if isempty(channel), return; end
            if isequal(channel,obj.SelectedChannel), channel=[]; end
            obj.selectChannel(channel);
        end
        function renderSelection(obj)
            set(obj.Selection,'XData',NaN,'YData',NaN);
            obj.Status.String='';
            if ~isempty(obj.SelectedChannel)
                ch=obj.SelectedChannel; set(obj.Selection,'XData',obj.XY(ch,1),'YData',obj.XY(ch,2));
                state='highlighted'; if ~ismember(ch,obj.Visible), state='hidden by trace controls'; end
                obj.Status.String=sprintf('Ch %d: %.4g | %s',ch,obj.Result.values(ch),state);
            end
        end
    end
end
