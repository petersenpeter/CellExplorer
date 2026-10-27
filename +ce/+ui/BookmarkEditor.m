classdef BookmarkEditor < handle
    %BOOKMARKEDITOR Session draft table; persistence belongs to the host editor.
    properties (SetAccess=private)
        Table
        Add
        Remove
        Status
    end
    properties (Access=private)
        Present = false
        Edited = false
        InvalidSource = ''
    end
    methods
        function obj=BookmarkEditor(parent)
            box=uix.VBox('Parent',parent,'Padding',6,'Spacing',6);
            uicontrol(box,'Style','text','String','Named positions in seconds from recording start.', ...
                'HorizontalAlignment','left');
            obj.Table=uitable(box,'Data',cell(0,3),'ColumnName',{'Remove','Name','Time (s)'}, ...
                'ColumnWidth',{60 300 110},'ColumnEditable',[true true true], ...
                'ColumnFormat',{'logical','char','numeric'},'RowName',[], ...
                'CellEditCallback',@(~,event) obj.edited(event));
            buttons=uix.HBox('Parent',box,'Spacing',6);
            obj.Add=uicontrol(buttons,'Style','pushbutton','String','Add bookmark','Callback',@(~,~) obj.add());
            obj.Remove=uicontrol(buttons,'Style','pushbutton','String','Remove checked','Callback',@(~,~) obj.remove());
            buttons.Widths=[130 140];
            obj.Status=uicontrol(box,'Style','text','String','','HorizontalAlignment','left');
            box.Heights=[25 -1 30 45];
        end
        function setSession(obj,session)
            obj.Present=isfield(session,'bookmarks'); obj.Edited=false; obj.InvalidSource='';
            entries=struct('name',{},'time',{});
            if obj.Present, entries=session.bookmarks; end
            try
                ce.data.validateBookmarks(entries);
                rows=cell(numel(entries),3);
                for k=1:numel(entries), rows(k,:)={false,char(entries(k).name),entries(k).time}; end
                obj.Table.Data=rows; set([obj.Add obj.Remove],'Enable','on'); obj.Table.Enable='on';
                obj.Status.String='Apply & Close returns edits. Save writes the session file.';
            catch exception
                obj.InvalidSource=exception.message; obj.Table.Data=cell(0,3);
                obj.Table.Enable='off'; set([obj.Add obj.Remove],'Enable','off');
                obj.Status.String=['Cannot edit stored bookmarks: ',exception.message];
            end
        end
        function session=applyTo(obj,session)
            entries=obj.entries();
            if obj.Present || obj.Edited, session.bookmarks=entries; end
        end
    end
    methods (Access=private)
        function entries=entries(obj)
            assert(isempty(obj.InvalidSource),'ce:ui:InvalidBookmarks','%s',obj.InvalidSource);
            rows=obj.Table.Data; entries=struct('name',{},'time',{});
            for k=1:size(rows,1), entries(k)=struct('name',rows{k,2},'time',rows{k,3}); end
            ce.data.validateBookmarks(entries);
        end
        function edited(obj,event)
            if event.Indices(2)==1, return; end
            obj.Edited=true;
            try
                obj.entries(); obj.Status.String='Unsaved bookmark edits. Use Apply & Close or Save.';
            catch exception
                obj.Status.String=exception.message;
            end
        end
        function add(obj)
            rows=obj.Table.Data; number=1; name='Bookmark 1';
            while any(strcmpi(name,rows(:,2)))
                number=number+1; name=sprintf('Bookmark %d',number);
            end
            rows(end+1,:)={false,name,0}; obj.Table.Data=rows;
            obj.edited(struct('Indices',[size(rows,1) 2]));
        end
        function remove(obj)
            rows=obj.Table.Data;
            if isempty(rows) || ~any([rows{:,1}]), return; end
            rows(logical([rows{:,1}]),:)=[]; obj.Table.Data=rows;
            obj.edited(struct('Indices',[1 2]));
        end
    end
end
