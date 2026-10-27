classdef ChannelActivityInset < handle
    %CHANNELACTIVITYINSET Persistent overlay linked by physical channel ID.
    properties (SetAccess=private)
        Panel
        Axes
        Points
        MissingPoints
        Selection
        Status
        Background
        Result = []
        SelectedChannel = []
        Computations = 0
    end
    properties (Access=private)
        Owner
        TraceAxes
        Selected
        Listeners = {}
        Colorbar
        Key = []
        XY = []
        Visible = []
        LockedLimits = []
        LastMetric = []
        Deleting = false
    end
    methods
        function obj=ChannelActivityInset(owner,traceAxes,selected)
            obj.Owner=owner; obj.TraceAxes=traceAxes; obj.Selected=selected;
            % Sibling axes share the trace canvas, so alpha blends over the
            % traces instead of being hidden behind their native UI panel.
            parent=traceAxes.Parent;
            obj.Panel=axes('Parent',parent,'Units','pixels','Color','none','XLim',[0 1],'YLim',[0 1], ...
                'XColor','none','YColor','none','Box','off','HitTest','off', ...
                'Tag','ceChannelActivityInset','Visible','off');
            obj.Background=patch(obj.Panel,[0 1 1 0],[0 0 1 1],'k','FaceAlpha',.6, ...
                'EdgeColor','none','HitTest','off');
            obj.Status=text(obj.Panel,.03,.04,'','Color',[1 .55 .05],'FontSize',9, ...
                'VerticalAlignment','bottom','Interpreter','none','HitTest','off');
            obj.Axes=axes('Parent',parent,'Units','pixels','FontSize',8,'Color','none', ...
                'XColor','none','YColor','none','Box','off');
            hold(obj.Axes,'on');
            obj.Points=scatter(obj.Axes,NaN,NaN,28,0,'filled','ButtonDownFcn',@(src,event) obj.pick(src,event));
            obj.MissingPoints=scatter(obj.Axes,NaN,NaN,28,[.65 .65 .65],'filled','ButtonDownFcn',@(src,event) obj.pick(src,event));
            obj.Selection=plot(obj.Axes,NaN,NaN,'o','Color',[1 .4 0],'MarkerSize',10,'LineWidth',2,'HitTest','off');
            colormap(obj.Axes,parula(256)); obj.Colorbar=colorbar(obj.Axes);
            obj.Colorbar.FontSize=8; obj.Colorbar.Color='w'; obj.Colorbar.Box='off';
            obj.Listeners{end+1}=addlistener(owner,'ObjectBeingDestroyed',@(~,~) delete(obj));
            obj.Listeners{end+1}=addlistener(traceAxes,'ObjectBeingDestroyed',@(~,~) delete(obj));
            obj.Listeners{end+1}=addlistener(owner,'SizeChanged',@(~,~) obj.resize());
            obj.Listeners{end+1}=addlistener(traceAxes,'Position','PostSet',@(~,~) obj.resize());
            parent=traceAxes.Parent;
            if isprop(parent,'SizeChangedFcn'), obj.Listeners{end+1}=addlistener(parent,'SizeChanged',@(~,~) obj.resize()); end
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
            if isempty(ch), obj.SelectedChannel=[]; if ~isempty(obj.Result), obj.renderSelection(); end; return; end
            if isempty(obj.Result) || ~isscalar(ch) || ch<1 || ch>numel(obj.Result.values) || ch~=fix(ch), return; end
            obj.SelectedChannel=ch; obj.renderSelection(); if notify, obj.Selected(ch); end
        end
        function hide(obj), obj.setVisible('off'); end
        function clear(obj)
            obj.Result=[]; obj.Key=[]; obj.XY=[]; obj.SelectedChannel=[]; obj.LockedLimits=[]; obj.LastMetric=[]; obj.hide();
        end
        function resize(obj)
            if ~isgraphics(obj.TraceAxes) || ~isgraphics(obj.Panel), return; end
            bounds=getpixelposition(obj.TraceAxes);
            w=min(380,max(240,bounds(3)*.35)); h=min(260,max(180,bounds(4)*.40));
            w=min(w,max(1,bounds(3)-16)); h=min(h,max(1,bounds(4)-16));
            box=[bounds(1)+bounds(3)-w-8,bounds(2)+bounds(4)-h-8,w,h];
            obj.Panel.Position=box;
            obj.Axes.Position=[box(1)+.04*w,box(2)+.16*h,.78*w,.70*h];
            obj.Colorbar.Units='pixels';
            obj.Colorbar.Position=[box(1)+.85*w,box(2)+.16*h,.025*w,.70*h];
            uistack(obj.Panel,'top'); uistack(obj.Axes,'top');
        end
        function delete(obj)
            if obj.Deleting, return; end
            obj.Deleting=true;
            for k=1:numel(obj.Listeners), delete(obj.Listeners{k}); end
            if isgraphics(obj.Axes), delete(obj.Axes); end
            if isgraphics(obj.Panel), delete(obj.Panel); end
        end
    end
    methods (Access=private)
        function pick(obj,src,event)
            ids=src.UserData; if isempty(ids), return; end
            p=event.IntersectionPoint; bounds=getpixelposition(obj.Axes);
            distance=((src.XData-p(1))/diff(obj.Axes.XLim)*bounds(3)).^2+((src.YData-p(2))/diff(obj.Axes.YLim)*bounds(4)).^2;
            [~,index]=min(distance); obj.selectChannel(ids(index));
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
        function setVisible(obj,state)
            if ~isgraphics(obj.Panel) || ~isgraphics(obj.Axes), return; end
            set([obj.Panel,obj.Axes],'Visible',state);
            set([obj.Background,obj.Status,obj.Points,obj.MissingPoints,obj.Selection,obj.Axes.Title,obj.Colorbar],'Visible',state);
        end
    end
end
