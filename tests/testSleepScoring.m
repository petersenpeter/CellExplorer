function tests = testSleepScoring
%TESTSLEEPSCORING Sleep state scoring (scoreSleepStates, ce.sleep) on a synthetic recording.
% The recording is 40 minutes of six LFP channels in which WAKE, NREM and REM
% follow each other in blocks: NREM has a steeper power spectrum, REM a 7 Hz
% rhythm, and WAKE high-frequency noise shared by all channels (muscle tone).
tests = functiontests(localfunctions);
end

function setupOnce(t)
root = fileparts(fileparts(mfilename('fullpath')));
t.TestData.path = path;
addpath(root,genpath(fullfile(root,'calc_CellMetrics')));
t.TestData.folder = tempname;
mkdir(t.TestData.folder);
[t.TestData.session,t.TestData.truth] = syntheticRecording(t.TestData.folder);
t.TestData.SleepState = quiet(@() scoreSleepStates(t.TestData.session,'parallel',false));
end

function teardownOnce(t)
close all hidden
rmdir(t.TestData.folder,'s');
path(t.TestData.path);
end

function testTheStatesOfTheRecordingAreFound(t)
SleepState = t.TestData.SleepState;
truth = t.TestData.truth;
scored = SleepState.idx.states(:);
expected = truth(round(SleepState.idx.timestamps(:)));
verifyGreaterThan(t,mean(scored==expected),0.85);
% Each state is found where it is, and for about as long as it lasts. The edges
% of a block are blurred by the 15 s smoothing of the three signals.
for state = [1 3 5]
    verifyGreaterThan(t,mean(scored(expected==state)==state),0.7,sprintf('state %d',state));
    verifyEqual(t,nnz(scored==state),nnz(expected==state),'RelTol',0.3,sprintf('state %d',state));
end
% Twelve blocks: four of each state, give or take a split
verifyEqual(t,size(SleepState.ints.NREMstate,1),4,'AbsTol',1);
verifyEqual(t,size(SleepState.ints.REMstate,1),4,'AbsTol',1);
end

function testTheResultHasTheFieldsOfAStatesFile(t)
SleepState = t.TestData.SleepState;
verifyEqual(t,SleepState.idx.statenames,{'WAKE','','NREM','','REM'});
verifyEqual(t,sort(fieldnames(SleepState.ints)),{'NREMstate';'REMstate';'WAKEstate'});
verifyEqual(t,SleepState.detectorinfo.detectorname,'scoreSleepStates');
% Intervals and the state per second say the same
perSecond = ce.sleep.intsToIdx(SleepState.ints,'statenames',{'WAKE','','NREM','','REM'});
verifyEqual(t,perSecond.states(SleepState.idx.timestamps),SleepState.idx.states);
metrics = SleepState.detectorinfo.detectionparms.SleepScoreMetrics;
for name = {'broadbandSlowWave','thratio','motiondata'}
    signal = metrics.(name{1});
    verifyEqual(t,double([min(signal) max(signal)]),[0 1],'AbsTol',1e-6,name{1});
    verifySize(t,signal,size(metrics.t_clus),name{1});
end
verifyEqual(t,fieldnames(metrics.histsandthreshs)',{'swhist','swhistbins','swthresh','MotionHist','MotionHistBins', ...
    'MotionThresh','THhist','THhistbins','THthresh','stickySW','stickyTH','stickyMotion'});
end

