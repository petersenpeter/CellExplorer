function accepted=reviewSessionChanges(before,candidate,label)
%REVIEWSESSIONCHANGES Modal review; closing/canceling never accepts a draft.
accepted=false; changes=ce.data.sessionChanges(before,candidate);
fig=dialog('Name','Review session changes','Tag','ceSessionImportReview', ...
    'Position',[100 100 900 520],'Resize','on','CloseRequestFcn',@cancel);
cleanup=onCleanup(@() closeFigure(fig)); %#ok<NASGU>
uicontrol(fig,'Style','text','Units','normalized','Position',[.02 .87 .96 .11], ...
    'HorizontalAlignment','left','String',sprintf('%s\n%d changed fields. Apply updates the draft; Save writes the session file.',label,size(changes,1)));
table=uitable(fig,'Units','normalized','Position',[.02 .28 .96 .58], ...
    'ColumnName',{'Field','Current draft','Imported value'},'ColumnWidth',{230 290 290}, ...
    'RowName',[],'Data',changes,'ColumnEditable',[false false false],'CellSelectionCallback',@select);
detail=uicontrol(fig,'Style','edit','Units','normalized','Position',[.02 .09 .96 .17], ...
    'Min',0,'Max',2,'Enable','inactive','HorizontalAlignment','left', ...
    'String','Select a row to inspect its values. Large arrays are summarized; comparison includes every value.');
apply=uicontrol(fig,'Style','pushbutton','String','Apply to draft','Tag','ceApplyImport', ...
    'Units','normalized','Position',[.64 .015 .16 .055],'Callback',@accept);
uicontrol(fig,'Style','pushbutton','String','Cancel','Tag','ceCancelImport', ...
    'Units','normalized','Position',[.82 .015 .16 .055],'Callback',@cancel);
if isempty(changes), apply.Enable='off'; detail.String='The import makes no changes.'; end
movegui(fig,'center'); uiwait(fig);
    function accept(~,~), accepted=true; delete(fig); end
    function cancel(~,~), delete(fig); end
    function select(~,event)
        if isempty(event.Indices), return; end
        row=event.Indices(1,1);
        detail.String=sprintf('%s\nCurrent: %s\nImported: %s',table.Data{row,:});
    end
end
function closeFigure(fig)
if isgraphics(fig), delete(fig); end
end
