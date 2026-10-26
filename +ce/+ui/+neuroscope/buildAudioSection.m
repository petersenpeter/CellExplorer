function [section,controls]=buildAudioSection(parent,settings,callback)
%BUILDAUDIOSECTION Streaming audio settings with measured rows.
section=ce.ui.layout.RowSection(parent,'Audio playback during streaming',settings.fontsize);
controls.main=section.Panel;
controls.playAudio=section.addControl('play','checkbox','String','Play audio','Value',0,'Callback',callback);
controls.gain=section.addField('gain','Gain','popupmenu','String',{'Gain: 1','Gain: 2','Gain: 5','Gain: 10','Gain: 20'}, ...
    'Value',settings.audioGain,'Callback',callback);
controls.leftChannel=section.addField('leftChannel','Left channel','edit','String',num2str(settings.audioChannels(1)),'Callback',callback);
controls.rightChannel=section.addField('rightChannel','Right channel','edit','String',num2str(settings.audioChannels(2)),'Callback',callback);
end
