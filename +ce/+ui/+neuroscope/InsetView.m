classdef InsetView < handle
    %INSETVIEW Shared transparent canvas, anchoring and lifetime for trace insets.
    % Subclasses own data/selection; this component never reads recording data.
    properties (SetAccess=protected)
        Panel
        Axes
        Status
        Background
    end
    properties (Access=protected)
        Colorbar = []
    end
    properties (Access=private)
        TraceAxes
        Listeners = {}
        RelativeSize = []
        LastGeometry = []
        Deleting = false
    end
    methods
        function obj=InsetView(owner,traceAxes,tag)
            obj.TraceAxes=traceAxes; parent=traceAxes.Parent;
            % Share the native trace panel so transparency blends over traces.
            obj.Panel=axes('Parent',parent,'Units','pixels','Color','none','XLim',[0 1],'YLim',[0 1], ...
                'XColor','none','YColor','none','Box','off','HitTest','off','Tag',tag,'Visible','off');
            obj.Background=patch(obj.Panel,[0 1 1 0],[0 0 1 1],'k','FaceAlpha',.6,'EdgeColor','none','HitTest','off');
            obj.Status=text(obj.Panel,.03,.04,'','Color',[1 .55 .05],'FontSize',9, ...
                'VerticalAlignment','bottom','Interpreter','none','HitTest','off');
            obj.Axes=axes('Parent',parent,'Units','pixels','FontSize',8,'Color','none', ...
                'XColor','none','YColor','none','Box','off','HitTest','off');
            hold(obj.Axes,'on');
            % Insets handle point picking themselves; viewer zoom/pan belongs
            % to the trace axes and must not change inset data limits.
            for ax=[obj.Panel obj.Axes]
                if exist('disableDefaultInteractivity','file'), disableDefaultInteractivity(ax); end
                if isprop(ax,'Toolbar'), ax.Toolbar.Visible='off'; end
                setAllowAxesZoom(zoom(owner),ax,false); setAllowAxesPan(pan(owner),ax,false);
            end
            obj.Listeners{end+1}=addlistener(owner,'ObjectBeingDestroyed',@(~,~) delete(obj));
            obj.Listeners{end+1}=addlistener(traceAxes,'ObjectBeingDestroyed',@(~,~) delete(obj));
            obj.Listeners{end+1}=addlistener(owner,'SizeChanged',@(~,~) obj.resize());
            obj.Listeners{end+1}=addlistener(traceAxes,'Position','PostSet',@(~,~) obj.resize());
            if isprop(parent,'SizeChangedFcn'), obj.Listeners{end+1}=addlistener(parent,'SizeChanged',@(~,~) obj.resize()); end
            obj.resize(); obj.hide();
        end
        function setRelativeSize(obj,width,height)
            validateattributes([width height],{'numeric'},{'real','finite','positive','numel',2});
            value=min(1,[width height]);
            if isequal(obj.RelativeSize,value), return; end
            obj.RelativeSize=value; obj.resize();
        end
        function hide(obj), obj.setVisible('off'); end
        function resize(obj)
            if ~isgraphics(obj.TraceAxes) || ~isgraphics(obj.Panel) || ~isgraphics(obj.Axes), return; end
            bounds=getpixelposition(obj.TraceAxes);
            if isempty(obj.RelativeSize)
                w=min(380,max(240,bounds(3)*.35)); h=min(260,max(180,bounds(4)*.40));
            else
                w=bounds(3)*obj.RelativeSize(1); h=bounds(4)*obj.RelativeSize(2);
            end
            w=min(w,max(1,bounds(3)-16)); h=min(h,max(1,bounds(4)-16));
            box=[bounds(1)+bounds(3)-w-8,bounds(2)+bounds(4)-h-8,w,h];
            geometry=[box isgraphics(obj.Colorbar)];
            if isequal(obj.LastGeometry,geometry), return; end
            obj.LastGeometry=geometry;
            obj.Panel.Position=box;
            plotWidth=.92; if isgraphics(obj.Colorbar), plotWidth=.78; end
            obj.Axes.Position=[box(1)+.04*w,box(2)+.16*h,plotWidth*w,.70*h];
            if isgraphics(obj.Colorbar)
                obj.Colorbar.Units='pixels';
                obj.Colorbar.Position=[box(1)+.85*w,box(2)+.16*h,.025*w,.70*h];
            end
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
    methods (Access=protected)
        function setVisible(obj,state)
            if ~isgraphics(obj.Panel) || ~isgraphics(obj.Axes), return; end
            if strcmp(state,'on') && strcmp(obj.Panel.Visible,state) && strcmp(obj.Axes.Visible,state), return; end
            set([obj.Panel obj.Axes],'Visible',state);
            set(allchild(obj.Panel),'Visible',state); set(allchild(obj.Axes),'Visible',state);
            if isgraphics(obj.Colorbar), obj.Colorbar.Visible=state; end
            if strcmp(state,'on'), uistack(obj.Panel,'top'); uistack(obj.Axes,'top'); end
        end
        function channel=pickChannel(obj,src,event)
            ids=src.UserData; channel=[]; if isempty(ids), return; end
            p=event.IntersectionPoint; bounds=getpixelposition(obj.Axes);
            distance=((src.XData-p(1))/diff(obj.Axes.XLim)*bounds(3)).^2+ ...
                ((src.YData-p(2))/diff(obj.Axes.YLim)*bounds(4)).^2;
            [~,index]=min(distance); channel=ids(index);
        end
    end
end
