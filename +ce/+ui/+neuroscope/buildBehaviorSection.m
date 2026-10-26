function [section,controls]=buildBehaviorSection(parent,settings,callbacks)
%BUILDBEHAVIORSECTION Measured controls with the existing data/navigation callbacks.
section=ce.ui.layout.RowSection(parent,'Behavior (*.behavior.mat)',settings.fontsize);
controls.main=section.Panel;
controls.files=section.addField('files','Data','popup', 'String', {''},  'HorizontalAlignment','left','Callback',callbacks.setBehaviorData);
items=section.addControls('show',{
    {'Style','checkbox', 'value', 0,'String','Show behavior','Callback',callbacks.showBehavior,'KeyPressFcn', callbacks.keyPress,'tooltip','Show behavior'}});
controls.showBehavior=items(1);
items=section.addControls('bounds',{
    {'Style','pushbutton','String',['| ' char(8592)],'Callback',callbacks.previousBehavior,'KeyPressFcn', callbacks.keyPress,'tooltip','Start of behavior'}, ...
    {'Style','pushbutton','String',[char(8594) ' |'],'Callback',callbacks.nextBehavior,'KeyPressFcn', callbacks.keyPress,'tooltip','End of behavior','BusyAction','cancel'}});
controls.previousBehavior=items(1);
controls.nextBehavior=items(2);
items=section.addControls('display',{
    {'Style','checkbox', 'value', 0,'String','Linearize','Callback',callbacks.plotBehaviorLinearized,'KeyPressFcn', callbacks.keyPress,'tooltip','Show linearized behavior'}, ...
    {'Style','checkbox', 'value', 0,'String','Below traces','Callback',callbacks.showBehaviorBelowTrace,'KeyPressFcn', callbacks.keyPress,'tooltip','Show behavior data below traces'}});
controls.plotBehaviorLinearized=items(1);
controls.showBehaviorBelowTrace=items(2);
controls.showTrials=section.addField('showTrials','Trials','popup', 'String', {'Show trials'},  'HorizontalAlignment','left','Callback',callbacks.showTrials);
items=section.addControls('browse',{
    {'Style','pushbutton','String',char(8592),'Callback',callbacks.previousTrial,'KeyPressFcn', callbacks.keyPress,'tooltip','Previous trial'}, ...
    {'Style','pushbutton','String',char(8594),'Callback',callbacks.nextTrial,'KeyPressFcn', callbacks.keyPress,'tooltip','Next trial'}});
controls.previousTrial=items(1);
controls.nextTrial=items(2);
controls.trialNumber=section.addField('trialNumber','Trial number','Edit', 'String', '',  'HorizontalAlignment','center','tooltip','Trial number','Callback',callbacks.gotoTrial);
controls.trialCount=section.addField('trialCount','Total trials','Edit', 'String', 'nTrials',  'HorizontalAlignment','center','Enable','off');
end
