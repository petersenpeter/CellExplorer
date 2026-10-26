function [section,controls]=buildStatesSection(parent,settings,callbacks)
%BUILDSTATESSECTION Measured controls with the existing data/navigation callbacks.
section=ce.ui.layout.RowSection(parent,'States (*.states.mat)',settings.fontsize);
controls.main=section.Panel;
controls.files=section.addField('files','Data','popup', 'String', {''},  'HorizontalAlignment','left','Callback',callbacks.setStatesData);
items=section.addControls('show',{
    {'Style','checkbox', 'value', 0,'String','Show states','Callback',callbacks.showStates,'KeyPressFcn', callbacks.keyPress,'tooltip','Show states data'}});
controls.showStates=items(1);
items=section.addControls('browse',{
    {'Style','pushbutton','String',char(8592),'Callback',callbacks.previousStates,'KeyPressFcn', callbacks.keyPress,'tooltip','Previous state'}, ...
    {'Style','pushbutton','String',char(8594),'Callback',callbacks.nextStates,'KeyPressFcn', callbacks.keyPress,'tooltip','Next state'}});
controls.previousStates=items(1);
controls.nextStates=items(2);
controls.statesNumber=section.addField('statesNumber','State number','Edit', 'String', '',  'HorizontalAlignment','center','tooltip','State number','Callback',callbacks.gotoState);
controls.statesCount=section.addField('statesCount','Total states','Edit', 'String', 'nStates',  'HorizontalAlignment','center','Enable','off');
end
