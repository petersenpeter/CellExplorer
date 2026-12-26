function session = brainstemTestSession(folder)
%BRAINSTEMTESTSESSION Small valid synthetic session for BrainSTEM synchronization tests.
session.general = struct('name','rat01_day1','basePath',folder,'date','2026-03-02','time','10:15:00', ...
    'notes',['First line',newline,'a < b'],'sessionType','Chronic','projects','Place cells','duration',1800.5,'version',5);
session.animal = struct('name','rat01','sex','Male','species','Rat','strain','Long Evans','geneticLine','Wild type');
session.extracellular = struct('sr',30000,'srLfp',1250,'nChannels',4,'nSamples',600000,'precision','int16', ...
    'leastSignificantBit',0.195,'fileName','rat01_day1.dat','fileFormat','dat','nElectrodeGroups',2,'nSpikeGroups',2);
session.extracellular.electrodeGroups = struct('channels',{{[1 2 3],4}},'label',{{'shank1','shank2'}});
session.extracellular.spikeGroups = struct('channels',{{[1 2 3],4}});
session.channelTags.Bad = struct('channels',4,'electrodeGroups',2);
session.epochs = {struct('name','sleep','startTime',0,'stopTime',600,'notes','keep'), ...
    struct('name','maze','startTime',600,'stopTime',1800.5,'behavioralParadigm','Linear track')};
session.spikeSorting = {};
session.custom = struct('keep',42);
end
