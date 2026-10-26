function [section,controls]=buildTagActions(parent,settings,callbacks)
%BUILDTAGACTIONS Measured action rows preserving callback-dispatch strings.
section=ce.ui.layout.RowSection(parent,'Channel tag actions',settings.fontsize);
controls.main=section.Panel;
buttons=section.addButtons('actions',{
    {'String','New tag','Callback',callbacks.buttonsChannelTags,'KeyPressFcn',callbacks.keyPress,'TooltipString','Add channel tag'}, ...
    {'String','Delete tag(s)','Callback',callbacks.buttonsChannelTags,'KeyPressFcn',callbacks.keyPress,'TooltipString','Delete channel tag'}});
controls.add=buttons(1);
controls.remove=buttons(2);
end
