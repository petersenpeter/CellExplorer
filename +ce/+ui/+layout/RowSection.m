classdef RowSection < handle
    %ROWSECTION Content-sized classic controls, arranged in reusable rows.
    % Add/remove/hide rows without changing the parent section or scroll height.
    properties (SetAccess=private)
        Panel
        Body
        PreferredHeight = 1
    end
    properties (Access=private)
        Rows = struct('id',{},'grid',{},'controls',{},'label',{},'visible',{},'kind',{},'lines',{})
        Busy = false
        FontSize = 10
    end
    events
        HeightChanged
        CollapsedChanged
    end
    methods
        function obj=RowSection(parent,title,fontSize)
            if nargin>=3, obj.FontSize=fontSize; end
            obj.Panel=uix.BoxPanel('Parent',parent,'Title',title,'FontSize',obj.FontSize, ...
                'Padding',0,'MinimizeFcn',@(~,~) obj.setCollapsed(~obj.Panel.Minimized));
            obj.Body=uix.VBox('Parent',obj.Panel,'Padding',4,'Spacing',0);
            obj.Panel.SizeChangedFcn=@(~,~) obj.refresh();
            obj.Panel.DeleteFcn=@(~,~) delete(obj);
            obj.refresh();
        end
        function control=addField(obj,id,label,style,varargin)
            controls=obj.addRow(id,{'Style','text','String',label,'HorizontalAlignment','left'}, ...
                [{'Style',style},varargin]);
            control=controls(2);
        end
        function controls=addRow(obj,id,leftProperties,rightProperties)
            controls=obj.createRow(id,{leftProperties,rightProperties},'pair');
        end
        function control=addControl(obj,id,style,varargin)
            control=obj.createRow(id,{[{'Style',style},varargin]},'group');
        end
        function control=addTextArea(obj,id,minimumLines,varargin)
            validateattributes(minimumLines,{'numeric'},{'scalar','integer','positive','finite'});
            control=obj.createRow(id,{{'Style','edit','Min',0,'Max',2,varargin{:}}},'group',minimumLines);
        end
        function controls=addControls(obj,id,properties)
            % Standard uicontrol property lists, arranged as an equal-width group.
            controls=obj.createRow(id,properties,'group');
        end
        function controls=addButtons(obj,id,properties)
            % Each cell supplies one button's normal uicontrol properties.
            properties=cellfun(@(item) [{'Style','pushbutton'},item],properties,'UniformOutput',false);
            controls=obj.createRow(id,properties,'group');
        end
        function setRowVisible(obj,id,visible)
            validateattributes(visible,{'logical'},{'scalar'});
            index=obj.rowIndex(id); obj.Rows(index).visible=visible;
            obj.Rows(index).grid.Visible=onOff(visible);
            obj.refresh();
        end
        function removeRow(obj,id)
            index=obj.rowIndex(id); grid=obj.Rows(index).grid;
            obj.Busy=true; mutation=onCleanup(@() obj.unlock()); %#ok<NASGU>
            obj.Rows(index)=[]; delete(grid);
            clear mutation
            obj.refresh();
        end
        function setCollapsed(obj,collapsed)
            validateattributes(collapsed,{'logical'},{'scalar'});
            changed=obj.Panel.Minimized~=collapsed;
            obj.Panel.Minimized=collapsed; obj.refresh();
            if changed, notify(obj,'CollapsedChanged'); end
        end
        function setFontSize(obj,value)
            validateattributes(value,{'numeric'},{'scalar','finite','positive'});
            obj.Busy=true; mutation=onCleanup(@() obj.unlock()); %#ok<NASGU>
            obj.FontSize=value; obj.Panel.FontSize=value;
            for row=obj.Rows, set(row.controls,'FontSize',value); end
            clear mutation
            obj.refresh();
        end
        function value=isUpdating(obj)
            % Ancestor bindings must not resize us during title/row creation.
            value=obj.Busy;
        end
        function refresh(obj)
            if obj.Busy || ~isgraphics(obj.Panel) || ~isgraphics(obj.Body), return; end
            obj.Busy=true; cleanup=onCleanup(@() obj.unlock()); %#ok<NASGU>
            bounds=getpixelposition(obj.Panel);
            width=max(1,bounds(3)-2*obj.Panel.BorderWidth-2*obj.Body.Padding-4);
            heights=zeros(1,numel(obj.Rows));
            for index=1:numel(obj.Rows)
                row=obj.Rows(index);
                if ~row.visible, continue; end
                controls=row.controls;
                if ~isempty(row.label), controls(1).String=row.label; end
                height=max(26,ceil(max([controls.FontSize])*1.7*row.lines+8));
                if strcmp(row.kind,'group')
                    minimum=32;
                    for control=controls
                        extra=20; if strcmp(control.Style,'checkbox'), extra=28; end
                        minimum=max(minimum,control.Extent(3)+extra);
                    end
                    count=numel(controls);
                    if count*minimum+(count-1)*row.grid.Spacing<=width || count==1
                        row.grid.Widths=-ones(1,count); row.grid.Heights=height;
                        heights(index)=height+2*row.grid.Padding;
                    else
                        row.grid.Widths=-1; row.grid.Heights=height*ones(1,count);
                        heights(index)=count*height+(count-1)*row.grid.Spacing+2*row.grid.Padding;
                    end
                    continue
                end
                leftWidth=controls(1).Extent(3)+8;
                if strcmp(controls(1).Style,'checkbox'), leftWidth=leftWidth+20; end
                rightWidth=80;
                if strcmp(controls(2).Style,'checkbox'), rightWidth=controls(2).Extent(3)+28; end
                if strcmp(controls(2).Style,'popupmenu'), rightWidth=110; end
                if leftWidth+rightWidth+row.grid.Spacing <= width
                    row.grid.Widths=[leftWidth -1]; row.grid.Heights=height;
                    heights(index)=height+2*row.grid.Padding;
                else
                    labelHeight=height;
                    if ~isempty(row.label)
                        wrapLabel(controls(1),row.label,width);
                        labelHeight=max(height,controls(1).Extent(4)+4);
                    end
                    row.grid.Widths=-1; row.grid.Heights=[labelHeight height];
                    heights(index)=labelHeight+height+row.grid.Spacing+2*row.grid.Padding;
                end
            end
            obj.Body.Heights=heights;
            titleHeight=obj.Panel.TitleHeight+2*obj.Panel.BorderWidth;
            preferred=titleHeight;
            if ~obj.Panel.Minimized, preferred=preferred+sum(heights)+2*obj.Body.Padding; end
            if preferred~=obj.PreferredHeight
                obj.PreferredHeight=preferred;
                notify(obj,'HeightChanged');
            end
        end
        function delete(obj)
            if isgraphics(obj.Panel)
                obj.Panel.DeleteFcn=[]; obj.Panel.SizeChangedFcn=[]; obj.Panel.MinimizeFcn=[];
                delete(obj.Panel);
            end
        end
    end
    methods (Access=private)
        function controls=createRow(obj,id,properties,kind,lines)
            if nargin<5, lines=1; end
            id=char(id);
            if any(strcmp({obj.Rows.id},id))
                error('ce:ui:DuplicateRow','Row ID already exists: %s.',id);
            end
            if isempty(properties), error('ce:ui:EmptyRow','A row needs at least one control.'); end
            obj.Busy=true; mutation=onCleanup(@() obj.unlock()); %#ok<NASGU>
            grid=uix.Grid('Parent',obj.Body,'Padding',2,'Spacing',4);
            controls=gobjects(1,numel(properties));
            try
                for index=1:numel(properties)
                    controls(index)=uicontrol('Parent',grid,'FontUnits','points','FontSize',obj.FontSize,properties{index}{:});
                end
            catch exception
                delete(grid); rethrow(exception);
            end
            label='';
            if strcmp(kind,'pair') && strcmp(controls(1).Style,'text'), label=controls(1).String; end
            obj.Rows(end+1)=struct('id',id,'grid',grid,'controls',controls,'label',{label},'visible',true,'kind',kind,'lines',lines);
            clear mutation
            obj.refresh();
        end
        function index=rowIndex(obj,id)
            index=find(strcmp({obj.Rows.id},char(id)),1);
            if isempty(index), error('ce:ui:UnknownRow','Unknown row ID: %s.',char(id)); end
        end
        function unlock(obj)
            obj.Busy=false;
        end
    end
end
function value=onOff(flag)
if flag, value='on'; else, value='off'; end
end
function wrapLabel(control,label,width)
% Measure candidate lines using the actual font, without additional controls.
if iscell(label), label=strjoin(label,' '); end
words=regexp(char(label),'\s+','split'); lines={}; line='';
for index=1:numel(words)
    candidate=strtrim([line,' ',words{index}]); control.String=candidate;
    if control.Extent(3)>width && ~isempty(line)
        lines{end+1}=line; line=words{index}; %#ok<AGROW>
    else
        line=candidate;
    end
end
control.String=[lines,{line}];
end
