function [section,controls]=buildTimeseriesActions(parent,settings,callbacks)
%BUILDTIMESERIESACTIONS Measured action rows preserving callback-dispatch strings.
section=ce.ui.layout.RowSection(parent,'Time series controls',settings.fontsize);
controls.main=section.Panel;
buttons=section.addButtons('actions',{
    {'String','Plot full timeseries','Callback',callbacks.plotTimeSeries,'KeyPressFcn',callbacks.keyPress,'TooltipString','Show full trace in separate figure'}});
controls.plot=buttons(1);
end
