function [section,controls]=buildSortingSection(parent,settings,callbacks)
%BUILDSORTINGSECTION Measured controls retaining the existing viewer callbacks.
section=ce.ui.layout.RowSection(parent,'Other spike sorting formats',settings.fontsize);
controls.main=section.Panel;
pair=section.addControls('kilosort',{
    {'Style','checkbox', 'value', 0,'String','Kilosort','Callback',callbacks.showKilosort,'KeyPressFcn', callbacks.keyPress,'tooltip','Open a KiloSort rez.mat data and show detected spikes'}, ...
    {'Style','checkbox', 'value', 0,'String','Below traces','Callback',callbacks.showKilosort,'KeyPressFcn', callbacks.keyPress,'tooltip','Show KiloSort spikes below trace'}});
controls.showKilosort=pair(1);
controls.kilosortBelowTrace=pair(2);
pair=section.addControls('klusta',{
    {'Style','checkbox', 'value', 0,'String','Klustakwik','Callback',callbacks.showKlusta,'KeyPressFcn', callbacks.keyPress,'tooltip','Open Klustakwik clustered data files and show detected spikes'}, ...
    {'Style','checkbox', 'value', 0,'String','Below traces','Callback',callbacks.showKlusta,'KeyPressFcn', callbacks.keyPress,'tooltip','Show Klustakwik spikes below trace'}});
controls.showKlusta=pair(1);
controls.klustaBelowTrace=pair(2);
pair=section.addControls('spykingcircus',{
    {'Style','checkbox', 'value', 0,'String','Spyking Circus','Callback',callbacks.showSpykingcircus,'KeyPressFcn', callbacks.keyPress,'tooltip','Open SpyKING CIRCUS clustered data and show detected spikes'}, ...
    {'Style','checkbox', 'value', 0,'String','Below traces','Callback',callbacks.showSpykingcircus,'KeyPressFcn', callbacks.keyPress,'tooltip','Show SpyKING CIRCUS spikes below trace'}});
controls.showSpykingcircus=pair(1);
controls.spykingcircusBelowTrace=pair(2);
end
