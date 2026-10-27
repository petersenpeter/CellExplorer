function [section,controls]=buildSummarySection(parent,settings,callbacks)
%BUILDSUMMARYSECTION Explicit, cancellable whole-recording summary controls.
section=ce.ui.layout.RowSection(parent,'Signal / activity summary',settings.fontsize);
controls.source=section.addField('source','Signal','popupmenu','String',{'LFP','Raw'},'Callback',callbacks.source);
buttons=section.addButtons('actions',{{'String','Build / rebuild','Callback',callbacks.build}, ...
    {'String','Cancel','Callback',callbacks.cancel,'Enable','off'}});
controls.build=buttons(1); controls.cancel=buttons(2);
controls.show=section.addControl('show','checkbox','String','Show summary','Value',1,'Callback',callbacks.show);
section.addControl('help','text','String','Blue: RMS   Gray: peak (all channels)', ...
    'HorizontalAlignment','left','TooltipString','Amplitude is unfiltered and includes DC offset. Loaded spike activity includes all units, regardless of cell filters.');
controls.status=section.addControl('status','text','String','Build once; reuse on reopening.', ...
    'HorizontalAlignment','left');
end
