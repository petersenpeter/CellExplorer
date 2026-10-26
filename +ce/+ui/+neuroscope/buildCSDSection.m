function [section,controls]=buildCSDSection(parent,settings,callback)
%BUILDCSDSECTION Current source density controls with measured height.
section=ce.ui.layout.RowSection(parent,'Current Source Density',settings.fontsize);
controls.main=section.Panel;
controls.showCSD=section.addControl('show','checkbox','String','Show CSD', ...
    'Value',0,'Callback',callback,'TooltipString','Show Current Source Density');
end
