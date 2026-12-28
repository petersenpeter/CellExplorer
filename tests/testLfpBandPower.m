function tests = testLfpBandPower
%TESTLFPBANDPOWER Power in a frequency band across channels (ce.lfp.bandPower, ce.lfp.bandPowerFigure).
tests = functiontests(localfunctions);
end

function setupOnce(t)
% A recording of 8 channels and 40 s, as an .lfp and a .dat file: channel k
% carries a sine in the middle of the 4-12 Hz band with an amplitude of 100*k
% steps of the converter, noise and a DC offset.
root = fileparts(fileparts(mfilename('fullpath')));
t.TestData.path = path;
addpath(root);
folder = tempname; mkdir(folder);
t.TestData.folder = folder;
rng(1)
session.general.name = 'bandPowerTest';
session.general.basePath = folder;
session.extracellular.nChannels = 8;
session.extracellular.sr = 20000;
session.extracellular.srLfp = 1250;
session.extracellular.leastSignificantBit = 0.195;
session.extracellular.precision = 'int16';
session.extracellular.electrodeGroups.channels = {[1 2 3 4],[8 7 6 5]};
session.extracellular.chanCoords.x = [0 0 0 0 200 200 200 200];
session.extracellular.chanCoords.y = [0 -20 -40 -60 -60 -40 -20 0];
files = {'.lfp',session.extracellular.srLfp; '.dat',session.extracellular.sr};
for iFile = 1:2
    sr = files{iFile,2};
    time = (0:sr*40-1)/sr;
    signal = (100*(1:8)')*sin(2*pi*sqrt(4*12)*time) + 20*randn(8,numel(time)) + 500;
    fid = fopen(fullfile(folder,[session.general.name,files{iFile,1}]),'w');
    fwrite(fid,int16(signal),'int16'); fclose(fid);
end
t.TestData.session = session;
t.TestData.expected = (100*(1:8)*session.extracellular.leastSignificantBit).^2/2;
end

function teardownOnce(t)
rmdir(t.TestData.folder,'s');
path(t.TestData.path);
end

function teardown(~)
close(findall(groot,'Type','figure','-regexp','Name','^Band power across channels'));
end

function testPowerOfASineInTheBand(t)
% Both files, and the same 3rd order filter for both: as a transfer function the
% filter was unstable at wideband sampling rates and a 2nd order one was used.
session = t.TestData.session;
lfp = ce.lfp.bandPower(session,'band',[4 12],'interval',[0 30]);
verifyEqual(t,lfp.power,t.TestData.expected,'RelTol',0.02);
verifyEqual(t,lfp.channels,1:8); verifyEqual(t,lfp.interval,[0 30]);
verifyEqual(t,lfp.samplingRate,1250); verifyEqual(t,lfp.fileName,'bandPowerTest.lfp');
dat = ce.lfp.bandPower(session,'band',[4 12],'interval',[0 30],'file','dat');
verifyEqual(t,dat.power,t.TestData.expected,'RelTol',0.02);
verifyEqual(t,dat.samplingRate,20000); verifyEqual(t,dat.fileName,'bandPowerTest.dat');
% Outside the band the sine is taken out as a 3rd order filter does
[z,p,k] = butter(3,[1 3]/625,'bandpass'); [sos,g] = zp2sos(z,p,k);
fid = fopen(fullfile(session.general.basePath,'bandPowerTest.lfp'),'r');
fseek(fid,5*1250*8*2,'bof'); traces = fread(fid,[8 20*1250],'int16')'*0.195; fclose(fid);
reference = mean(filtfilt(sos,g,traces-mean(traces,1)).^2,1);
low = ce.lfp.bandPower(session,'band',[1 3],'interval',[5 25]);
verifyEqual(t,low.power,reference,'RelTol',1e-9);
end

function testTheWholeRecordingInChunks(t)
% The default interval is the whole recording, and reading it in pieces gives
% the same as reading it at once.
session = t.TestData.session;
whole = ce.lfp.bandPower(session);
verifyEqual(t,whole.interval,[0 40]); verifyEqual(t,whole.band,[4 12]);
chunks = ce.lfp.bandPower(session,'chunkDuration',3);
verifyEqual(t,chunks.power,whole.power,'RelTol',1e-3);
chunks = ce.lfp.bandPower(session,'interval',[2.5 33],'chunkDuration',0.7,'file','dat');
whole = ce.lfp.bandPower(session,'interval',[2.5 33],'file','dat');
verifyEqual(t,chunks.power,whole.power,'RelTol',1e-3);
end

function testIntervalsAndBandsThatCannotBeUsed(t)
% A start before the recording used to read from wherever the file was left,
% and a band at 0 Hz or above half the sampling rate gave an error of the filter.
session = t.TestData.session;
verifyError(t,@() ce.lfp.bandPower(session,'interval',[-5 1]),'ce:lfp:bandPower:interval');
verifyError(t,@() ce.lfp.bandPower(session,'interval',[0 50]),'ce:lfp:bandPower:interval');
verifyError(t,@() ce.lfp.bandPower(session,'interval',[45 Inf]),'ce:lfp:bandPower:interval');
verifyError(t,@() ce.lfp.bandPower(session,'interval',[3 3]),'ce:lfp:bandPower:interval');
verifyError(t,@() ce.lfp.bandPower(session,'interval',[NaN 1]),'ce:lfp:bandPower:interval');
verifyError(t,@() ce.lfp.bandPower(session,'interval',[0 0.01]),'ce:lfp:bandPower:interval');
verifyError(t,@() ce.lfp.bandPower(session,'band',[0 12]),'ce:lfp:bandPower:band');
verifyError(t,@() ce.lfp.bandPower(session,'band',[12 4]),'ce:lfp:bandPower:band');
verifyError(t,@() ce.lfp.bandPower(session,'band',[4 700]),'ce:lfp:bandPower:band');
verifyError(t,@() ce.lfp.bandPower(session,'band',[4 NaN]),'ce:lfp:bandPower:band');
session.general.name = 'missing';
verifyError(t,@() ce.lfp.bandPower(session,'file','dat'),'ce:lfp:bandPower:noFile');
end

function testFigureLayoutFollowsTheChannelLayout(t)
session = t.TestData.session;
bandPower = ce.lfp.bandPower(session,'interval',[0 10]);
% Shanks side by side: the map above the profile
session.extracellular.chanCoords.x = [0 0 0 0 200 200 200 200]*5;
[map,profile] = panels(ce.lfp.bandPowerFigure(bandPower,session));
verifyGreaterThan(t,map(2),profile(2)+profile(4)); verifyEqual(t,map(1),profile(1),'AbsTol',1e-6);
% A long probe: the map beside the profile
session.extracellular.chanCoords.x = [0 16 0 16 0 16 0 16];
session.extracellular.chanCoords.y = (0:7)*200;
[map,profile] = panels(ce.lfp.bandPowerFigure(bandPower,session));
verifyGreaterThan(t,profile(1),map(1)+map(3)); verifyEqual(t,map(2),profile(2),'AbsTol',1e-6);
% Without coordinates: the profile alone
session.extracellular = rmfield(session.extracellular,'chanCoords');
fig = ce.lfp.bandPowerFigure(bandPower,session);
verifyFalse(t,get(fig,'UserData').hasCoords);
verifyEqual(t,numel(findall(fig,'Type','axes')),1);
end

function testAClickIdentifiesTheChannel(t)
session = t.TestData.session;
session.channelTags.Bad.channels = 7;
bandPower = ce.lfp.bandPower(session,'interval',[0 10]);
bandPower.power(7) = 1e6;
fig = ce.lfp.bandPowerFigure(bandPower,session);
shown = get(fig,'UserData');
% The channel tagged Bad does not set the scale of the profile
verifyLessThan(t,shown.y_max,1.1*max(bandPower.power([1:6 8])));
click = get(fig,'WindowButtonDownFcn');
for ax = [shown.ax2,shown.ax1]
    set(fig,'CurrentAxes',ax); click(fig,[]);
    readout = get(shown.hReadout,'String');
    verifySubstring(t,readout{end},'Channel');
    verifyFalse(t,isnan(get(shown.hSelected1,'XData'))); verifyFalse(t,isnan(get(shown.hSelected2,'XData')));
end
end

function [map,profile] = panels(fig)
shown = get(fig,'UserData');
map = get(shown.ax1,'Position'); profile = get(shown.ax2,'Position');
end
