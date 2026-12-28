function [SleepScoreMetrics,StatePlotMaterials] = stateMetrics(session,SleepScoreLFP,motion,varargin)
%STATEMETRICS The three signals the sleep states are scored from, and their thresholds.
%
%   [SleepScoreMetrics,StatePlotMaterials] = ce.sleep.stateMetrics(session,SleepScoreLFP,motion)
%   ... = ce.sleep.stateMetrics(session,SleepScoreLFP,motion,<options>)
%
%INPUTS
%   session         session struct (its name labels the figures)
%   SleepScoreLFP   LFP of the slow wave and theta channels, from
%                   ce.sleep.pickChannels
%   motion          movement signal, from ce_EMGFromLFP, or any struct with
%                   .timestamps (s), .data and .samplingFrequency (Hz)
%
%   (options)
%   'onSticky'      (default: false) sticky thresholds for slow waves and motion
%   'ignoretime'    time windows to leave out (default: none)
%   'window'        window of the spectrogram in seconds (default: 2)
%   'smoothfact'    smoothing window in seconds (default: 15)
%   'IRASA'         (default: true) median-smooth the spectrum before the fit
%   'ThIRASA'       (default: true) theta as the peak above the fitted spectrum
%
%OUTPUTS
%   SleepScoreMetrics
%       .broadbandSlowWave  slow wave signal, 0 to 1
%       .thratio            theta signal, 0 to 1
%       .motiondata         movement signal, 0 to 1
%       .t_clus             their timestamps (s), ignored times removed
%       .histsandthreshs    histograms and thresholds of the three signals,
%                           used by ce.sleep.determineStates and SleepScope
%       .SWchannel, .THchannel  the channels, numbered from 1
%       .SWchanID, .THchanID    the same channels numbered from 0
%   StatePlotMaterials      spectrograms for the figures and SleepScope
%
% From Buzcode (ClusterStates_GetMetrics). DLevenstein.
%
% Licence: GNU General Public License v3, as Buzcode (see +ce/+sleep/LICENSE).

%% Params
p = inputParser;
addParameter(p,'onSticky',false)
addParameter(p,'ignoretime',[])
addParameter(p,'window',2)
addParameter(p,'smoothfact',15)
addParameter(p,'IRASA',true)
addParameter(p,'ThIRASA',true)
parse(p,varargin{:})
onSticky = p.Results.onSticky;
ignoretime = p.Results.ignoretime;
window = p.Results.window;
smoothfact = p.Results.smoothfact;
IRASA = p.Results.IRASA;
ThIRASA = p.Results.ThIRASA;

%This is the sticky trigger passed through to DetermineStates via histsandthreshs
if onSticky
    stickySW = true; stickyTH=false; stickyMotion=true;
else
    stickySW = false; stickyTH=false; stickyMotion=false;
end

recordingname = session.general.name;

%Get the SW weights from SleepScoreLFP - if it's not there, use PSS
try
    SWweights = SleepScoreLFP.params.SWweights;
    SWfreqlist = SleepScoreLFP.params.SWfreqlist;
catch
    SWweights = 'PSS';
end
%% Downsample the LFP from pickChannels to 250 Hz
downsamplefactor = SleepScoreLFP.sf/250;
if downsamplefactor<1 || mod(downsamplefactor,1)~=0
    error('ce:sleep:stateMetrics:samplingRate','The LFP in SleepScoreLFP is sampled at %g Hz; 250 Hz or a whole multiple of it is needed.',SleepScoreLFP.sf)
end

swLFP = downsample(SleepScoreLFP.swLFP,downsamplefactor);
thLFP = downsample(SleepScoreLFP.thLFP,downsamplefactor);
t_LFP = downsample(SleepScoreLFP.t,downsamplefactor);
sf_LFP = SleepScoreLFP.sf/downsamplefactor;


%% Calculate broadbandslowwave metric

%Timing Parameters
noverlap = window-1; %1s dt

