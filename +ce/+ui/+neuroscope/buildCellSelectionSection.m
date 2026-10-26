function [section,controls]=buildCellSelectionSection(parent,settings,callbacks)
%BUILDCELLSELECTIONSECTION Measured controls retaining the existing viewer callbacks.
section=ce.ui.layout.RowSection(parent,'Cell selection',settings.fontsize);
controls.main=section.Panel;
buttons=section.addButtons('selection',{
    {'String','All','Callback',callbacks.metricsButtons,'KeyPressFcn',callbacks.keyPress,'TooltipString','Show all cells'}, ...
    {'String','None','Callback',callbacks.metricsButtons,'KeyPressFcn',callbacks.keyPress,'TooltipString','Hide all cells'}, ...
    {'String','Metrics','Callback',callbacks.metricsButtons,'KeyPressFcn',callbacks.keyPress,'TooltipString','Show table with metrics'}});
controls.all=buttons(1); controls.none=buttons(2); controls.metrics=buttons(3);
end
