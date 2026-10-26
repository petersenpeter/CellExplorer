function [section,controls]=buildChannelActions(parent,settings,callbacks)
%BUILDCHANNELACTIONS Measured action rows preserving callback-dispatch strings.
section=ce.ui.layout.RowSection(parent,'Channel selection',settings.fontsize);
controls.main=section.Panel;
buttons=section.addButtons('actions',{
    {'String','All','Callback',callbacks.buttonsElectrodeGroups,'KeyPressFcn',callbacks.keyPress,'TooltipString','Select all'}, ...
    {'String','None','Callback',callbacks.buttonsElectrodeGroups,'KeyPressFcn',callbacks.keyPress,'TooltipString','Deselect all'}, ...
    {'String','Edit','Callback',callbacks.buttonsElectrodeGroups,'KeyPressFcn',callbacks.keyPress,'TooltipString','Edit metadata'}});
controls.all=buttons(1);
controls.none=buttons(2);
controls.edit=buttons(3);
end
