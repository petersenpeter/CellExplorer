function [section,controls]=buildRMSSection(parent,settings,callback)
%BUILDRMSSECTION RMS inset settings retain the existing filtering callback.
section=ce.ui.layout.RowSection(parent,'RMS noise inset',settings.fontsize);
controls.main=section.Panel;
controls.showRMSnoiseInset=section.addControl('show','checkbox','String','Show plot inset','Value',0,'Callback',callback);
controls.filter=section.addField('filter','Filter','popupmenu', ...
    'String',{'No filter','Ephys filter','Custom filter'},'Value',settings.plotRMSnoise_apply_filter,'Callback',callback);
controls.lowerBand=section.addField('lowerBand','Lower filter (Hz)','edit', ...
    'String',num2str(settings.plotRMSnoise_lowerBand),'Callback',callback,'TooltipString','Lower frequency boundary (Hz)');
controls.higherBand=section.addField('higherBand','Higher filter (Hz)','edit', ...
    'String',num2str(settings.plotRMSnoise_higherBand),'Callback',callback,'TooltipString','Higher frequency boundary (Hz)');
end
