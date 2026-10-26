classdef ResizablePanel < handle
    %RESIZABLEPANEL A content panel with an independent bottom resize handle.
    % Bind to a scrolling stack with bindSection, just like a RowSection.
    properties (SetAccess=private)
        Panel
        Content
        Grip
        ResetMenu
        PreferredHeight
        UserHeight = []
    end
    properties (Access=private)
        AutomaticHeight
        Changed
        Figure
        MotionListener
        ReleaseListener
        StartY = []
        StartHeight
        StartUserHeight
        Moved = false
        Deleting = false
    end
    events
        HeightChanged
    end
    methods
        function obj=ResizablePanel(parent,title,height,userHeight,changed)
            obj.AutomaticHeight=obj.limit(height); obj.PreferredHeight=obj.AutomaticHeight;
            obj.Changed=changed;
            obj.Panel=uix.VBox('Parent',parent,'Padding',0,'Spacing',0);
            obj.Content=uipanel('Parent',obj.Panel,'Title',title);
            if isempty(title), obj.Content.BorderType='none'; end
            obj.Grip=uicontrol('Parent',obj.Panel,'Style','text','Enable','inactive', ...
                'String',char(8943),'FontSize',8,'BackgroundColor',[.85 .85 .85], ...
                'TooltipString','Drag to resize. Right-click for automatic height.', ...
                'ButtonDownFcn',@(~,~) obj.press());
            obj.Panel.Heights=[-1 14];
            obj.Figure=ancestor(obj.Panel,'figure');
            menu=uicontextmenu('Parent',obj.Figure);
            obj.ResetMenu=uimenu(menu,'Label','Use automatic height','Callback',@(~,~) obj.resetHeight());
            obj.Grip.UIContextMenu=menu;
            obj.Panel.DeleteFcn=@(~,~) obj.delete();
            if ~isempty(userHeight)
                obj.UserHeight=obj.limit(userHeight); obj.PreferredHeight=obj.UserHeight;
            end
        end
        function setAutomaticHeight(obj,height)
            obj.AutomaticHeight=obj.limit(height);
            if isempty(obj.UserHeight), obj.apply(obj.AutomaticHeight); end
        end
        function setUserHeight(obj,height)
            obj.UserHeight=obj.limit(height); obj.apply(obj.UserHeight);
            obj.publish();
        end
        function resetHeight(obj)
            obj.stopDrag(); obj.UserHeight=[]; obj.apply(obj.AutomaticHeight); obj.publish();
        end
        function beginDrag(obj,y)
            validateattributes(y,{'numeric'},{'scalar','real','finite'});
            obj.stopDrag();
            obj.StartY=y; bounds=getpixelposition(obj.Panel); obj.StartHeight=bounds(4);
            obj.StartUserHeight=obj.UserHeight;
            % Listeners coexist with the viewer's mouse callbacks and splitters.
            obj.MotionListener=addlistener(obj.Figure,'WindowMouseMotion',@(~,~) obj.movePointer());
            obj.ReleaseListener=addlistener(obj.Figure,'WindowMouseRelease',@(~,~) obj.endDrag());
        end
        function moveDrag(obj,y)
            validateattributes(y,{'numeric'},{'scalar','real','finite'});
            if isempty(obj.StartY), return; end
            delta=obj.StartY-y;
            if ~obj.Moved && abs(delta)<3, return; end
            obj.Moved=true;
            obj.UserHeight=obj.limit(obj.StartHeight+delta);
            obj.apply(obj.UserHeight);
        end
        function endDrag(obj)
            if isempty(obj.StartY), return; end
            changed=~isequal(obj.StartUserHeight,obj.UserHeight);
            obj.stopDrag();
            if changed, obj.publish(); end
        end
        function delete(obj)
            if obj.Deleting, return; end
            obj.Deleting=true; obj.stopDrag();
            if isgraphics(obj.ResetMenu), delete(obj.ResetMenu.Parent); end
            if isgraphics(obj.Panel)
                obj.Panel.DeleteFcn=[]; delete(obj.Panel);
            end
        end
    end
    methods (Access=private)
        function press(obj)
            if strcmp(obj.Figure.SelectionType,'normal')
                point=get(groot,'PointerLocation'); obj.beginDrag(point(2));
            end
        end
        function movePointer(obj)
            point=get(groot,'PointerLocation'); obj.moveDrag(point(2));
        end
        function stopDrag(obj)
            delete(obj.MotionListener); delete(obj.ReleaseListener);
            obj.MotionListener=[]; obj.ReleaseListener=[]; obj.StartY=[]; obj.Moved=false;
        end
        function apply(obj,height)
            if obj.PreferredHeight~=height
                obj.PreferredHeight=height; notify(obj,'HeightChanged');
            end
        end
        function publish(obj)
            if ~isempty(obj.Changed), obj.Changed(obj.UserHeight); end
        end
    end
    methods (Static, Access=private)
        function height=limit(height)
            validateattributes(height,{'numeric'},{'scalar','real','finite'});
            height=max(80,min(2000,round(double(height))));
        end
    end
end
