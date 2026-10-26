function [section,controls]=buildInstantaneousSection(parent,settings,callback)
%BUILDINSTANTANEOUSSECTION Plot choices and labeled channel/filter settings.
section=ce.ui.layout.RowSection(parent,'Instantaneous metrics',settings.fontsize);
controls.main=section.Panel;
options=section.addControls('plots',{
    {'Style','checkbox','String','Power','Value',0,'Callback',callback}, ...
    {'Style','checkbox','String','Phase','Value',0,'Callback',callback}, ...
    {'Style','checkbox','String','Signal','Value',0,'Callback',callback}});
controls.showPower=options(1); controls.showPhase=options(2); controls.showSignal=options(3);
controls.channel=section.addField('channel','Channel','edit','String',num2str(settings.instantaneousMetrics.channel),'Callback',callback);
controls.lowerBand=section.addField('lowerBand','Low frequency (Hz)','edit', ...
    'String',num2str(settings.instantaneousMetrics.lowerBand),'Callback',callback,'TooltipString','Lower frequency boundary (Hz)');
controls.higherBand=section.addField('higherBand','High frequency (Hz)','edit', ...
    'String',num2str(settings.instantaneousMetrics.higherBand),'Callback',callback,'TooltipString','Higher frequency boundary (Hz)');
end
