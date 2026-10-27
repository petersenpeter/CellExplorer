classdef RmsInset < ce.ui.neuroscope.InsetView
    %RMSINSET Group-colored RMS curves in native channel-position/uV axes.
    properties (SetAccess=private)
        Points = gobjects(0)
        Selection
        SelectedChannel = []
        Values = []
        UpperLabel
        LowerLabel
    end
    properties (Access=private)
        Selected
    end
    methods
        function obj=RmsInset(owner,traceAxes,selected)
            obj@ce.ui.neuroscope.InsetView(owner,traceAxes,'ceRMSInset');
            obj.Selected=selected;
            obj.Selection=line(obj.Axes,NaN,NaN,'Marker','o','MarkerSize',10,'LineStyle','none', ...
                'LineWidth',2,'Color',[1 .4 0],'HitTest','on','PickableParts','visible','ButtonDownFcn',@(~,~) obj.selectChannel([]),'Tag','ceRMSChannelSelection');
            obj.Status.Tag='ceRMSChannelStatus'; obj.Status.Position=[.97 .04 0];
            obj.Status.HorizontalAlignment='right';
            obj.UpperLabel=text(obj.Panel,.03,.97,'','Color','w','FontWeight','bold','FontSize',12, ...
                'VerticalAlignment','top','HitTest','off');
            obj.LowerLabel=text(obj.Panel,.03,.04,['0',char(181),'V'],'Color','w','FontWeight','bold', ...
                'FontSize',12,'VerticalAlignment','bottom','HitTest','off');
            obj.hide();
        end
        function refresh(obj,values,groups,colors,relativeSize)
            % values is indexed by physical channel; groups retain display order.
            obj.Values=values;
            obj.setRelativeSize(relativeSize(1),relativeSize(2));
            while numel(obj.Points)>numel(groups)
                delete(obj.Points(end)); obj.Points(end)=[];
            end
            while numel(obj.Points)<numel(groups)
                obj.Points(end+1)=line(obj.Axes,NaN,NaN,'Marker','o','LineStyle','-','LineWidth',2, ...
                    'Tag','ceRMSChannelPoints','ButtonDownFcn',@(src,event) obj.pick(src,event));
            end
            offset=0; visible=[];
            for k=1:numel(groups)
                ids=groups{k}; count=numel(ids); visible=[visible reshape(ids,1,[])]; %#ok<AGROW>
                set(obj.Points(k),'XData',offset+(1:count),'YData',values(ids),'UserData',ids, ...
                    'Color',colors(k,:),'MarkerFaceColor',colors(k,:),'MarkerEdgeColor',colors(k,:));
                offset=offset+count;
            end
            upper=max(values(visible)); if isempty(upper) || ~isfinite(upper) || upper<=0, upper=1; end
            xlim(obj.Axes,[0 max(1,offset+1)]); ylim(obj.Axes,[0 upper]);
            obj.UpperLabel.String=[num2str(upper,3),char(181),'V'];
            obj.renderSelection(); obj.setVisible('on'); obj.resize();
        end
        function selectChannel(obj,channel,notify)
            if nargin<3, notify=true; end
            obj.SelectedChannel=channel; obj.renderSelection();
            if notify, obj.Selected(channel); end
        end
        function clear(obj)
            obj.Values=[]; obj.SelectedChannel=[]; obj.renderSelection(); obj.hide();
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
            set(obj.Selection,'XData',NaN,'YData',NaN); obj.Status.String='';
            channel=obj.SelectedChannel; if isempty(channel) || isempty(obj.Values), return; end
            obj.Status.String=sprintf('Ch %d | hidden by trace controls',channel);
            for point=reshape(obj.Points,1,[])
                index=find(point.UserData==channel,1); if isempty(index), continue; end
                set(obj.Selection,'XData',point.XData(index),'YData',point.YData(index));
                obj.Status.String=sprintf('Ch %d: %.4g %sV | highlighted',channel,point.YData(index),char(181));
                uistack(obj.Selection,'top'); return
            end
        end
    end
end
