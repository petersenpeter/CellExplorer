classdef SessionPreview < handle
    %SESSIONPREVIEW Lazy embedded draft review, with navigation back to editors.
    properties (SetAccess=private)
        Panel
        Summary
        Target
        Status
        Refresh
        Groups
        ShowBad
        BadSites
        Issues
        ProbeAxes
        EpochAxes
        Probe
        Model = []
        Checks = []
        RenderUpdates = 0
    end
    properties (Access=private)
        Navigate
        Listener
    end
    methods
        function obj=SessionPreview(parent,refresh,navigate)
            obj.Panel=uipanel('Parent',parent,'Units','normalized','Position',[0 0 1 1],'BorderType','none');
            obj.Navigate=navigate;
            obj.Summary=uicontrol(obj.Panel,'Style','text','HorizontalAlignment','left','FontSize',10);
            obj.Target=uicontrol(obj.Panel,'Style','text','HorizontalAlignment','left','FontSize',10);
            obj.Status=uicontrol(obj.Panel,'Style','text','HorizontalAlignment','left','FontSize',10);
            obj.Refresh=uicontrol(obj.Panel,'Style','pushbutton','String','Refresh draft','Callback',refresh);
            obj.Groups=uicontrol(obj.Panel,'Style','popupmenu','String',{'Electrode groups','Spike groups'},'Callback',@(~,~) obj.drawProbe());
            obj.ShowBad=uicontrol(obj.Panel,'Style','checkbox','String','Bad: red rings','Value',1,'Callback',@(~,~) obj.drawProbe());
            obj.Issues=uitable(obj.Panel,'RowName',[],'ColumnName',{'Level','Field / location','Details'}, ...
                'ColumnEditable',[false false false],'ColumnWidth',{65 185 420},'FontSize',10, ...
                'CellSelectionCallback',@(~,event) obj.selectIssue(event));
            obj.ProbeAxes=axes('Parent',obj.Panel,'Units','pixels','FontSize',9);
            obj.EpochAxes=axes('Parent',obj.Panel,'Units','pixels','FontSize',9);
            obj.Panel.SizeChangedFcn=@(~,~) obj.resize();
            obj.Listener=addlistener(obj.Panel,'ObjectBeingDestroyed',@(~,~) delete(obj));
            obj.resize();
        end
        function update(obj,model,target)
            if isequaln(obj.Model,model) && isgraphics(obj.Probe)
                obj.Target.String=['Save target: ',target]; obj.Target.TooltipString=target;
                return
            end
            obj.RenderUpdates=obj.RenderUpdates+1;
            selected='';
            if ~isempty(obj.Model) && obj.Groups.Value>2
                selected=obj.Model.annotations(obj.Groups.Value-2).path;
            end
            labels={'Electrode groups','Spike groups'};
            for k=1:numel(model.annotations)
                a=model.annotations(k); prefix='Region';
                if startsWith(a.path,'channelTags.'), prefix='Tag'; end
                labels{end+1}=sprintf('%s: %s (%d)',prefix,a.name,numel(a.channels)); %#ok<AGROW>
            end
            value=min(obj.Groups.Value,2);
            if ~isempty(selected)
                match=find(strcmp({model.annotations.path},selected),1);
                value=1; if ~isempty(match), value=match+2; end
            end
            set(obj.Groups,'Value',1,'String',labels,'TooltipString', ...
                'Color by group, or highlight one region/tag. Assignments include explicit channels and electrode groups.');
            obj.Groups.Value=value;
            obj.ShowBad.String=sprintf('Bad: red rings (%d)',numel(model.badChannels));
            obj.ShowBad.TooltipString=sprintf('%d Bad channels; %d without finite coordinates. Click a ring to edit the Bad tag.', ...
                numel(model.badChannels),sum(~ismember(model.badChannels,model.probe.ids)));
            obj.Model=model; obj.Summary.String=model.summary;
            obj.Target.String=['Save target: ',target]; obj.Target.TooltipString=target;
            obj.showReport(model.report); obj.drawProbe(); obj.drawEpochs();
        end
        function invalid(obj,exception)
            obj.Model=[]; obj.Summary.String='Preview unavailable: correct the draft field below, then refresh.';
            obj.Target.String='Save target not resolved from the invalid draft.'; obj.Target.TooltipString='';
            cla(obj.ProbeAxes); cla(obj.EpochAxes); obj.Probe=[]; obj.BadSites=[];
            set(obj.Groups,'Value',1,'String',{'Electrode groups','Spike groups'});
            obj.ShowBad.String='Bad: red rings'; obj.ShowBad.TooltipString='';
            title(obj.ProbeAxes,'Draft could not be parsed'); title(obj.EpochAxes,'Draft could not be parsed');
            path=regexp(exception.message,'^[^:]+(?=:)','match','once');
            if isempty(path), path='session'; end
            check=struct('code','DraftParse','path',path,'severity','error','message',exception.message);
            obj.showReport(ce.data.validationReport(check));
        end
        function delete(obj)
            delete(obj.Listener);
        end
    end
    methods (Access=private)
        function resize(obj)
            bounds=getpixelposition(obj.Panel); w=max(1,bounds(3)); h=max(1,bounds(4));
            plotHeight=max(150,round(h*.33)); tableHeight=max(50,h-plotHeight-205);
            set(obj.Summary,'Position',[8 max(1,h-78) max(1,w-16) 72]);
            set(obj.Target,'Position',[8 max(1,h-112) max(1,w-16) 30]);
            set(obj.Refresh,'Position',[8 max(1,h-144) 120 27]);
            set(obj.Groups,'Position',[138 max(1,h-144) 180 27]);
            set(obj.ShowBad,'Position',[328 max(1,h-144) 185 27]);
            set(obj.ProbeAxes,'Position',[58 tableHeight+95 max(40,w*.43-65) plotHeight-77]);
            set(obj.EpochAxes,'Position',[w*.53+28 tableHeight+95 max(40,w*.47-55) plotHeight-77]);
            set(obj.Status,'Position',[8 tableHeight+30 max(1,w-16) 30]);
            set(obj.Issues,'Position',[8 8 max(1,w-16) tableHeight+16]);
        end
        function showReport(obj,report)
            obj.Checks=[report.errors,report.warnings]; rows=cell(numel(obj.Checks),3);
            for k=1:numel(obj.Checks), rows(k,:)={obj.Checks(k).severity,obj.Checks(k).path,obj.Checks(k).message}; end
            obj.Issues.Data=rows;
            obj.Status.String=sprintf('%d errors, %d warnings. Select an issue to open its editor.',numel(report.errors),numel(report.warnings));
        end
        function selectIssue(obj,event)
            if isempty(event.Indices), return; end
            row=event.Indices(1,1); if row<=numel(obj.Checks), obj.Navigate(obj.Checks(row).path); end
        end
        function drawProbe(obj)
            if isempty(obj.Model), return; end
            cla(obj.ProbeAxes); hold(obj.ProbeAxes,'on'); model=obj.Model; ids=model.probe.ids;
            membership=zeros(size(ids));
            if obj.Groups.Value<=2
                groups=model.groups{obj.Groups.Value};
                for k=1:numel(groups)
                    if isnumeric(groups{k}), membership(ismember(ids,groups{k}) & membership==0)=k; end
                end
                palette=[.6 .6 .6;lines(max(1,numel(groups)))];
                heading={sprintf('%d placed channels',numel(ids)),'Independent x/y scales; click to edit group'};
            else
                a=model.annotations(obj.Groups.Value-2); membership=double(ismember(ids,a.channels));
                palette=[.7 .7 .7;.1 .45 .8];
                heading={sprintf('%s: %d/%d sites placed',a.name,sum(membership),numel(a.channels)), ...
                    'Blue: assigned; independent x/y scales'};
            end
            obj.Probe=scatter(obj.ProbeAxes,model.probe.x,model.probe.y,40,palette(membership+1,:),'filled', ...
                'UserData',ids,'ButtonDownFcn',@(~,event) obj.selectSite(event));
            obj.BadSites=[];
            if obj.ShowBad.Value
                bad=ismember(ids,model.badChannels);
                obj.BadSites=scatter(obj.ProbeAxes,model.probe.x(bad),model.probe.y(bad),105, ...
                    'MarkerEdgeColor',[.8 0 0],'LineWidth',1.5,'UserData',ids(bad), ...
                    'ButtonDownFcn',@(~,~) obj.Navigate('channelTags.Bad'));
            end
            xlabel(obj.ProbeAxes,'x (um)'); ylabel(obj.ProbeAxes,'y (um)'); grid(obj.ProbeAxes,'on');
            title(obj.ProbeAxes,heading,'Interpreter','none');
            if isempty(ids)
                title(obj.ProbeAxes,'No finite channel coordinates');
            else
                x=model.probe.x; y=model.probe.y;
                dx=max(1,.08*(max(x)-min(x))); dy=max(1,.08*(max(y)-min(y)));
                xlim(obj.ProbeAxes,[min(x)-dx max(x)+dx]); ylim(obj.ProbeAxes,[min(y)-dy max(y)+dy]);
            end
        end
        function selectSite(obj,event)
            if isempty(obj.Model.probe.ids), return; end
            point=event.IntersectionPoint; b=getpixelposition(obj.ProbeAxes);
            distance=((obj.Model.probe.x-point(1))/diff(obj.ProbeAxes.XLim)*b(3)).^2+ ...
                ((obj.Model.probe.y-point(2))/diff(obj.ProbeAxes.YLim)*b(4)).^2;
            [~,index]=min(distance); channel=obj.Model.probe.ids(index);
            if obj.Groups.Value>2
                a=obj.Model.annotations(obj.Groups.Value-2);
                if ismember(channel,a.channels), obj.Navigate(a.path);
                else, obj.Navigate('extracellular.chanCoords'); end
                return
            end
            names={'electrodeGroups','spikeGroups'}; groups=obj.Model.groups{obj.Groups.Value};
            group=find(cellfun(@(values) isnumeric(values) && any(values(:)==channel),groups),1);
            if isempty(group), path='extracellular.chanCoords';
            else, path=sprintf('extracellular.%s.channels{%d}',names{obj.Groups.Value},group); end
            obj.Navigate(path);
        end
        function drawEpochs(obj)
            cla(obj.EpochAxes); hold(obj.EpochAxes,'on'); epochs=obj.Model.epochs;
            set(obj.EpochAxes,'XLimMode','auto','YTickMode','auto','YTickLabelMode','auto');
            for k=1:numel(epochs)
                e=epochs(k); color=[.2 .5 .75]; if e.overlap, color=[.9 .45 .1]; end
                patch(obj.EpochAxes,[e.start e.stop e.stop e.start],[k-.32 k-.32 k+.32 k+.32],color, ...
                    'EdgeColor','none','ButtonDownFcn',@(~,~) obj.Navigate(sprintf('epochs{%d}',e.row)));
            end
            if ~isempty(obj.Model.duration)
                line(obj.EpochAxes,[obj.Model.duration obj.Model.duration],[0 max(1,numel(epochs))+1], ...
                    'Color','k','LineStyle','--','HitTest','off');
            end
            if isempty(epochs)
                title(obj.EpochAxes,'No valid epoch intervals');
            else
                title(obj.EpochAxes,{'Epoch rows (seconds)','Orange: overlap; dashed: duration'});
                if numel(epochs)<=12
                    set(obj.EpochAxes,'YTick',1:numel(epochs),'YTickLabel',arrayfun(@(e) num2str(e.row),epochs,'UniformOutput',false));
                end
                ylim(obj.EpochAxes,[0 numel(epochs)+1]);
            end
            xlabel(obj.EpochAxes,'Time (s)'); ylabel(obj.EpochAxes,'Row'); grid(obj.EpochAxes,'on');
        end
    end
end
