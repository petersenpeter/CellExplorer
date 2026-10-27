function [section,controls]=buildQualitySection(parent,settings,callback)
%BUILDQUALITYSECTION Open the linked, current-window channel measurements.
section=ce.ui.layout.RowSection(parent,'Channel quality',settings.fontsize);
controls.open=section.addControl('open','pushbutton','String','Inspect current window','Callback',callback);
section.addControl('help','text','String','Channel table and probe map', ...
    'HorizontalAlignment','left','TooltipString','Uses loaded, unfiltered samples. Updates as you navigate; no recording-wide scan.');
end