function testChannelsAreNumberedFromOneAndFromZero(t)
session = t.TestData.session;
metrics = t.TestData.SleepState.detectorinfo.detectionparms.SleepScoreMetrics;
verifyTrue(t,ismember(metrics.SWchannel,[1 2 3 4 6])); verifyTrue(t,ismember(metrics.THchannel,[1 2 3 4 6]));
verifyEqual(t,[metrics.SWchanID metrics.THchanID],[metrics.SWchannel metrics.THchannel]-1);
% The channel tagged Bad in the session is not used, here or for the muscle tone
stored = load(fullfile(session.general.basePath,[session.general.name,'.EMGFromLFP.LFP.mat']));
verifyEqual(t,stored.EMGFromLFP.channels1,[1 3 6]);
% What was loaded is what is in the file
lfp = ce.lfp.load(session,[2 5],'downsample',5,'interval',[10 20]);
verifyEqual(t,lfp.samplingRate,250); verifySize(t,lfp.data,[2500 2]); verifyClass(t,lfp.data,'int16');
verifyEqual(t,lfp.timestamps([1 end])',[10 20-1/250],'AbsTol',1e-9);
file = fopen(fullfile(session.general.basePath,[session.general.name,'.lfp']));
closeFile = onCleanup(@() fclose(file));
fseek(file,10*1250*6*2,'bof');
raw = fread(file,[6 12500],'int16=>int16')';
verifyEqual(t,lfp.data,raw(1:5:end,[2 5]));
end

function testTheFilesOfAScoringAreWritten(t)
session = t.TestData.session;
base = fullfile(session.general.basePath,session.general.name);
for suffix = {'.SleepState.states.mat','.SleepStateEpisodes.states.mat','.SleepScoreLFP.LFP.mat','.EMGFromLFP.LFP.mat'}
    verifyEqual(t,exist([base,suffix{1}],'file'),2,suffix{1});
end
figures = fullfile(session.general.basePath,'StateScoreFigures');
for suffix = {'_SWTHChannels.jpg','_SSResults.jpg','_SSCluster2D.jpg','_SSCluster3D.jpg'}
    verifyEqual(t,exist(fullfile(figures,[session.general.name,suffix{1}]),'file'),2,suffix{1});
end
verifyEmpty(t,findall(groot,'Type','figure'),'no figure is left open');
stored = load([base,'.SleepState.states.mat']);
verifyEqual(t,stored.SleepState.idx.states,t.TestData.SleepState.idx.states);
stored = load([base,'.SleepScoreLFP.LFP.mat']);
verifyEqual(t,stored.SleepScoreLFP.sf,250);
verifyEqual(t,stored.SleepScoreLFP.SWchanID,stored.SleepScoreLFP.SWchannel-1);
episodes = load([base,'.SleepStateEpisodes.states.mat']);
verifyEqual(t,sort(fieldnames(episodes.SleepStateEpisodes.ints)), ...
    {'MA';'MA_REM';'NREMepisode';'NREMpacket';'REMepisode';'WAKEepisode'});
verifyEqual(t,size(episodes.SleepStateEpisodes.ints.NREMepisode,1),4,'AbsTol',1);
end

function testASecondRunKeepsManualScoring(t)
% Scoring edited by hand (SleepScope marks it with LastManualUpdate) is kept by
% a later run, which stores its own result beside it.
session = t.TestData.session;
file = fullfile(session.general.basePath,[session.general.name,'.SleepState.states.mat']);
original = load(file);
restore = onCleanup(@() saveState(file,original.SleepState));
SleepState = original.SleepState;
SleepState.idx.states(:) = 1;
SleepState.ints = struct('WAKEstate',[1 numel(SleepState.idx.states)],'NREMstate',zeros(0,2),'REMstate',zeros(0,2));
SleepState.detectorinfo.LastManualUpdate = '2026-01-01';
saveState(file,SleepState);
again = quiet(@() scoreSleepStates(session,'parallel',false));
verifyEqual(t,again.ints.WAKEstate,SleepState.ints.WAKEstate);
verifyEqual(t,again.AutoScoreInts.NREMstate,original.SleepState.ints.NREMstate);
verifyEqual(t,again.detectorinfo.LastManualUpdate,'2026-01-01');
% 'ignoreManual' scores again from the saved signals
again = quiet(@() scoreSleepStates(session,'parallel',false,'ignoreManual',true));
verifyEqual(t,again.idx.states,original.SleepState.idx.states);
verifyFalse(t,isfield(again,'AutoScoreInts'));
end

function testChannelsThatDoNotExistAreRefused(t)
session = t.TestData.session;
verifyError(t,@() quiet(@() scoreSleepStates(session,'SWChannels',[2 7],'savebool',false)),'scoreSleepStates:channels');
% Without an LFP file the error says what is missing
session.general.name = 'missing';
verifyError(t,@() ce.lfp.load(session,1),'ce:lfp:noFile');
end

function testIntervalsAndStatePerSecondConvertBothWays(t)
idx.states = [1 1 1 3 3 0 0 5 5 5 1]';
idx.timestamps = (1:11)';
idx.statenames = {'WAKE','','NREM','','REM'};
ints = ce.sleep.idxToInts(idx);
verifyEqual(t,ints.WAKEstate,[1 3; 11 11]); verifyEqual(t,ints.NREMstate,[4 5]); verifyEqual(t,ints.REMstate,[8 10]);
back = ce.sleep.intsToIdx(ints,'statenames',idx.statenames);
verifyEqual(t,back.states,idx.states); verifyEqual(t,back.timestamps,idx.timestamps);
% A gap in the timestamps ends an interval
idx.timestamps(8:11) = idx.timestamps(8:11)+100;
idx.states(6:7) = 5;
ints = ce.sleep.idxToInts(idx);
verifyEqual(t,ints.REMstate,[6 7; 108 110]);
verifyEqual(t,ce.sleep.normToRange([2 4 6],[0 1]),[0 0.5 1]);
end

function testEpisodesBridgeShortInterruptions(t)
SleepState.ints.NREMstate = [0 100; 120 400; 1000 1010];
SleepState.ints.WAKEstate = [100 120; 400 700; 1010 1500];
SleepState.ints.REMstate = [700 1000];
episodes = ce.sleep.episodesFromStates(SleepState);
verifyEqual(t,episodes.ints.NREMepisode,[0 400]);         % the 20 s of WAKE are bridged, 10 s of NREM are too short
verifyEqual(t,episodes.ints.NREMpacket,[0 100; 120 400]);
verifyEqual(t,episodes.ints.REMepisode,[700 1000]);
verifyEqual(t,episodes.ints.WAKEepisode,[100 120; 400 700; 1010 1500]); % 20 s is the shortest episode
verifyEqual(t,episodes.ints.MA,[100 120]);                % a short WAKE inside NREM
verifyFalse(t,isfield(episodes.detectorinfo,'originaldetectorinfo'));
end

% ---------------------------------------------------------------------------

function saveState(file,SleepState) %#ok<INUSD>
save(file,'SleepState','-v7.3');
end

function varargout = quiet(action)
% Runs without printing to the command window
[~,varargout{1:nargout}] = evalc('action()');
end

function [session,truth] = syntheticRecording(folder)
% Writes recording.lfp to the folder. truth is the state of every second.
stream = RandStream('mt19937ar','Seed',7);
sr = 1250; nChannels = 6; scale = 1000;
blocks = repmat([1 180; 3 300; 5 120],4,1);                 % state and seconds
truth = repelem(blocks(:,1),blocks(:,2));
nSamples = numel(truth)*sr;
state = repelem(truth,sr);
ramp = ones(2*sr,1)/(2*sr);                                 % two seconds from one state to the next
inNREM = conv(double(state==3),ramp,'same');
inREM = conv(double(state==5),ramp,'same');
inWAKE = conv(double(state==1),ramp,'same');
time = (0:nSamples-1)'/sr;
theta = sin(2*pi*7*time);
muscle = 0.03*randn(stream,nSamples,1);                     % shared by all channels
data = zeros(nSamples,nChannels,'int16');
for channel = 1:nChannels
    signal = (1-inNREM).*coloredNoise(stream,nSamples,sr,1) + inNREM.*coloredNoise(stream,nSamples,sr,2.5) ...
        + 0.6*inREM.*theta + inWAKE.*muscle + 0.01*randn(stream,nSamples,1);
    data(:,channel) = int16(scale*signal);
end
file = fopen(fullfile(folder,'recording.lfp'),'w');
fwrite(file,data','int16');
fclose(file);
session.general = struct('name','recording','basePath',folder);
session.extracellular = struct('nChannels',nChannels,'sr',20000,'srLfp',sr,'nElectrodeGroups',3, ...
    'electrodeGroups',struct('channels',{{[1 2],[3 4],[5 6]}}));
session.channelTags.Bad.channels = 5;
end

function noise = coloredNoise(stream,nSamples,sr,exponent)
% Noise with power falling as 1/f^exponent, nothing above 200 Hz, unit variance
spectrum = fft(randn(stream,nSamples,1));
frequency = abs([0:ceil(nSamples/2)-1, -floor(nSamples/2):-1]')*sr/nSamples;
gain = max(frequency,0.5).^(-exponent/2);
gain(frequency>200) = 0;
noise = real(ifft(spectrum.*gain));
noise = noise/std(noise);
end
