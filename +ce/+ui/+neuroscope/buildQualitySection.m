function [section,controls]=buildQualitySection(parent,settings,callback,insetCallback,analysisCallback)
%BUILDQUALITYSECTION Open the linked, current-window channel measurements.
section=ce.ui.layout.RowSection(parent,'Channel quality',settings.fontsize);
controls.open=section.addControl('open','pushbutton','String','Inspect current window','Callback',callback);
section.addControl('help','text','String','Channel table and probe map', ...
    'HorizontalAlignment','left','TooltipString','Uses loaded, unfiltered samples. Updates as you navigate; no recording-wide scan.');
if nargin<4, return; end
controls.showInset=section.addControl('inset','checkbox','String','Live channel-map inset','Value',0,'Callback',insetCallback);
controls.metric=section.addField('metric','Map','popupmenu','String', ...
    {'Spike crossings (Hz)','Theta power, 4-12 Hz','Spike-band RMS, 300-3000 Hz','RMS (uV)','Peak-to-peak (uV)','Missing (%)'}, ...
    'Value',1,'Callback',insetCallback);
controls.threshold=section.addField('threshold','Threshold (uV)','edit','String','50','Callback',insetCallback, ...
    'TooltipString','Negative crossings of this magnitude after 300-3000 Hz filtering; 1 ms dead time. Requires raw sampling rate > 6000 Hz.');
controls.lockScale=section.addControl('lock','checkbox','String','Lock color scale','Value',0,'Callback',insetCallback);
controls.selected=section.addControl('selected','text','String','Click a site to select a channel','HorizontalAlignment','left');
buttons=section.addButtons('useSelected',{{'String','Use for theta','Enable','off','Callback',@(src,event) analysisCallback('theta')}, ...
    {'String','Use for spectrogram','Enable','off','Callback',@(src,event) analysisCallback('spectrogram')}});
controls.theta=buttons(1); controls.spectrogram=buttons(2);
end
