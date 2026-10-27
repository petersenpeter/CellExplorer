classdef ChannelActivityInset < handle
    %CHANNELACTIVITYINSET Persistent overlay linked by physical channel ID.
    properties (SetAccess=private)
        Panel
        Axes
        Points
        MissingPoints
        Selection
        Status
        Info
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
            obj.Panel=uipanel(owner,'Units','pixels','BorderType','line','BackgroundColor',[.97 .97 .97], ...
                'Tag','ceChannelActivityInset','Visible','off');
            obj.Info=uicontrol(obj.Panel,'Style','text','Units','normalized','Position',[.02 .90 .96 .09], ...
                'HorizontalAlignment','left','FontSize',9,'BackgroundColor',[.97 .97 .97]);
            obj.Status=uicontrol(obj.Panel,'Style','text','Units','normalized','Position',[.02 .01 .96 .21], ...
                'HorizontalAlignment','left','FontSize',9,'BackgroundColor',[.97 .97 .97]);
            obj.Axes=axes('Parent',obj.Panel,'Units','normalized','Position',[.12 .32 .68 .51], ...
                'FontSize',8,'Color',[.97 .97 .97],'Box','on');
            hold(obj.Axes,'on');
            obj.Points=scatter(obj.Axes,NaN,NaN,28,0,'filled','ButtonDownFcn',@(src,event) obj.pick(src,event));
            obj.MissingPoints=scatter(obj.Axes,NaN,NaN,28,[.65 .65 .65],'filled','ButtonDownFcn',@(src,event) obj.pick(src,event));
            obj.Selection=plot(obj.Axes,NaN,NaN,'o','Color',[1 .4 0],'MarkerSize',10,'LineWidth',2,'HitTest','off');
            colormap(obj.Axes,parula(256)); obj.Colorbar=colorbar(obj.Axes); obj.Colorbar.FontSize=8;
            obj.Listeners{end+1}=addlistener(owner,'ObjectBeingDestroyed',@(~,~) delete(obj));
            obj.Listeners{end+1}=addlistener(traceAxes,'ObjectBeingDestroyed',@(~,~) delete(obj));
            obj.Listeners{end+1}=addlistener(owner,'SizeChanged',@(~,~) obj.resize());
            obj.Listeners{end+1}=addlistener(traceAxes,'Position','PostSet',@(~,~) obj.resize());
            parent=traceAxes.Parent;
            if isprop(parent,'SizeChangedFcn'), obj.Listeners{end+1}=addlistener(parent,'SizeChanged',@(~,~) obj.resize()); end
            obj.resize();
        end
        function refresh(obj,samples,key,sr,metric,threshold,coordinates,visibleChannels,lockScale,description)
            calculation=struct('window',key,'metric',metric,'threshold',threshold,'sr',sr);
            if isempty(obj.Result) || ~isequaln(calculation,obj.Key)
                obj.Result=ce.processing.channelActivity(samples,sr,metric,threshold);
                obj.Computations=obj.Computations+1; obj.Key=calculation;
            end
            n=size(samples,2); xy=nan(n,2);
            if isstruct(coordinates) && all(isfield(coordinates,{'x','y'})) && ...
                    isnumeric(coordinates.x) && isnumeric(coordinates.y) && isreal(coordinates.x) && isreal(coordinates.y)
                count=min([n,numel(coordinates.x),numel(coordinates.y)]);
                xy(1:count,:)=[reshape(coordinates.x(1:count),[],1),reshape(coordinates.y(1:count),[],1)];
            end
            if ~any(all(isfinite(xy),2))
                xy=[(1:n)',zeros(n,1)]; xlabel(obj.Axes,'Physical channel (no coordinates)');
                obj.Axes.YTick=[];
            else
                xlabel(obj.Axes,'Probe coordinates (independent x/y scales)'); obj.Axes.YTickMode='auto';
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
            obj.LastMetric=metric; caxis(obj.Axes,limits); obj.Colorbar.Label.String=obj.Result.label;
            if any(placed)
                x=xy(placed,1); y=xy(placed,2);
                px=max(1,.06*(max(x)-min(x))); py=max(1,.06*(max(y)-min(y)));
                xlim(obj.Axes,[min(x)-px max(x)+px]); ylim(obj.Axes,[min(y)-py max(y)+py]);
            end
            title(obj.Axes,sprintf('%s | %d/%d placed',obj.Result.label,sum(placed),n),'FontWeight','normal','Interpreter','none');
            obj.Info.String=description; obj.Info.TooltipString=obj.Result.message;
            if ~isempty(obj.SelectedChannel) && obj.SelectedChannel>n, obj.SelectedChannel=[]; end
            obj.renderSelection(); obj.Panel.Visible='on'; obj.resize();
        end
        function selectChannel(obj,ch,notify)
            if nargin<3, notify=true; end
            if isempty(ch), obj.SelectedChannel=[]; if ~isempty(obj.Result), obj.renderSelection(); end; return; end
            if isempty(obj.Result) || ~isscalar(ch) || ch<1 || ch>numel(obj.Result.values) || ch~=fix(ch), return; end
            obj.SelectedChannel=ch; obj.renderSelection(); if notify, obj.Selected(ch); end
        end
        function hide(obj), if isgraphics(obj.Panel), obj.Panel.Visible='off'; end; end
        function clear(obj)
            obj.Result=[]; obj.Key=[]; obj.XY=[]; obj.SelectedChannel=[]; obj.LockedLimits=[]; obj.LastMetric=[]; obj.hide();
        end
        function resize(obj)
            if ~isgraphics(obj.TraceAxes) || ~isgraphics(obj.Panel), return; end
            bounds=getpixelposition(obj.TraceAxes,true);
            w=min(380,max(240,bounds(3)*.35)); h=min(310,max(210,bounds(4)*.48));
            w=min(w,max(1,bounds(3)-16)); h=min(h,max(1,bounds(4)-16));
            obj.Panel.Position=[bounds(1)+bounds(3)-w-8,bounds(2)+bounds(4)-h-8,w,h];
        end
        function delete(obj)
            if obj.Deleting, return; end
            obj.Deleting=true;
            for k=1:numel(obj.Listeners), delete(obj.Listeners{k}); end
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
            message=obj.Result.message;
            if any(isfinite(obj.Result.values))
                if obj.Result.metric==1
                    message=sprintf('-%g uV, 300-3000 Hz, 1 ms\nCrossings; 10 ms edges excluded.',obj.Result.threshold);
                elseif obj.Result.metric==2
                    message='4-12 Hz Hann power; gaps unavailable.';
                elseif obj.Result.metric==3
                    message='300-3000 Hz Hann RMS; gaps unavailable.';
                else
                    message='Unfiltered samples; RMS includes DC.';
                end
            end
            obj.Status.String=message;
            if ~isempty(obj.SelectedChannel)
                ch=obj.SelectedChannel; set(obj.Selection,'XData',obj.XY(ch,1),'YData',obj.XY(ch,2));
                state='highlighted'; if ~ismember(ch,obj.Visible), state='hidden by trace controls'; end
                obj.Status.String=sprintf('Ch %d: %.4g | %s\n%s',ch,obj.Result.values(ch),state,message);
            end
            obj.Status.TooltipString=sprintf('%s\n%s',obj.Status.String,obj.Result.message);
        end
    end
end
