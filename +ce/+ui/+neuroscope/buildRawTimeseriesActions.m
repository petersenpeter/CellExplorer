function [section,controls]=buildRawTimeseriesActions(parent,settings,callbacks)
%BUILDRAWTIMESERIESACTIONS Raw recording actions independent of table height.
section=ce.ui.layout.RowSection(parent,'Raw time series controls',settings.fontsize);
controls.main=section.Panel;
items=section.addControls('actions',{
    {'Style','checkbox','String','Below traces','Value',0,'Callback',callbacks.showTimeseriesBelowTrace,'KeyPressFcn',callbacks.keyPress,'TooltipString','Show time series data below traces'}, ...
    {'Style','pushbutton','String','Metadata','Callback',callbacks.editIntanMeta,'KeyPressFcn',callbacks.keyPress,'TooltipString','Edit session metadata'}});
controls.showTimeseriesBelowTrace=items(1); controls.metadata=items(2);
end
