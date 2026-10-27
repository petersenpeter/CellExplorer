function exportTraceView(traceAxes,file)
%EXPORTTRACEVIEW Export trace axes and visible shared insets without UI chrome.
% Work on hidden copies so export never changes live size, units or renderers.
[~,~,extension]=fileparts(file);
assert(ismember(lower(extension),{'.png','.pdf'}),'ce:ui:ExportFormat','Use PNG or PDF.');
bounds=getpixelposition(traceAxes); padding=40;
background=traceAxes.Color;
if ischar(background), background=ancestor(traceAxes,'figure').Color; end
fig=figure('Visible','off','Color',background,'Units','pixels', ...
    'Position',[1 1 bounds(3:4)+2*padding],'InvertHardcopy','off','PaperPositionMode','auto');
cleanup=onCleanup(@() delete(fig)); %#ok<NASGU>
copyAxes(traceAxes);
entries=getappdata(traceAxes,'ceInsetViews');
for k=1:numel(entries)
    if isvalid(entries{k})
        handles=entries{k}.exportHandles();
        if ~isempty(handles), copyAxes(handles); end
    end
end
drawnow;
if strcmpi(extension,'.png'), print(fig,file,'-dpng','-r200');
else, print(fig,file,'-dpdf','-painters','-bestfit'); end
    function copyAxes(handles)
        copies=copyobj(handles,fig);
        for j=1:numel(handles)
            set(copies(j),'Units','pixels','Position',getpixelposition(handles(j))+[padding-bounds(1),padding-bounds(2),0,0]);
            uistack(copies(j),'top');
        end
        % Copied callbacks must never reach back into the live viewer on cleanup.
        objects=findall(fig);
        for object=objects(:)'
            if isprop(object,'DeleteFcn'), object.DeleteFcn=[]; end
            if isprop(object,'ButtonDownFcn'), object.ButtonDownFcn=[]; end
        end
    end
end