if strcmp(SWweights,'PSS')
    disp('Calculating SW Metric using Power Spectrum Slope')
    %Put the LFP in the right structure format
    lfp.data = swLFP;
    lfp.timestamps = t_LFP;
    lfp.samplingRate = sf_LFP;
    %Calculate PSS
    [specslope,spec] = ce.lfp.powerSpectrumSlope(lfp,window,window-noverlap,'frange',[4 90],'IRASA',IRASA);
    broadbandSlowWave = -specslope.data; %So NREM is higher as opposed to lower
    t_clus = specslope.timestamps;
    swFFTfreqs = specslope.freqs';
    specdt = 1./specslope.samplingRate;
    swFFTspec = 10.^spec.amp'; %To reverse log10 in powerSpectrumSlope

    if IRASA
        IRASAsmooth = spec.IRASAsmooth';
    end
    IRASAintercept = specslope.intercept;
    IRASAslope = specslope.data;

    % Remove transients before calculating SW histogram
    zFFTspec = modifiedZscore(log10(swFFTspec)');
    totz = modifiedZscore(abs(sum(zFFTspec,2)));
    badtimes = find(totz>3);
else
    disp(['Calculating SW Metric using ',SleepScoreLFP.params.SWWeightsName])

    freqlist = logspace(0,2,100);
    [swFFTspec,swFFTfreqs,t_clus] = spectrogram(single(swLFP),window*sf_LFP,noverlap*sf_LFP,freqlist,sf_LFP);
    t_clus = t_clus'+t_LFP(1); %Offset for scoretime start
    swFFTspec = abs(swFFTspec);
    specdt = mode(diff(t_clus));
    zFFTspec = zscore(log10(swFFTspec)');
    % Remove transients before calculating SW histogram
    totz = zscore(abs(sum(zFFTspec')));
    badtimes = find(totz>5);

    %Calculate per-bin weights onto SlowWave
    assert(isequal(swFFTfreqs,SWfreqlist),...
        'spectrogram freqs.  are not what they should be...')
    broadbandSlowWave = zFFTspec*SWweights';

end

%Smooth and 0-1 normalize
broadbandSlowWave(badtimes) = nan;
broadbandSlowWave = smoothSignal(broadbandSlowWave,smoothfact./specdt);

%% Calculate theta

% %NarrowbandTheta
f_all = [2 20];
f_theta = [5 10];

if ThIRASA && strcmp(SWweights,'PSS')
    disp('Calculating Theta Metric above PSS')
    %Put the LFP in the right structure format
    lfp.data = thLFP;
    lfp.timestamps = t_LFP;
    lfp.samplingRate = sf_LFP;
    %Calculate PSS
    [specslope,spec] = ce.lfp.powerSpectrumSlope(lfp,window,window-noverlap,...
        'nfreqs',200,'frange',f_all,'IRASA',ThIRASA);
    t_thclu = specslope.timestamps;
    specdt = 1./specslope.samplingRate;
    thFFTspec = specslope.resid';
    thFFTspec(thFFTspec<0)=0;

    IRASAsmooth_th = spec.IRASAsmooth';
    thFFTspec_raw = 10.^spec.amp';

    % Remove transients before calculating SW histogram
    zFFTspec = modifiedZscore(spec.amp);
    totz = modifiedZscore(abs(sum(zFFTspec,2)));
    badtimes_TH = find(totz>3);

    thFFTfreqs = specslope.freqs';
    thfreqs = (thFFTfreqs>=f_theta(1) & thFFTfreqs<=f_theta(2));
    thratio = max((thFFTspec(thfreqs,:)),[],1);

else
    disp('Calculating Theta Metric using power ratio')
    freqlist = logspace(log10(f_all(1)),log10(f_all(2)),100);

    [thFFTspec,thFFTfreqs,t_thclu] = spectrogram(single(thLFP),window*sf_LFP,noverlap*sf_LFP,freqlist,sf_LFP);
    t_thclu = t_thclu+t_LFP(1); %Offset for scoretime start
    specdt = mode(diff(t_thclu));
    thFFTspec = (abs(thFFTspec));

    % Find transients for calculating TH
    zFFTspec = modifiedZscore(log10(thFFTspec)');
    totz = modifiedZscore(abs(sum(zFFTspec,2)));
    badtimes_TH = find(totz>3);

    thfreqs = (thFFTfreqs>=f_theta(1) & thFFTfreqs<=f_theta(2));
    thpower = sum((thFFTspec(thfreqs,:)),1);
    allpower = sum((thFFTspec),1);

    thratio = thpower./allpower;    %Narrowband Theta
end

thratio(badtimes_TH) = nan;     %Remove transients
thratio = smoothSignal(thratio,smoothfact./specdt);


%% Remove ignoretimes (after smoothing), before normalizoing
if ~isempty(ignoretime) || ~isempty(badtimes_TH) || ~isempty(badtimes)
    ignoretimeIDX = isnan(broadbandSlowWave) | isnan(thratio);
    if ~isempty(ignoretime)
        ignoretimeIDX = ignoretimeIDX | ce_InIntervals(t_clus,ignoretime);
    end
    broadbandSlowWave(ignoretimeIDX) = [];
    thratio(ignoretimeIDX) = [];
    t_clus(ignoretimeIDX) = [];
    t_thclu(ignoretimeIDX) = [];
end
broadbandSlowWave = ce.sleep.normToRange(broadbandSlowWave,[0 1]);
thratio = ce.sleep.normToRange(thratio,[0 1]);

%% Motion
if isfield(motion,'samplingFrequency')
    dtmotion = 1/motion.samplingFrequency;
else
    dtmotion = mode(diff(motion.timestamps));
end
motion.smoothed = movingAverage(motion.data,smoothfact/dtmotion);

%remove any t_clus before/after t_emg
prMotiontime = t_clus<motion.timestamps(1) | t_clus>motion.timestamps(end);
broadbandSlowWave(prMotiontime) = []; thratio(prMotiontime) = []; t_clus(prMotiontime) = [];

%interpolate to FFT time points;
motiondata = interp1(motion.timestamps,motion.smoothed,t_clus,'nearest');

%Min/Max Normalize
motiondata = ce.sleep.normToRange(motiondata,[0 1]);


%% BELOW IS GETTING HISTOGRAMS AND THRESHOLDS FOR SCORING IN         %%
%  ce.sleep.determineStates and visualization in SleepScope           %%

%% Divide PC1 for SWS
numpeaks = 1;
numbins = 12;
while numpeaks ~=2
    [swhist,swhistbins]= hist(broadbandSlowWave,numbins);

    [~,LOCS] = findpeaks(swhist,'NPeaks',2,'SortStr','descend');
    LOCS = sort(LOCS);
    numbins = numbins+1;
    numpeaks = length(LOCS);
end

SWdiptest = hartigansDipTest(broadbandSlowWave);
betweenpeaks = swhistbins(LOCS(1):LOCS(2));
[~,diploc] = findpeaks(-swhist(LOCS(1):LOCS(2)),'NPeaks',1,'SortStr','descend');

swthresh = betweenpeaks(diploc);

%SWS time points
NREMtimes = (broadbandSlowWave >swthresh);


%% Then Divide Motion
numpeaks = 1;
numbins = 12;
if sum(isnan(motiondata))>0
   error('ce:sleep:stateMetrics:motion','The motion signal has NaN values.')
end

while numpeaks ~=2
    [MotionHist,MotionHistBins]= hist(motiondata,numbins); %changed back 6/18/19

    [~,LOCS] = findpeaks([0 MotionHist],'NPeaks',2);
    LOCS = sort(LOCS)-1;
    numbins = numbins+1;
    numpeaks = length(LOCS);
end

Motiondiptest = hartigansDipTest(motiondata);
betweenpeaks = MotionHistBins(LOCS(1):LOCS(2));
[~,diploc] = findpeaks(-MotionHist(LOCS(1):LOCS(2)),'NPeaks',1,'SortStr','descend');

MotionThresh = betweenpeaks(diploc);

MOVtimes = (broadbandSlowWave(:)<swthresh & motiondata(:)>MotionThresh);


%% Then Divide Theta (During NonMoving)
numpeaks = 1;
numbins = 12;
while numpeaks ~=2 && numbins <=25
    [THhist,THhistbins]= hist(thratio(MOVtimes==0),numbins);

    [PKS,LOCS] = findpeaks(THhist,'NPeaks',2,'SortStr','descend');
    LOCS = sort(LOCS);
    numbins = numbins+1;
    numpeaks = length(LOCS);
end

THdiptest = hartigansDipTest(thratio(MOVtimes==0));

if numpeaks ~= 2
	disp('No bimodal dip found in theta. Trying to exclude NREM...')

    numbins = 12;
    while numpeaks ~=2 && numbins <=25
        [THhist,THhistbins]= hist(thratio(NREMtimes==0 & MOVtimes==0),numbins);

        [PKS,LOCS] = findpeaks(THhist,'NPeaks',2,'SortStr','descend');
        LOCS = sort(LOCS);
        numbins = numbins+1;
        numpeaks = length(LOCS);

    end

	try
        THdiptest = hartigansDipTest(thratio(NREMtimes==0 & MOVtimes==0));
    catch
	end
end

if length(PKS)==2
    betweenpeaks = THhistbins(LOCS(1):LOCS(2));
    [~,diploc] = findpeaks(-THhist(LOCS(1):LOCS(2)),'NPeaks',1,'SortStr','descend');

    THthresh = betweenpeaks(diploc);
else
    disp('No bimodal dip found in theta. Use SleepScope to set the threshold by hand (key: A)')
    THthresh = 0;
end

histsandthreshs = struct('swhist',swhist,'swhistbins',swhistbins,'swthresh',swthresh,...
    'MotionHist',MotionHist,'MotionHistBins',MotionHistBins,'MotionThresh',MotionThresh,...
    'THhist',THhist,'THhistbins',THhistbins,'THthresh',THthresh,...
    'stickySW',stickySW,'stickyTH',stickyTH,'stickyMotion',stickyMotion);

%% Ouput Structure: StateScoreMetrics
LFPparams = SleepScoreLFP.params;
WindowParams.window = window;
WindowParams.smoothwin = smoothfact;
THchanID = SleepScoreLFP.THchanID; SWchanID = SleepScoreLFP.SWchanID;

SleepScoreMetrics = struct('broadbandSlowWave',broadbandSlowWave,'thratio',thratio,...
    'motiondata',motiondata,'t_clus',t_clus,'badtimes',badtimes,'badtimes_TH',badtimes_TH,...
    'histsandthreshs',histsandthreshs,'LFPparams',LFPparams,'WindowParams',WindowParams,...
    'THchanID',THchanID,'SWchanID',SWchanID,'recordingname',recordingname,...
    'THdiptest',THdiptest,'Motiondiptest',Motiondiptest,'SWdiptest',SWdiptest,...
    'SWchannel',SWchanID+1,'THchannel',THchanID+1);

StatePlotMaterials = struct('t_clus',t_clus,'swFFTfreqs',swFFTfreqs,'swFFTspec',swFFTspec,...
    'thFFTfreqs',thFFTfreqs,'thFFTspec',thFFTspec);
if exist('IRASAsmooth_th','var')
    StatePlotMaterials.IRASAsmooth_th = IRASAsmooth_th;
    StatePlotMaterials.thFFTspec_raw = thFFTspec_raw;

end
if exist('IRASAsmooth','var')
    StatePlotMaterials.IRASAsmooth = IRASAsmooth;
    StatePlotMaterials.IRASAintercept = IRASAintercept;
    StatePlotMaterials.IRASAslope = IRASAslope;
end

end
