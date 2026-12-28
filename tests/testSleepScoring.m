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
verifyTrue(t,isfield(SleepState,'episodes'));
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

function testTheEmgIsTheMeanCorrelationOfThePairsOfChannels(t)
% In each half second window of a second of high-pass filtered LFP: computed
% here pair by pair, as the function did before it took all pairs at once
session = t.TestData.session;
stored = load(fullfile(session.general.basePath,[session.general.name,'.EMGFromLFP.LFP.mat']));
emg = stored.EMGFromLFP;
sr = session.extracellular.srLfp;
lfp = ce.lfp.load(session,emg.channels1);
band = fdesign.bandpass(275, 300, floor(max([625 sr/2]))-25, floor(max([625 sr/2])), 60, 1, 60, sr);
passband = design(band, 'butter', 'MatchExactly', 'passband');
filtered = zeros(size(lfp.data));
for channel = 1:size(filtered,2) %forwards and backwards
    forwards = filter(passband, double(lfp.data(:,channel)));
    backwards = filter(passband, forwards(end:-1:1));
    filtered(:,channel) = backwards(end:-1:1);
end
half = round(sr/emg.samplingFrequency);
verifyEqual(t,emg.timestamps(1:3),(half + 1 + (0:2)'*half)/sr,'AbsTol',1e-12);
bins = [1 2 17 numel(emg.timestamps)];
expected = zeros(numel(bins),1);
for index = 1:numel(bins)
    window = filtered(round(emg.timestamps(bins(index))*sr) + (-half:half),:);
    pairs = corr(window);
    expected(index) = mean(pairs(triu(true(size(pairs)),1)));
end
verifyEqual(t,emg.data(bins),expected,'AbsTol',1e-9); %the function filters with sosfilt, which rounds differently
verifySize(t,emg.data,size(emg.timestamps)); verifyTrue(t,all(isfinite(emg.data)));
end

function testTheFilesOfAScoringAreWritten(t)
session = t.TestData.session;
base = fullfile(session.general.basePath,session.general.name);
for suffix = {'.SleepState.states.mat','.SleepScoreLFP.LFP.mat','.EMGFromLFP.LFP.mat'}
    verifyEqual(t,exist([base,suffix{1}],'file'),2,suffix{1});
end
figures = fullfile(session.general.basePath,'StateScoreFigures');
for suffix = {'_SWTHChannels.jpg','_SSResults.jpg','_SSCluster2D.jpg','_SSCluster3D.jpg'}
    verifyEqual(t,exist(fullfile(figures,[session.general.name,suffix{1}]),'file'),2,suffix{1});
end
verifyEmpty(t,findall(groot,'Type','figure'),'no figure is left open');
picked = load([base,'.SleepScoreLFP.LFP.mat']);
verifyEqual(t,picked.SleepScoreLFP.sf,250);
verifyEqual(t,picked.SleepScoreLFP.SWchanID,picked.SleepScoreLFP.SWchannel-1);
stored = load([base,'.SleepState.states.mat']);
verifyEqual(t,stored.SleepState.idx.states,t.TestData.SleepState.idx.states);
% Episodes are in the states file; a file of their own is not written
verifyEqual(t,exist([base,'.SleepStateEpisodes.states.mat'],'file'),0);
verifyEqual(t,sort(fieldnames(stored.SleepState.episodes)), ...
    {'MA';'MA_REM';'NREMepisode';'NREMpacket';'REMepisode';'WAKEepisode'});
verifyEqual(t,size(stored.SleepState.episodes.NREMepisode,1),4,'AbsTol',1);
verifyEqual(t,stored.SleepState.detectorinfo.episodeparms.minPacketDuration,30);
end

function testAnEpisodesFileThatExistsIsKeptInStep(t)
% A session scored with Buzcode has basename.SleepStateEpisodes.states.mat: it is
% written again with the states, so that it does not go out of date.
session = t.TestData.session;
SleepState = t.TestData.SleepState;
file = fullfile(session.general.basePath,[session.general.name,'.SleepStateEpisodes.states.mat']);
ce.sleep.updateEpisodesFile(SleepState,session);
verifyEqual(t,exist(file,'file'),0);
ce.sleep.episodesFromStates(SleepState,session);
remove = onCleanup(@() delete(file));
SleepState.ints.NREMstate = SleepState.ints.NREMstate(1,:);
ce.sleep.updateEpisodesFile(SleepState,session);
stored = load(file);
verifySize(t,stored.SleepStateEpisodes.ints.NREMepisode,[1 2]);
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

function testSmoothingNeedsNoToolboxAndGivesWhatSmoothGives(t)
% The scoring signals are smoothed as smooth(y,span) of the Curve Fitting Toolbox
% does, without that toolbox: a moving average, and a local linear fit that
% fills the gaps when values are missing. Both are private to ce.sleep, so they
% are reached through the function that uses them.
session = t.TestData.session;
lfpFile = load(fullfile(session.general.basePath,[session.general.name,'.SleepScoreLFP.LFP.mat']));
motion = load(fullfile(session.general.basePath,[session.general.name,'.EMGFromLFP.LFP.mat']));
metrics = quiet(@() ce.sleep.stateMetrics(session,lfpFile.SleepScoreLFP,motion.EMGFromLFP,'onSticky',true));
stored = t.TestData.SleepState.detectorinfo.detectionparms.SleepScoreMetrics;
verifyEqual(t,metrics.broadbandSlowWave,stored.broadbandSlowWave);
verifyFalse(t,any(isnan(metrics.broadbandSlowWave)) || any(isnan(metrics.thratio)) || any(isnan(metrics.motiondata)));
% Seconds with transients were taken out before smoothing and filled by it
verifyNotEmpty(t,[metrics.badtimes(:);metrics.badtimes_TH(:)]);
verifySize(t,metrics.t_clus,[2399 1]);
% The scoring code calls no function of the Curve Fitting Toolbox
root = fileparts(fileparts(mfilename('fullpath')));
files = [dir(fullfile(root,'+ce','+sleep','*.m'));dir(fullfile(root,'+ce','+sleep','private','*.m'));dir(fullfile(root,'+ce','+lfp','*.m'))];
files = [fullfile({files.folder},{files.name}),{fullfile(root,'scoreSleepStates.m'),fullfile(root,'SleepScope.m')}];
for index = 1:numel(files)
    code = regexprep(fileread(files{index}),'%[^\n]*','');
    verifyEmpty(t,regexp(code,'(?<![\w.])(smooth|fit|cfit|fittype|csaps)\(','match','once'),files{index});
end
end

function testAScoringWithTheFieldNamesOfOldBuzcodeIsUpdated(t)
% Until June 2021 the motion signal was named after the EMG
SleepState = t.TestData.SleepState;
metrics = SleepState.detectorinfo.detectionparms.SleepScoreMetrics;
old = SleepState;
oldMetrics = rmfield(metrics,{'motiondata','Motiondiptest','histsandthreshs'});
oldMetrics.EMG = metrics.motiondata; oldMetrics.EMGdiptest = metrics.Motiondiptest;
hat = metrics.histsandthreshs;
oldMetrics.histsandthreshs = struct('swhist',hat.swhist,'swhistbins',hat.swhistbins,'swthresh',hat.swthresh, ...
    'EMGhist',hat.MotionHist,'EMGhistbins',hat.MotionHistBins,'EMGthresh',hat.MotionThresh, ...
    'THhist',hat.THhist,'THhistbins',hat.THhistbins,'THthresh',hat.THthresh,'stickySW',hat.stickySW,'stickyTH',hat.stickyTH,'stickyEMG',hat.stickyMotion);
old.detectorinfo.detectionparms.SleepScoreMetrics = oldMetrics;
old.detectorinfo.detectionparms.histsandthreshs_orig = oldMetrics.histsandthreshs;
updated = ce.sleep.updateFormat(old);
new = updated.detectorinfo.detectionparms;
verifyEqual(t,new.SleepScoreMetrics.motiondata,metrics.motiondata);
verifyEqual(t,new.SleepScoreMetrics.histsandthreshs,hat);
verifyEqual(t,new.histsandthreshs_orig,hat);
verifyFalse(t,isfield(new.SleepScoreMetrics,'EMG'));
% What has today's names is left as it is, and so is a struct without detector info
verifyEqual(t,ce.sleep.updateFormat(SleepState),SleepState);
verifyEqual(t,ce.sleep.updateFormat(struct('ints',1)),struct('ints',1));
[~,idx] = ce.sleep.determineStates(new.SleepScoreMetrics);
verifyEqual(t,idx.states,SleepState.idx.states);
end

function testTheEditorShowsTheStatesAndSavesThemUnchanged(t)
session = t.TestData.session;
base = fullfile(session.general.basePath,session.general.name);
file = [base,'.SleepState.states.mat'];
original = load(file);
restore = onCleanup(@() saveState(file,original.SleepState));
closer = messageCloser();
stopCloser = onCleanup(@() stopTimer(closer));
quiet(@() SleepScope(session,'channels',[1 2]));
fig = findall(groot,'Type','figure','Tag','StateEditorMaster');
closeEditor = onCleanup(@() delete(findall(groot,'Type','figure')));
verifySize(t,fig,[1 1]);
FO = guidata(fig);
verifyEqual(t,FO.Chs(:)',[1 2]); verifySize(t,FO.sax,[1 2]);
verifyEqual(t,get(fig,'Name'),'States: recording');
% One state per second of the spectrogram, those of the file
expected = interp1(original.SleepState.idx.timestamps,original.SleepState.idx.states,FO.to,'nearest');
expected(isnan(expected)) = 0;
verifyEqual(t,FO.States(:),expected(:));
% The spectrograms are kept, with the channels numbered both ways
cache = load([base,'.eegstates.mat']);
verifyEqual(t,cache.StateInfo.channels,[1 2]); verifyEqual(t,cache.StateInfo.Chs,[0 1]);
verifyEqual(t,cache.StateInfo.MotionType,'EMGFromLFP');
verifySize(t,cache.StateInfo.fspec{1}.spec,[numel(FO.to) numel(cache.StateInfo.fspec{1}.fo)]);
% The three signals of the scoring can be shown as traces, each with its threshold
others = get(FO.otherTable,'Data');
verifyEqual(t,others(1:4,2)',{'Theta/delta ratio','Scoring: slow wave','Scoring: theta','Scoring: EMG'});
metrics = original.SleepState.detectorinfo.detectionparms.SleepScoreMetrics;
kinds = {'broadbandSlowWave','thratio','motiondata'}; limits = {'swthresh','THthresh','MotionThresh'};
others(2:4,3) = {true}; set(FO.otherTable,'Data',others);
edited = get(FO.otherTable,'CellEditCallback');
quiet(@() edited(FO.otherTable,struct('Indices',[2 3],'NewData',true)));
FO = guidata(fig);
verifyEqual(t,FO.tracesShown,{'Scoring: slow wave','Scoring: theta','Scoring: EMG'});
for kind = 1:3
    line = findall(FO.traceAxes{kind},'Tag','threshold'); verifySize(t,line,[1 1]);
    verifyEqual(t,get(line,'Value'),double(metrics.histsandthreshs.(limits{kind})));
    drawn = findall(FO.traceAxes{kind},'Tag','trace');
    verifyEqual(t,reshape(get(drawn,'XData'),[],1),double(FO.to(:))); %at the second that each value was scored for
    scored = double(interp1(double(metrics.t_clus(:)),double(metrics.(kinds{kind})(:)),double(FO.to(:)),'nearest','extrap'));
    there = isfinite(reshape(get(drawn,'YData'),[],1));
    verifyGreaterThan(t,nnz(there),0.9*numel(there));
    verifyEqual(t,subsref(reshape(get(drawn,'YData'),[],1),substruct('()',{there})),scored(there));
end
% The recording has no time series and no events: their tables are left out
verifyEqual(t,char(get(get(FO.tsTable,'Parent'),'Visible')),'off'); verifyEqual(t,char(get(get(FO.evTable,'Parent'),'Visible')),'off');
verifyEqual(t,char(get(get(FO.otherTable,'Parent'),'Visible')),'on');
% Key S saves: the states are those that were there, marked as checked by hand
key = get(fig,'KeyReleaseFcn'); if iscell(key), key = key{1}; end
quiet(@() key(fig,struct('Key','s')));
saved = load(file); saved = saved.SleepState;
verifyEqual(t,saved.idx.states,original.SleepState.idx.states);
verifyEqual(t,saved.ints,original.SleepState.ints);
verifyEqual(t,saved.AutoScoreInts,original.SleepState.ints);
verifyTrue(t,isfield(saved.detectorinfo,'LastManualUpdate'));
verifyEqual(t,saved.episodes,original.SleepState.episodes);
verifyEqual(t,exist([base,'.SleepStateEpisodes.states.mat'],'file'),0);
% Key K opens the state space, with the signals of the scoring first and their thresholds as lines
quiet(@() key(fig,struct('Key','k')));
FO = guidata(fig);
space = getappdata(FO.stateSpaceFig,'space');
verifyEqual(t,space.features.names(1:4),{'Slow wave (scoring)','Theta (scoring)','EMG (scoring)','Motion'});
verifyEqual(t,{space.features.sets.name},{'Slow wave, theta and EMG of the scoring','Spectrogram components and motion','The two signals shown'});
verifyEqual(t,[get(space.xList,'Value') get(space.yList,'Value')],[1 3]); %slow wave across, EMG upwards
verifyEqual(t,[get(space.thresholdX,'Value') get(space.thresholdY,'Value')],double([metrics.histsandthreshs.swthresh metrics.histsandthreshs.MotionThresh]));
verifyEqual(t,char(get(space.thresholdX,'Visible')),'on');
% Clustered by the three signals of the scoring, the suggested states are close to those of the thresholds
find = findall(FO.stateSpaceFig,'Type','uicontrol','String','Find clusters'); callback = get(find,'Callback');
quiet(@() callback(find,[]));
space = getappdata(FO.stateSpaceFig,'space');
% The seconds with an EMG above its threshold were set aside as wake first: they are the last group
verifyEqual(t,get(space.wakeFirstBox,'Value'),1);
rows = get(space.table,'Data');
verifyEqual(t,rows(:,2)',{'Cluster 1','Cluster 2','Cluster 3','High motion'}); verifyEqual(t,rows{4,4},'Wake');
moving = space.features.values(:,3) > double(metrics.histsandthreshs.MotionThresh);
verifyEqual(t,space.labels == 4,moving); verifyEqual(t,rows{4,3},nnz(moving));
suggested = zeros(size(space.labels));
for cluster = 1:4
    suggested(space.labels == cluster) = space.assigned(cluster);
end
clustered = ce.sleep.compareStates(expected(:),suggested);
fprintf('Clustering against thresholds: accuracy %.3f, kappa %.3f, states %s\n',clustered.accuracy,clustered.kappa,mat2str(unique(space.assigned)'));
verifyGreaterThan(t,clustered.accuracy,0.8);
delete(FO.stateSpaceFig);
% Key A opens the thresholds: histograms of 50 bins of the three signals, with the thresholds in use
quiet(@() key(fig,struct('Key','a')));
FO = guidata(fig); T = FO.AutoClusterFig;
automatic = struct('swthresh',double(metrics.histsandthreshs.swthresh),'THthresh',double(metrics.histsandthreshs.THthresh), ...
    'MotionThresh',double(metrics.histsandthreshs.MotionThresh));
inUse = @() [get(T.lines(1),'Value') get(T.lines(2),'Value') get(T.lines(3),'Value')];
verifyEqual(t,inUse(),[automatic.swthresh automatic.THthresh automatic.MotionThresh]);
verifySize(t,get(T.bars(1),'YData'),[1 50]); verifyEqual(t,sum(get(T.bars(1),'YData')),numel(metrics.broadbandSlowWave));
verifyEqual(t,sum(get(T.bars(3),'YData')),numel(metrics.motiondata)); verifyLessThanOrEqual(t,sum(get(T.bars(2),'YData')),numel(metrics.thratio));
verifyEqual(t,get(T.boxes(1),'String'),num2str(automatic.swthresh,4));
verifyEmpty(t,findall(T.fig,'Type','uicontrol','String','Re-Score')); %a change scores again by itself
% A sticky threshold shows its two levels, around the threshold; they are in the trace of the main window too
levels = double(ce.sleep.stickyLevels(metrics)); %halfway from the threshold to the two peaks of the signal
verifyEqual(t,get(T.stickyBoxes(1),'Value'),1); verifyEqual(t,[get(T.stickyLines(1,1),'Value') get(T.stickyLines(1,2),'Value')],levels(1,:));
verifyLessThan(t,levels(1,1),levels(1,2)); verifySize(t,levels,[3 2]);
verifyEqual(t,char(get(T.stickyLines(1,1),'Visible')),'on');
verifyEqual(t,sort(arrayfun(@(line) get(line,'Value'),findall(FO.traceAxes{1},'Tag','sticky')))',levels(1,:));
% The same threshold typed scores again and changes nothing
set(T.boxes(1),'String',num2str(automatic.swthresh,17)); typed = get(T.boxes(1),'Callback');
quiet(@() typed(T.boxes(1),[]));
FO = guidata(fig);
verifyEqual(t,FO.States(:),expected(:)); verifySubstring(t,get(FO.actionDisp,'String'),'Slow wave threshold'); verifySubstring(t,get(FO.actionDisp,'String'),': 0 s changed state');
% Another threshold changes states, says how many, and is where its lines are in both windows
set(T.boxes(1),'String',num2str(automatic.swthresh + 0.05,17));
quiet(@() typed(T.boxes(1),[]));
FO = guidata(fig);
moved = FO.States(:);
verifyGreaterThan(t,nnz(moved ~= expected(:)),0);
verifySubstring(t,get(FO.actionDisp,'String'),sprintf(': %d s changed state (U undoes it)',nnz(moved ~= expected(:))));
verifyEqual(t,get(T.message,'String'),get(FO.actionDisp,'String'));
verifyEqual(t,inUse(),[automatic.swthresh + 0.05, automatic.THthresh, automatic.MotionThresh],'AbsTol',1e-12);
verifyEqual(t,get(findall(FO.traceAxes{1},'Tag','threshold'),'Value'),automatic.swthresh + 0.05,'AbsTol',1e-12);
verifyEqual(t,get(findall(FO.traceAxes{2},'Tag','threshold'),'Value'),automatic.THthresh,'AbsTol',1e-12);
verifyEqual(t,get(T.planeLines(1),'XData'),(automatic.swthresh + 0.05)*[1 1],'AbsTol',1e-12);
verifyEqual(t,get(fig,'Name'),'States: recording *');
% It is one step of the history: undone, the states and the threshold are as before; redone, as after
quiet(@() key(fig,struct('Key','u')));
FO = guidata(fig);
verifyEqual(t,FO.States(:),expected(:)); verifyEqual(t,inUse(),[automatic.swthresh automatic.THthresh automatic.MotionThresh],'AbsTol',1e-12);
verifyEqual(t,get(findall(FO.traceAxes{1},'Tag','threshold'),'Value'),automatic.swthresh,'AbsTol',1e-12);
quiet(@() key(fig,struct('Key','y')));
FO = guidata(fig);
verifyEqual(t,FO.States(:),moved); verifyEqual(t,get(T.lines(1),'Value'),automatic.swthresh + 0.05,'AbsTol',1e-12);
% 'Automatic' brings back the threshold that scoreSleepStates found
reset = findall(T.fig,'Type','uicontrol','String','Automatic');
verifySize(t,reset,[3 1]); verifySize(t,findall(T.fig,'Type','uicontrol','String','Saved'),[3 1]);
places = cell2mat(get(reset,'Position')); [~,top] = max(places(:,2)); %that of the slow wave is the highest
callback = get(reset(top),'Callback'); quiet(@() callback(reset(top),[]));
FO = guidata(fig);
verifyEqual(t,FO.States(:),expected(:)); verifyEqual(t,get(T.lines(1),'Value'),automatic.swthresh,'AbsTol',1e-12);
% Dragged in a histogram, a threshold follows the pointer and the states are scored again when it is let go
pressed = get(T.fig,'WindowButtonDownFcn'); dragged = get(T.fig,'WindowButtonMotionFcn'); released = get(T.fig,'WindowButtonUpFcn');
place = get(T.histAxes(3),'Position'); range = get(T.histAxes(3),'XLim');
at = @(value) set(T.fig,'CurrentPoint',[place(1) + (value - range(1))/diff(range)*place(3), place(2) + place(4)/2]);
target = automatic.MotionThresh + 0.1*diff(range);
at(automatic.MotionThresh); quiet(@() pressed(T.fig,[]));
at(target); quiet(@() dragged(T.fig,[]));
FO = guidata(fig);
verifyEqual(t,get(T.lines(3),'Value'),target,'AbsTol',1e-9); verifyEqual(t,get(T.planeLines(4),'YData'),target*[1 1],'AbsTol',1e-9);
verifyEqual(t,FO.States(:),expected(:)); %not yet
quiet(@() released(T.fig,[]));
FO = guidata(fig);
verifyNotEqual(t,FO.States(:),expected(:)); verifySubstring(t,get(FO.actionDisp,'String'),'EMG threshold');
verifyEqual(t,get(findall(FO.traceAxes{3},'Tag','threshold'),'Value'),target,'AbsTol',1e-9);
verifyEqual(t,get(T.boxes(3),'String'),num2str(target,4));
quiet(@() key(fig,struct('Key','u')));
% In a plane the nearer line is taken: the EMG threshold when the pointer is at its height
place = get(T.planes(1),'Position'); across = get(T.planes(1),'XLim'); upwards = get(T.planes(1),'YLim');
set(T.fig,'CurrentPoint',[place(1) + 0.05*place(3), place(2) + (automatic.MotionThresh - upwards(1))/diff(upwards)*place(4)]);
quiet(@() pressed(T.fig,[]));
set(T.fig,'CurrentPoint',[place(1) + 0.05*place(3), place(2) + 0.5*place(4)]);
quiet(@() dragged(T.fig,[])); quiet(@() released(T.fig,[]));
FO = guidata(fig);
verifyEqual(t,get(T.lines(3),'Value'),mean(upwards),'AbsTol',1e-9); verifyEqual(t,get(T.lines(1),'Value'),automatic.swthresh,'AbsTol',1e-12);
verifyEqual(t,get(T.planeLines(2),'XData'),[across(1) automatic.swthresh],'AbsTol',1e-12); %the EMG decides at the left of the slow wave threshold only
quiet(@() key(fig,struct('Key','u')));
% At the height of the slow wave line, far above the EMG line, a press takes the slow wave threshold
set(T.fig,'CurrentPoint',[place(1) + (automatic.swthresh - across(1))/diff(across)*place(3), place(2) + 0.9*place(4)]);
quiet(@() pressed(T.fig,[]));
set(T.fig,'CurrentPoint',[place(1) + (automatic.swthresh - 0.07 - across(1))/diff(across)*place(3), place(2) + 0.9*place(4)]);
quiet(@() dragged(T.fig,[])); quiet(@() released(T.fig,[]));
verifyEqual(t,get(T.lines(1),'Value'),automatic.swthresh - 0.07,'AbsTol',1e-6); verifyEqual(t,get(T.lines(3),'Value'),automatic.MotionThresh,'AbsTol',1e-12);
quiet(@() key(fig,struct('Key','u')));
% In the plane of theta: its line, under that of the EMG, and the EMG line elsewhere
place = get(T.planes(2),'Position'); across = get(T.planes(2),'XLim'); upwards = get(T.planes(2),'YLim');
low = place(2) + 0.5*(automatic.MotionThresh - upwards(1))/diff(upwards)*place(4); %halfway up to the EMG line
set(T.fig,'CurrentPoint',[place(1) + (automatic.THthresh - across(1))/diff(across)*place(3), low]);
quiet(@() pressed(T.fig,[]));
set(T.fig,'CurrentPoint',[place(1) + (automatic.THthresh - 0.1 - across(1))/diff(across)*place(3), low]);
quiet(@() dragged(T.fig,[])); quiet(@() released(T.fig,[]));
FO = guidata(fig);
verifyEqual(t,get(T.lines(2),'Value'),automatic.THthresh - 0.1,'AbsTol',1e-6); verifyEqual(t,get(T.lines(3),'Value'),automatic.MotionThresh,'AbsTol',1e-12);
verifySubstring(t,get(FO.actionDisp,'String'),'Theta threshold');
verifyEqual(t,get(T.planeLines(3),'XData'),(automatic.THthresh - 0.1)*[1 1],'AbsTol',1e-6);
quiet(@() key(fig,struct('Key','u')));
set(T.fig,'CurrentPoint',[place(1) + 0.1*place(3), place(2) + (automatic.MotionThresh - upwards(1))/diff(upwards)*place(4)]);
quiet(@() pressed(T.fig,[]));
set(T.fig,'CurrentPoint',[place(1) + 0.1*place(3), place(2) + 0.6*place(4)]);
quiet(@() dragged(T.fig,[])); quiet(@() released(T.fig,[]));
verifyEqual(t,get(T.lines(3),'Value'),upwards(1) + 0.6*diff(upwards),'AbsTol',1e-9); verifyEqual(t,get(T.lines(2),'Value'),automatic.THthresh,'AbsTol',1e-12);
quiet(@() key(fig,struct('Key','u')));
% Without 'Sticky' a threshold has one level, and the states flicker more
set(T.stickyBoxes(1),'Value',0); unstick = get(T.stickyBoxes(1),'Callback');
quiet(@() unstick(T.stickyBoxes(1),[]));
FO = guidata(fig);
verifySubstring(t,get(FO.actionDisp,'String'),'Slow wave threshold not sticky:');
verifyEqual(t,char(get(T.stickyLines(1,1),'Visible')),'off'); verifyEmpty(t,findall(FO.traceAxes{1},'Tag','sticky'));
verifyGreaterThanOrEqual(t,nnz(diff(FO.States(:)) ~= 0),nnz(diff(expected(:)) ~= 0));
quiet(@() key(fig,struct('Key','u')));
FO = guidata(fig);
verifyEqual(t,FO.States(:),expected(:)); verifyEqual(t,get(T.stickyBoxes(1),'Value'),1);
% In the main window the dashed line of a trace is dragged in the same way
line = FO.thresholdLines(1).line; ax = FO.thresholdLines(1).axes;
verifyEqual(t,FO.thresholdLines(1).kind,1); verifyEqual(t,ax,FO.traceAxes{1});
plots = getpixelposition(FO.plotPanel); frame = getpixelposition(fig); place = get(ax,'Position'); range = get(ax,'YLim');
over = @(value) set(fig,'CurrentPoint',(plots(1:2) + [mean(FO.xplotLims), place(2) + (value - range(1))/diff(range)*place(4)].*plots(3:4))./frame(3:4));
down = get(fig,'WindowButtonDownFcn'); if iscell(down), down = down{1}; end
move = get(fig,'WindowButtonMotionFcn'); if iscell(move), move = move{1}; end
up = get(fig,'WindowButtonUpFcn'); if iscell(up), up = up{1}; end
over(automatic.swthresh); quiet(@() move(fig,[]));
verifyEqual(t,get(fig,'Pointer'),'top'); %it can be taken hold of
view = get(FO.sax{1},'XLim');
quiet(@() down(fig,[])); over(automatic.swthresh - 0.08); quiet(@() move(fig,[]));
FO = guidata(fig);
verifyEqual(t,get(line,'Value'),automatic.swthresh - 0.08,'AbsTol',1e-9); verifyEqual(t,FO.States(:),expected(:));
verifySubstring(t,get(FO.actionDisp,'String'),'let go to score again');
quiet(@() up(fig,[]));
FO = guidata(fig);
verifyNotEqual(t,FO.States(:),expected(:)); verifyEqual(t,get(FO.sax{1},'XLim'),view); %the view did not move
verifyEqual(t,get(T.lines(1),'Value'),automatic.swthresh - 0.08,'AbsTol',1e-9);
verifyEqual(t,get(findall(FO.traceAxes{1},'Tag','threshold'),'Value'),automatic.swthresh - 0.08,'AbsTol',1e-9);
% Saved, the file has the new threshold, and keeps the automatic one
quiet(@() key(fig,struct('Key','s')));
saved = load(file); saved = saved.SleepState.detectorinfo.detectionparms.SleepScoreMetrics;
verifyEqual(t,double(saved.histsandthreshs.swthresh),automatic.swthresh - 0.08,'AbsTol',1e-9);
verifyEqual(t,saved.histsandthreshs_orig.swthresh,metrics.histsandthreshs.swthresh);
end

function testTwoScoringsAreComparedSecondBySecond(t)
a = [1 1 3 3 5 5 0 3];
b = [1 3 3 3 5 1 5 NaN];
agreement = ce.sleep.compareStates(a,b);
verifyEqual(t,agreement.states,[1 3 5]); verifyEqual(t,agreement.seconds,6); %what one of them did not score is left out
verifyEqual(t,agreement.confusion,[1 1 0;0 2 0;1 0 1]);
verifyEqual(t,agreement.accuracy,4/6,'AbsTol',1e-12); verifyEqual(t,agreement.kappa,0.5,'AbsTol',1e-12);
verifyEqual(t,agreement.precision,[1/2 2/3 1],'AbsTol',1e-12); verifyEqual(t,agreement.recall,[1/2 1 1/2],'AbsTol',1e-12);
verifyEqual(t,agreement.f1,[0.5 0.8 2/3],'AbsTol',1e-12); verifyEqual(t,agreement.macroF1,mean([0.5 0.8 2/3]),'AbsTol',1e-12);
% The same scoring twice agrees fully; chosen states only
same = ce.sleep.compareStates(a,a);
verifyEqual(t,[same.accuracy same.kappa same.macroF1],[1 1 1]);
some = ce.sleep.compareStates(a,b,'states',[3 5]);
verifyEqual(t,some.confusion,[2 0;0 1]);
% Two states structs are compared at the timestamps that both have
first.idx = struct('states',[1 1 3 3],'timestamps',1:4); second.idx = struct('states',[1 1 3 3 5],'timestamps',2:6);
both = ce.sleep.compareStates(first,second);
verifyEqual(t,both.seconds,3); verifyEqual(t,both.accuracy,2/3,'AbsTol',1e-12);
verifyError(t,@() ce.sleep.compareStates([1 3],[1 3 5]),'ce:sleep:compareStates:length');
end

function testSecondsAreClusteredWithoutThresholds(t)
% Two groups that lie apart, 300 and 100 seconds, with a second in between that has no value
stream = RandStream('mt19937ar','Seed',5);
features = [randn(stream,300,2)*0.3; randn(stream,100,2)*0.3 + 4];
features(150,1) = NaN;
generator = rng;
[labels,model] = ce.sleep.clusterStates(features,2);
verifyEqual(t,rng,generator); %the random numbers of the session are left alone
verifyEqual(t,labels([1:149 151:300])',ones(1,299)); verifyEqual(t,labels(301:400)',2*ones(1,100)); verifyEqual(t,labels(150),0);
verifyEqual(t,model.counts,[299;100]); verifyEqual(t,model.centers(2,:),mean(features(301:400,:),1),'AbsTol',1e-12);
verifyEqual(t,ce.sleep.clusterStates(features,2),labels); %the same again
verifyEqual(t,ce.sleep.clusterStates(features,2,'method','kmeans'),labels);
% Smoothing gives a second that stands alone the cluster of those around it
flicker = features; flicker(50,:) = [4 4];
verifyEqual(t,subsref(ce.sleep.clusterStates(flicker,2),substruct('()',{50})),2);
verifyEqual(t,subsref(ce.sleep.clusterStates(flicker,2,'smooth',5),substruct('()',{50})),1);
verifyError(t,@() ce.sleep.clusterStates(features(1:2,:),3),'ce:sleep:clusterStates:tooFew');
end

function testTheEditorTakesOtherChannelsAndWorksWithoutItsWindow(t)
session = t.TestData.session;
base = fullfile(session.general.basePath,session.general.name);
quiet(@() SleepScope(session,'channels',[3 4 6],'motion','none','showGUI',false));
verifyEmpty(t,findall(groot,'Type','figure'));
cache = load([base,'.eegstates.mat']);
verifyEqual(t,cache.StateInfo.channels,[3 4 6]); verifyEmpty(t,cache.StateInfo.motion);
verifyEqual(t,cache.StateInfo.MotionType,'none');
% Channels that the recording does not have, and more than six
verifyError(t,@() quiet(@() SleepScope(session,'channels',[1 9],'showGUI',false)),'SleepScope:channels');
verifyError(t,@() quiet(@() SleepScope(session,'channels',[1 2 3 4 5 6 1],'showGUI',false)),'SleepScope:channels');
% Signals from the workspace in place of the LFP file
lfp = ce.lfp.load(session,[2 4]);
other = session; other.general.name = 'fromWorkspace';
quiet(@() SleepScope(other,'lfp',lfp,'motion',struct('timestamps',(0:2399)','data',rand(2400,3)),'showGUI',false));
cache = load(fullfile(session.general.basePath,'fromWorkspace.eegstates.mat'));
verifyEqual(t,cache.StateInfo.channels,[2 4]); verifyEqual(t,cache.StateInfo.MotionType,'File');
verifySize(t,cache.StateInfo.motion,size(cache.StateInfo.fspec{1}.to));
end

% ---------------------------------------------------------------------------

function closer = messageCloser()
% Closes message boxes, which SleepScope waits for, as a user would
closer = timer('ExecutionMode','fixedSpacing','Period',0.3,'TimerFcn',@(~,~) closeMessages());
start(closer);
end

function stopTimer(closer)
stop(closer); delete(closer);
end

function closeMessages()
% Only a box that is complete and waited for: one still being built must be left alone
try
    boxes = findall(groot,'Type','figure','-regexp','Tag','^Msgbox');
    for index = 1:numel(boxes)
        if strcmp(get(boxes(index),'waitstatus'),'waiting')
            delete(boxes(index));
        end
    end
catch
end
end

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
