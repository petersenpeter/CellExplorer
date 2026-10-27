function [section,controls]=buildBookmarkSection(parent,settings,callbacks)
%BUILDBOOKMARKSECTION Named positions without changing the compact navigation.
section=ce.ui.layout.RowSection(parent,'Bookmarks',settings.fontsize);
controls.selection=section.addField('selection','Saved','popupmenu','String',{'No bookmarks'}, ...
    'Enable','off','Callback',callbacks.select);
controls.name=section.addField('name','Name','edit','String','');
buttons=section.addButtons('edit',{{'String','Add here','Callback',callbacks.add}, ...
    {'String','Rename','Callback',callbacks.rename},{'String','Remove','Callback',callbacks.remove}});
controls.add=buttons(1); controls.rename=buttons(2); controls.remove=buttons(3);
buttons=section.addButtons('navigate',{{'String','Previous','Callback',callbacks.previous}, ...
    {'String','Go to','Callback',callbacks.go},{'String','Next','Callback',callbacks.next}});
controls.previous=buttons(1); controls.go=buttons(2); controls.next=buttons(3);
controls.reload=section.addControl('reload','pushbutton','String','Reload bookmarks','Callback',callbacks.reload);
if isfield(callbacks,'import')
    controls.import=section.addControl('import','pushbutton','String','Import personal bookmarks','Callback',callbacks.import);
    section.setRowVisible('import',false);
end
controls.status=section.addControl('status','text','String','Positions are in seconds.','HorizontalAlignment','left');
end
