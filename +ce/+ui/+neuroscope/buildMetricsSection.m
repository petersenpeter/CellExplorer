function [section,controls]=buildMetricsSection(parent,settings,callbacks)
%BUILDMETRICSSECTION Measured controls retaining the existing viewer callbacks.
section=ce.ui.layout.RowSection(parent,'Cell metrics (*.cell_metrics.cellinfo.mat)',settings.fontsize);
controls.main=section.Panel;
pair=section.addControls('use',{
    {'Style', 'checkbox','String','Use metrics', 'value', 0,  'Callback',callbacks.toggleMetrics,'HorizontalAlignment','left'}, ...
    {'Style','pushbutton','String','Group data','Callback',callbacks.defineGroupData,'KeyPressFcn', callbacks.keyPress,'tooltip','Filter and highlight by groups','Enable','off'}});
controls.useMetrics=pair(1);
controls.defineGroupData=pair(2);
controls.groupMetric=section.addField('groupMetric','Color groups','popup', 'String', {''}, 'HorizontalAlignment','left','Enable','off','Callback',callbacks.setGroupMetric);
controls.sortingMetric=section.addField('sortingMetric','Sorting','popup', 'String', {''}, 'HorizontalAlignment','left','Enable','off','Callback',callbacks.setSortingMetric);
controls.textFilter=section.addField('textFilter','Filter','edit', 'String','','HorizontalAlignment','left','Callback',callbacks.filterCellsByText,'Enable','off','tooltip',sprintf('Search across cell metrics\nString fields: "CA1" or "Interneuro"\nNumeric fields: ".firingRate > 10" or ".cv2 < 0.5" (==,>,<,~=) \nCombine with AND // OR operators (&,|) \nEaxmple: ".firingRate > 10 & CA1"\nFilter by parent brain regions as well, fx: ".brainRegion HIP"\nMake sure to include  spaces between fields and operators' ));
end
