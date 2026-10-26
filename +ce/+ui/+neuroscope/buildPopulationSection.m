function [section,controls]=buildPopulationSection(parent,settings,callbacks)
%BUILDPOPULATIONSECTION Measured controls retaining the existing viewer callbacks.
section=ce.ui.layout.RowSection(parent,'Population dynamics',settings.fontsize);
controls.main=section.Panel;
controls.populationRate=section.addControls('show',{{'Style', 'checkbox','String','Show population rate', 'value', 0,  'Callback',callbacks.tooglePopulationRate,'HorizontalAlignment','left'}});
controls.populationRateWindow=section.addField('populationRateWindow','Bin size (s)','Edit', 'String', num2str(settings.populationRateWindow),  'Callback',callbacks.tooglePopulationRate,'HorizontalAlignment','center','tooltip','Binsize (seconds)');
controls.populationRateSmoothing=section.addField('populationRateSmoothing','Smoothing (bins)','Edit', 'String', num2str(settings.populationRateSmoothing),  'Callback',callbacks.tooglePopulationRate,'HorizontalAlignment','center','tooltip','Gaussian smoothing width (bins)');
end
