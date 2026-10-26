classdef StatusStrip < handle
    %STATUSSTRIP Wrap navigation/status controls without recreating their handles.
    properties (SetAccess=private)
        Panel
        Controls
        PreferredHeight = 28
    end
    properties (Access=private)
        Listeners = {}
        Busy = false
    end
    events
        HeightChanged
    end
    methods
        function obj=StatusStrip(parent,settings,callbacks)
            obj.Panel=uipanel('Parent',parent,'BorderType','none');
            c.timeText=make('text','Time (s)');
            c.time=make('edit',''); c.time.Callback=callbacks.setTime; c.time.TooltipString='Current timestamp (seconds)';
            c.windowText=make('text','Window (s)');
            c.windowsSize=make('edit',num2str(settings.windowDuration)); c.windowsSize.Callback=callbacks.setWindowsSize;
            c.windowsSize.TooltipString='Window duration (seconds)';
            c.scalingText=make('text','Scaling');
            c.scaling=make('edit',num2str(settings.scalingFactor)); c.scaling.Callback=callbacks.setScaling;
            c.scaling.TooltipString='Ephys scaling';
            c.performance=make('text','Processing'); c.performance.KeyPressFcn=callbacks.keyPress;
            c.slider=make('slider',''); c.slider.Min=0; c.slider.Max=100; c.slider.Value=0;
            c.slider.SliderStep=[.0001 .1]; c.slider.Callback=callbacks.moveSlider; c.slider.Tag='slider';
            c.slider.TooltipString='Recording position';
            obj.Controls=c;
            obj.Listeners={addlistener(c.timeText,'String','PostSet',@(~,~) obj.refresh()), ...
                addlistener(c.scalingText,'String','PostSet',@(~,~) obj.refresh()), ...
                addlistener(c.performance,'String','PostSet',@(~,~) obj.updateStatusTooltip())};
            obj.Panel.SizeChangedFcn=@(~,~) obj.refresh();
            obj.Panel.DeleteFcn=@(~,~) delete(obj);
            obj.refresh();
            function control=make(style,label)
                control=uicontrol('Parent',obj.Panel,'Style',style,'String',label, ...
                    'Units','pixels','FontUnits','points','FontSize',settings.fontsize,'HorizontalAlignment','left');
            end
        end
        function refresh(obj)
            if ~isvalid(obj) || obj.Busy || ~isgraphics(obj.Panel) || strcmp(obj.Panel.BeingDeleted,'on'), return; end
            obj.Busy=true; cleanup=onCleanup(@() obj.unlock()); %#ok<NASGU>
            c=obj.Controls; bounds=getpixelposition(obj.Panel); available=max(1,bounds(3)-8); gap=6;
            height=max(24,ceil(c.time.FontSize*1.7+8));
            groups={ [c.timeText c.time], [c.windowText c.windowsSize], [c.scalingText c.scaling], c.performance, c.slider };
            widths=[c.timeText.Extent(3)+88 c.windowText.Extent(3)+78 c.scalingText.Extent(3)+78 260 180];
            widths=min(widths,available); rows=ones(1,5); used=0; row=1;
            for k=1:5
                if used>0 && used+gap+widths(k)>available, row=row+1; used=0; end
                rows(k)=row;
                if used>0, used=used+gap; end
                used=used+widths(k);
            end
            preferred=row*height+(row-1)*gap+8;
            for r=1:row
                indices=find(rows==r); x=4; y=preferred-4-r*height-(r-1)*gap;
                for k=indices
                    width=widths(k);
                    if k==5, width=max(1,available-(x-4)); end
                    controls=groups{k};
                    if numel(controls)==2
                        spacing=min(4,width/8); labelWidth=min(controls(1).Extent(3)+8,(width-spacing)*.7);
                        controls(1).Position=[x y max(1,labelWidth) height];
                        controls(2).Position=[x+labelWidth+spacing y max(1,width-labelWidth-spacing) height];
                        controls(1).TooltipString=controls(1).String;
                    else
                        controls.Position=[x y width height];
                    end
                    x=x+width+gap;
                end
            end
            if preferred~=obj.PreferredHeight
                obj.PreferredHeight=preferred; notify(obj,'HeightChanged');
            end
        end
        function delete(obj)
            for k=1:numel(obj.Listeners), delete(obj.Listeners{k}); end
            if isgraphics(obj.Panel)
                obj.Panel.DeleteFcn=[]; obj.Panel.SizeChangedFcn=[]; delete(obj.Panel);
            end
        end
    end
    methods (Access=private)
        function unlock(obj)
            if isvalid(obj), obj.Busy=false; end
        end
        function updateStatusTooltip(obj)
            if isvalid(obj) && isgraphics(obj.Controls.performance)
                obj.Controls.performance.TooltipString=obj.Controls.performance.String;
            end
        end
    end
end
