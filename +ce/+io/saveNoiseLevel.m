function noiseLevel = saveNoiseLevel(noiseLevel, session)
%SAVENOISELEVEL Add established provenance and atomically save channel noise.
% Keep the historical MAT variable, filename and processing-function convention.
noiseLevel.processinginfo.function = 'getBadChannelsFromDat';
noiseLevel.processinginfo.date = now;
noiseLevel.processinginfo.version = 1;
try
    noiseLevel.processinginfo.username = char(java.lang.System.getProperty('user.name'));
    noiseLevel.processinginfo.hostname = char(java.net.InetAddress.getLocalHost.getHostName);
end
ce.io.saveStruct(noiseLevel,'channelInfo','session',session,'dataName','noiseLevel');
end
