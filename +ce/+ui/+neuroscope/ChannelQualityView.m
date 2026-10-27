classdef ChannelQualityView < handle
    %CHANNELQUALITYVIEW Linked table/map; no file IO or signal filtering.
    properties (SetAccess=private)
        Figure
        Table
        Axes
        Metric
        Sort
        Direction
        Status
        Info
        Statistics = []
        RowChannels = []
        SelectedChannel = []
        Computations = 0
        Points
        MissingPoints
        Selection
    end
    properties (Access=private)
        Key = []
        Coordinates = []
        VisibleChannels = []
        Description = ''
        Selected
        OwnerListener
        FigureListener
        Colorbar
        Deleting = false
    end
    methods
        function obj=ChannelQualityView(owner,selected,fontSize)
            obj.Selected=selected;
            obj.Figure=figure('Name','Channel quality','NumberTitle','off', ...
                'MenuBar','none','ToolBar','none','Color',[.96 .96 .96], ...
                'Position',[100 100 1040 600],'Visible','off', ...
                'CloseRequestFcn',@(~,~) obj.close());
            obj.OwnerListener=addlistener(owner,'ObjectBeingDestroyed',@(~,~) delete(obj));
            obj.FigureListener=addlistener(obj.Figure,'ObjectBeingDestroyed',@(~,~) delete(obj));
            obj.Info=uicontrol(obj.Figure,'Style','text','HorizontalAlignment','left','FontSize',fontSize);
            obj.Status=uicontrol(obj.Figure,'Style','text','HorizontalAlignment','left','FontSize',fontSize);
            obj.Metric=uicontrol(obj.Figure,'Style','popupmenu','String',{'Map: RMS (uV)','Map: peak-to-peak (uV)','Map: missing (%)'}, ...
                'FontSize',fontSize,'Callback',@(~,~) obj.renderMap());
            obj.Sort=uicontrol(obj.Figure,'Style','popupmenu','String',{'Sort: channel','Sort: RMS','Sort: peak-to-peak','Sort: missing %'}, ...
                'FontSize',fontSize,'Callback',@(~,~) obj.renderTable());
            obj.Direction=uicontrol(obj.Figure,'Style','popupmenu','String',{'Ascending','Descending'}, ...
                'FontSize',fontSize,'Callback',@(~,~) obj.renderTable());
            obj.Table=uitable(obj.Figure,'ColumnName',{'Channel','Visible','RMS (uV)','P-P (uV)','Missing %','Finite signal'}, ...
                'ColumnEditable',false(1,6),'RowName',[],'FontSize',fontSize, ...
                'ColumnWidth',{65 55 85 85 80 145},'CellSelectionCallback',@(~,event) obj.selectRow(event));
            obj.Axes=axes('Parent',obj.Figure,'Units','pixels','FontSize',fontSize);
            hold(obj.Axes,'on'); grid(obj.Axes,'on');
            obj.Points=scatter(obj.Axes,NaN,NaN,65,0,'filled','ButtonDownFcn',@(src,event) obj.pickPoint(src,event));
            obj.MissingPoints=scatter(obj.Axes,NaN,NaN,65,[.6 .6 .6],'filled','ButtonDownFcn',@(src,event) obj.pickPoint(src,event));
            obj.Selection=plot(obj.Axes,NaN,NaN,'o','Color',[1 .4 0],'MarkerSize',13,'LineWidth',2,'HitTest','on','PickableParts','visible','ButtonDownFcn',@(~,~) obj.selectChannel([]));
            obj.Colorbar=colorbar(obj.Axes); colormap(obj.Axes,parula(256));
            obj.Figure.SizeChangedFcn=@(~,~) obj.resize(); obj.resize();
            obj.clear('No loaded signal window.');
        end
        function show(obj), obj.Figure.Visible='on'; figure(obj.Figure); end
        function refresh(obj,samples,key,info,coordinates,visibleChannels)
            if isempty(samples), obj.clear('No loaded signal window.'); return; end
            changed=isempty(obj.Statistics) || ~isequaln(key,obj.Key);
            if changed
                obj.Statistics=ce.processing.channelQuality(samples);
                obj.Key=key; obj.Computations=obj.Computations+1;
            end
            n=numel(obj.Statistics.channel); xy=nan(n,2);
            % Coordinates must be indexed by physical file channel. Partial
            % vectors retain their indices; invalid positions are not invented.
            if isstruct(coordinates) && all(isfield(coordinates,{'x','y'})) && ...
                    isnumeric(coordinates.x) && isnumeric(coordinates.y) && isreal(coordinates.x) && isreal(coordinates.y)
                count=min([n,numel(coordinates.x),numel(coordinates.y)]);
                % Accept both row and column coordinate vectors.
                xy(1:count,1)=reshape(coordinates.x(1:count),[],1);
                xy(1:count,2)=reshape(coordinates.y(1:count),[],1);
            end
            if ~changed && isequaln(xy,obj.Coordinates) && isequal(visibleChannels,obj.VisibleChannels) && strcmp(info,obj.Description)
                return
            end
            obj.Coordinates=xy; obj.VisibleChannels=visibleChannels; obj.Description=info;
            obj.Info.String=info;
            if ~isempty(obj.SelectedChannel) && obj.SelectedChannel>n, obj.SelectedChannel=[]; end
            obj.renderTable(); obj.renderMap(); obj.selectionStatus();
        end
        function clear(obj,message)
            obj.Statistics=[]; obj.Key=[]; obj.RowChannels=[]; obj.Coordinates=[]; obj.SelectedChannel=[];
            obj.Table.Data=cell(0,6); obj.Info.String=message; obj.Status.String='';
            set(obj.Points,'XData',NaN,'YData',NaN,'CData',0,'UserData',[]);
            set(obj.MissingPoints,'XData',NaN,'YData',NaN,'UserData',[]);
            set(obj.Selection,'XData',NaN,'YData',NaN); title(obj.Axes,'No signal');
        end
        function selectChannel(obj,channel,notify)
            if nargin<3, notify=true; end
            if isempty(channel)
                obj.SelectedChannel=[]; obj.selectionStatus();
                if notify, obj.Selected([]); end
                return
            end
            if isempty(obj.Statistics) || ~isscalar(channel) || ~ismember(channel,obj.Statistics.channel), return; end
            obj.SelectedChannel=channel; obj.selectionStatus(); if notify, obj.Selected(channel); end
        end
        function delete(obj)
            if obj.Deleting, return; end
            obj.Deleting=true; delete(obj.OwnerListener); delete(obj.FigureListener);
            if isgraphics(obj.Figure), delete(obj.Figure); end
        end
    end
    methods (Access=private)
        function close(obj)
            obj.Selected([]); delete(obj);
        end
        function resize(obj)
            bounds=getpixelposition(obj.Figure); w=max(540,bounds(3)); h=max(440,bounds(4));
            if bounds(3)~=w || bounds(4)~=h
                setpixelposition(obj.Figure,[bounds(1:2) w h]);
            end
            set(obj.Info,'Position',[12 max(1,h-65) max(1,w-24) 53]);
            set(obj.Status,'Position',[12 8 max(1,w-24) 38]);
            % Stack map below table on narrow windows; keep controls readable.
            if w<850
                tableHeight=max(60,(h-160)*.5); mapHeight=max(30,h-185-tableHeight);
                set(obj.Table,'Position',[12 92+mapHeight max(1,w-24) tableHeight]);
                set(obj.Axes,'Position',[65 90 max(30,w-160) max(30,mapHeight-45)]);
            else
                tableWidth=max(420,round(w*.56));
                set(obj.Table,'Position',[12 55 tableWidth max(30,h-155)]);
                set(obj.Axes,'Position',[tableWidth+75 100 max(30,w-tableWidth-170) max(30,h-220)]);
            end
            set(obj.Sort,'Position',[12 max(1,h-96) 165 25]);
            set(obj.Direction,'Position',[182 max(1,h-96) 115 25]);
            set(obj.Metric,'Position',[max(302,w-230) max(1,h-96) 218 25]);
        end
        function renderTable(obj)
            if isempty(obj.Statistics), return; end
            s=obj.Statistics; metrics=[s.channel,s.rms,s.peakToPeak,s.missingPercent];
            values=metrics(:,obj.Sort.Value); missing=~isfinite(values); values(missing)=0;
            if obj.Direction.Value==2, values=-values; end
            [~,order]=sortrows([missing,values,s.channel],[1 2 3]); obj.RowChannels=s.channel(order);
            labels=repmat({'Varying'},numel(order),1);
            labels(s.constant)={'Constant'}; labels(s.finiteCount==1)={'One finite sample'};
            labels(s.finiteCount==0)={'No finite samples'};
            obj.Table.Data=[num2cell(s.channel(order)),num2cell(ismember(s.channel(order),obj.VisibleChannels)), ...
                num2cell(s.rms(order)),num2cell(s.peakToPeak(order)),num2cell(s.missingPercent(order)),labels(order)];
        end
        function renderMap(obj)
            if isempty(obj.Statistics), return; end
            s=obj.Statistics; values=[s.rms,s.peakToPeak,s.missingPercent]; values=values(:,obj.Metric.Value);
            valid=all(isfinite(obj.Coordinates),2); finite=valid & isfinite(values); missing=valid & ~isfinite(values);
            set(obj.Points,'XData',obj.Coordinates(finite,1),'YData',obj.Coordinates(finite,2),'CData',values(finite),'UserData',s.channel(finite));
            set(obj.MissingPoints,'XData',obj.Coordinates(missing,1),'YData',obj.Coordinates(missing,2),'UserData',s.channel(missing));
            if any(finite)
                limits=[min(values(finite)),max(values(finite))];
                if limits(1)==limits(2), limits=limits+[-1 1]*max(1,abs(limits(1))*.01); end
                if obj.Metric.Value==3, limits=[0 100]; end
                caxis(obj.Axes,limits);
            else, caxis(obj.Axes,[0 1]); end
            obj.Colorbar.Label.String=obj.Metric.String{obj.Metric.Value}(6:end);
            if any(valid)
                x=obj.Coordinates(valid,1); y=obj.Coordinates(valid,2);
                px=max(1,(max(x)-min(x))*.1); py=max(1,(max(y)-min(y))*.1);
                xlim(obj.Axes,[min(x)-px max(x)+px]); ylim(obj.Axes,[min(y)-py max(y)+py]);
                % Independent axis scales keep broad, shallow probes legible.
                % Preserve coordinate values and explicitly label the scaling.
                daspect(obj.Axes,'auto');
                title(obj.Axes,{sprintf('Probe map (%d/%d placed)',sum(valid),numel(valid)), 'Independent x/y scales'},'FontWeight','normal');
            else
                title(obj.Axes,'No channel coordinates');
            end
            xlabel(obj.Axes,'x (session coordinates)'); ylabel(obj.Axes,'y (session coordinates)');
            obj.selectionStatus();
        end
        function selectRow(obj,event)
            if isempty(event.Indices), return; end
            row=event.Indices(1,1);
            if row<=numel(obj.RowChannels), obj.selectChannel(obj.RowChannels(row)); end
        end
        function pickPoint(obj,src,event)
            channels=src.UserData; if isempty(channels), return; end
            point=event.IntersectionPoint;
            bounds=getpixelposition(obj.Axes);
            dx=(src.XData-point(1))/diff(obj.Axes.XLim)*bounds(3);
            dy=(src.YData-point(2))/diff(obj.Axes.YLim)*bounds(4);
            [~,index]=min(dx.^2+dy.^2);
            channel=channels(index);
            if isequal(channel,obj.SelectedChannel), channel=[]; end
            obj.selectChannel(channel);
        end
        function selectionStatus(obj)
            set(obj.Selection,'XData',NaN,'YData',NaN);
            if isempty(obj.SelectedChannel)
                obj.Status.String='Select a channel to highlight its trace; click its map site again to clear.';
            else
                ch=obj.SelectedChannel;
                set(obj.Selection,'XData',obj.Coordinates(ch,1),'YData',obj.Coordinates(ch,2));
                if ismember(ch,obj.VisibleChannels), status='highlighted in the trace view';
                else, status='hidden by trace controls; enable it under Channels to see its trace'; end
                obj.Status.String=sprintf('Ch %d | %s',ch,status);
            end
        end
    end
end
