function [section,controls]=buildSpikesSection(parent,settings,callbacks)
%BUILDSPIKESSECTION Measured controls retaining the existing viewer callbacks.
section=ce.ui.layout.RowSection(parent,'Spikes (*.spikes.cellinfo.mat)',settings.fontsize);
controls.main=section.Panel;
pair=section.addControls('display',{
    {'Style', 'checkbox','String','Show spikes', 'value', 0,  'Callback',callbacks.toggleSpikes,'HorizontalAlignment','left','tooltip','Load and show spike rasters'}, ...
    {'Style', 'checkbox','String','Below traces', 'value', 0,  'Callback',callbacks.showSpikesBelowTrace,'HorizontalAlignment','left','tooltip','Show spike rasters below ephys traces'}});
controls.showSpikes=pair(1);
controls.showSpikesBelowTrace=pair(2);
controls.setSpikesGroupColors=section.addField('setSpikesGroupColors','Colors','popup', 'String', {'UID','Single color','Electrode groups'},  'HorizontalAlignment','left','Enable','off','Callback',callbacks.setSpikesGroupColors);
controls.setSpikesYData=section.addField('setSpikesYData','Sorting / Y data','popup', 'String', {''},  'HorizontalAlignment','left','Enable','off','Callback',callbacks.setSpikesYData);
pair=section.addControls('views',{
    {'Style', 'checkbox','String','Waveforms', 'value', 0,  'Callback',callbacks.showSpikeWaveforms,'HorizontalAlignment','left','tooltip','Show spike waveforms below ephys traces'}, ...
    {'Style', 'checkbox','String','PCAs', 'value', 0,  'Callback',callbacks.showSpikesPCAspace,'HorizontalAlignment','left'}});
controls.showSpikeWaveforms=pair(1);
controls.showSpikesPCAspace=pair(2);
controls.waveformsRelativeWidth=section.addField('waveformsRelativeWidth','Waveform width','Edit', 'String',num2str(settings.waveformsRelativeWidth),  'HorizontalAlignment','center','Callback',callbacks.showSpikeWaveforms);
controls.PCA_electrodeGroup=section.addField('PCA_electrodeGroup','PCA electrode group','Edit', 'String', num2str(settings.PCAspace_electrodeGroup),  'HorizontalAlignment','center','Callback',callbacks.showSpikesPCAspace);
pair=section.addControls('matrixSorting',{
    {'Style', 'checkbox','String','Show matrix', 'value', 0,  'Callback',callbacks.showSpikeMatrix,'HorizontalAlignment','left'}, ...
    {'Style', 'checkbox','String','Reverse sorting', 'value', 0,  'Callback',callbacks.reverseSpikeSorting,'HorizontalAlignment','left','tooltip','Reverse sorting of spike rasters below ephys traces'}});
controls.showSpikeMatrix=pair(1);
controls.reverseSpikeSorting=pair(2);
end
