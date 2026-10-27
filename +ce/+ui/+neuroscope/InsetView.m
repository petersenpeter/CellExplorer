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
        Shown = false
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
            entries={};
            if isappdata(traceAxes,'ceInsetViews'), entries=getappdata(traceAxes,'ceInsetViews'); end
            entries{end+1}=obj; setappdata(traceAxes,'ceInsetViews',entries);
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
            if isequal(getappdata(obj.TraceAxes,'ceInsetLayoutPaused'),true), return; end
            entries=getappdata(obj.TraceAxes,'ceInsetViews');
            entries=entries(cellfun(@(entry) isvalid(entry) && ~entry.Deleting && isgraphics(entry.Panel),entries));
            active=entries(cellfun(@(entry) entry.Shown,entries));
            bounds=getpixelposition(obj.TraceAxes);
            if ~obj.Shown
                size1=[min(380,max(240,bounds(3)*.35)),min(260,max(180,bounds(4)*.40))];
                if ~isempty(obj.RelativeSize), size1=bounds(3:4).*obj.RelativeSize; end
                obj.place(ce.ui.neuroscope.insetLayout(bounds,size1));
            end
            if isempty(active), return; end
            sizes=zeros(numel(active),2);
            for k=1:numel(active)
                entry=active{k};
                if isempty(entry.RelativeSize)
                    sizes(k,:)=[min(380,max(240,bounds(3)*.35)),min(260,max(180,bounds(4)*.40))];
                else, sizes(k,:)=bounds(3:4).*entry.RelativeSize; end
            end
            boxes=ce.ui.neuroscope.insetLayout(bounds,sizes);
            for k=1:numel(active), active{k}.place(boxes(k,:)); end
        end
        function handles=exportHandles(obj)
            handles=gobjects(0);
            if ~obj.Shown, return; end
            handles=[obj.Panel obj.Axes];
            if isgraphics(obj.Colorbar), handles(end+1)=obj.Colorbar; end
        end
        function delete(obj)
            if obj.Deleting, return; end
            obj.Deleting=true;
            if isgraphics(obj.TraceAxes)
                entries=getappdata(obj.TraceAxes,'ceInsetViews');
                entries=entries(cellfun(@(entry) isvalid(entry) && ~isequal(entry,obj),entries));
                setappdata(obj.TraceAxes,'ceInsetViews',entries);
                if ~isempty(entries), entries{1}.resize(); end
            end
            for k=1:numel(obj.Listeners), delete(obj.Listeners{k}); end
            if isgraphics(obj.Axes), delete(obj.Axes); end
            if isgraphics(obj.Panel), delete(obj.Panel); end
        end
    end
    methods (Static)
        function guard=batchLayout(traceAxes)
            setappdata(traceAxes,'ceInsetLayoutPaused',true);
            guard=onCleanup(@() ce.ui.neuroscope.InsetView.finishLayout(traceAxes));
        end
        function finishLayout(traceAxes)
            if ~isgraphics(traceAxes), return; end
            setappdata(traceAxes,'ceInsetLayoutPaused',false);
            entries=getappdata(traceAxes,'ceInsetViews');
            for k=1:numel(entries)
                if isvalid(entries{k}), entries{k}.resize(); return; end
            end
        end
    end
    methods (Access=private)
        function place(obj,box)
            geometry=[box isgraphics(obj.Colorbar)];
            if isequal(obj.LastGeometry,geometry), return; end
            obj.LastGeometry=geometry; w=box(3); h=box(4);
            obj.Panel.Position=box;
            plotWidth=.92; if isgraphics(obj.Colorbar), plotWidth=.78; end
            obj.Axes.Position=[box(1)+.04*w,box(2)+.16*h,plotWidth*w,.70*h];
            if isgraphics(obj.Colorbar)
                obj.Colorbar.Units='pixels';
                obj.Colorbar.Position=[box(1)+.85*w,box(2)+.16*h,.025*w,.70*h];
            end
            uistack(obj.Panel,'top'); uistack(obj.Axes,'top');
        end
    end
    methods (Access=protected)
        function setVisible(obj,state)
            if ~isgraphics(obj.Panel) || ~isgraphics(obj.Axes), return; end
            wasShown=obj.Shown; obj.Shown=strcmp(state,'on');
            if obj.Shown && wasShown && strcmp(obj.Panel.Visible,state) && strcmp(obj.Axes.Visible,state), return; end
            set([obj.Panel obj.Axes],'Visible',state);
            set(allchild(obj.Panel),'Visible',state); set(allchild(obj.Axes),'Visible',state);
            if isgraphics(obj.Colorbar), obj.Colorbar.Visible=state; end
            if wasShown~=obj.Shown, obj.resize(); end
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
