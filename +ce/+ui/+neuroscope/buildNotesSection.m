function [section,controls]=buildNotesSection(parent,settings,callback)
%BUILDNOTESSECTION Multiline session notes with a font-aware minimum height.
section=ce.ui.layout.RowSection(parent,'Session notes',settings.fontsize);
controls.main=section.Panel;
controls.text=section.addTextArea('notes',4,'String','','HorizontalAlignment','left','Max',200,'Callback',callback);
end
