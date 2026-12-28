function [SleepScoreLFP,PickChannelStats] = pickChannels(session,varargin)
%PICKCHANNELS Pick the LFP channels that separate slow wave and theta states best.
%
%   SleepScoreLFP = ce.sleep.pickChannels(session)
%   [SleepScoreLFP,PickChannelStats] = ce.sleep.pickChannels(session,<options>)
%
% Every candidate channel is scored: for slow waves by how bimodal its slow wave
% signal is (Hartigan's dip test), for theta by how much the theta band stands
% out in its mean spectrum. The LFP of the two best channels is returned at
% 250 Hz and saved as basename.SleepScoreLFP.LFP.mat. Described in Watson et al
% 2016, with modifications.
%
%INPUT
%   session         session struct
%
%   (options)
%   'scoretime'     [start stop] in seconds to use (default: [0 Inf])
%   'ignoretime'    time windows to ignore when calculating the slow wave and
%                   theta signals (default: none)
%   'SWChannels'    channels that may be picked for slow waves (default: all)
%   'ThetaChannels' channels that may be picked for theta (default: all)
%   'rejectChannels' channels that are never picked or loaded (default: none)
%   'SWWeightsName' 'PSS' (default: slope of the power spectrum) or the name of
%                   a file with frequency weights, such as 'SWweights.mat'
%   'Notch60Hz', 'NotchUnder3Hz', 'NotchHVS', 'NotchTheta'
%                   set weights in these bands to zero; only with a weights file
%   'window'        window of the spectrogram in seconds (default: 2)
%   'smoothfact'    smoothing window in seconds (default: 15)
%   'IRASA'         (default: true) median-smooth the spectrum before the fit
%   'thIRASA'       (default: true) theta as the peak above the fitted spectrum
%   'downsamplefactor' every n-th LFP sample is used to pick (default: 5)
%   'parallel'      (default: true) score the channels in parallel, which
%                   starts a parallel pool when the Parallel Computing Toolbox
%                   is installed
%   'overwrite'     (default: false) pick again when the file exists
%   'saveFiles'     (default: false) save the file and the figure
%   'SHOWFIG'       (default: false) show the figure
%
% Channels are numbered from 1, as in the session struct.
%
%OUTPUT
%   SleepScoreLFP
%       .swLFP, .thLFP          LFP of the slow wave and the theta channel
%       .t, .sf                 its timestamps (s) and sampling rate (Hz)
%       .SWchannel, .THchannel  the channels, numbered from 1
%       .SWchanID, .THchanID    the same channels numbered from 0, as Buzcode
%                               stores them
%       .params                 the settings used
%   PickChannelStats            the scores of every candidate channel
%
% From Buzcode (PickSWTHChannel). DLevenstein and BWatson.
%
% Licence: GNU General Public License v3, as Buzcode (see +ce/+sleep/LICENSE).

p = inputParser;
addParameter(p,'scoretime',[0 Inf]);
addParameter(p,'SWWeightsName','PSS');
addParameter(p,'Notch60Hz',0);
addParameter(p,'NotchUnder3Hz',0);
addParameter(p,'NotchHVS',0);
addParameter(p,'NotchTheta',0);
addParameter(p,'SWChannels',[]);
addParameter(p,'ThetaChannels',[]);
addParameter(p,'rejectChannels',[]);
addParameter(p,'overwrite',false);
addParameter(p,'saveFiles',false,@islogical);
addParameter(p,'ignoretime',[]);
addParameter(p,'window',2);
addParameter(p,'SHOWFIG',false);
addParameter(p,'smoothfact',15);
addParameter(p,'IRASA',true);
addParameter(p,'thIRASA',true);
addParameter(p,'downsamplefactor',5);
addParameter(p,'parallel',true);
parse(p,varargin{:})
scoretime = p.Results.scoretime;
SWWeightsName = p.Results.SWWeightsName;
Notch60Hz = p.Results.Notch60Hz;
NotchUnder3Hz = p.Results.NotchUnder3Hz;
NotchHVS = p.Results.NotchHVS;
NotchTheta = p.Results.NotchTheta;
SWChannels = p.Results.SWChannels;
ThetaChannels = p.Results.ThetaChannels;
rejectchannels = p.Results.rejectChannels;
OVERWRITE = p.Results.overwrite;
saveFiles = p.Results.saveFiles;
ignoretime = p.Results.ignoretime;
window = p.Results.window;
smoothfact = p.Results.smoothfact;
IRASA = p.Results.IRASA;
thIRASA = p.Results.thIRASA;
SHOWFIG = p.Results.SHOWFIG;
downsamplefactor = p.Results.downsamplefactor;
if p.Results.parallel
    maxWorkers = 512; %as many as the pool has
else
    maxWorkers = 0; %run in this MATLAB
end

basePath = session.general.basePath;
recordingname = session.general.name;

matfilename = fullfile(basePath,[recordingname,'.SleepScoreLFP.LFP.mat']);

figfolder = fullfile(basePath,'StateScoreFigures');
if ~exist(figfolder,'dir') && saveFiles
    mkdir(figfolder)
end

%% Hist/Freqs Parms
numhistbins = 21;
histbins = linspace(0,1,numhistbins);
numfreqs = 100;
swFFTfreqs = logspace(0,2,numfreqs);
noverlap = 0; %Updated to speed up (don't need to sample at fine time resolution for channel selection)


%For SW calculation
%Load the slowwave filter weights
usePSS = strcmp(SWWeightsName,'PSS');
if usePSS
    SWweights = 'PSS';
    SWfreqlist = logspace(0.5,2,numfreqs); %replaced below by the frequencies of the fit
else
    weightsfile = SWWeightsName;
    if ~exist(weightsfile,'file')
        weightsfile = fullfile(fileparts(mfilename('fullpath')),'weights',SWWeightsName);
    end
    weights = load(weightsfile);% variables SWweights and SWfreqlist
    SWweights = weights.SWweights;
    SWfreqlist = weights.SWfreqlist;
    %Alter the filter weights if requested by the user
    if Notch60Hz; SWweights(SWfreqlist<=62.5 & SWfreqlist>=57.5) = 0; end
    if NotchUnder3Hz; SWweights(SWfreqlist<=3) = 0; end
    if NotchHVS
        SWweights(SWfreqlist<=18 & SWfreqlist>=12) = 0;
        SWweights(SWfreqlist<=10 & SWfreqlist>=4) = 0;
    end
    if NotchTheta; SWweights(SWfreqlist<=10 & SWfreqlist>=4) = 0; end

    assert(isequal(swFFTfreqs,SWfreqlist),...
        'spectrogram freqs.  are not what they should be...')
end

%For Theta Calculation
f_all = [2 20];
f_theta = [5 10];
thFFTfreqs = logspace(log10(f_all(1)),log10(f_all(2)),numfreqs);

%% Check if SleepScoreLFP has already been claculated for this recording
%If the SleepScoreLFP file already exists, load and return with SleepScoreLFP in hand
if exist(matfilename,'file') && ~OVERWRITE
    disp('SleepScoreLFP already calculated - loading from SleepScoreLFP.LFP.mat')
    saved = load(matfilename);
    if ~isfield(saved,'SleepScoreLFP')
        error('ce:sleep:pickChannels:file','%s does not contain a variable called SleepScoreLFP',matfilename)
    end
    SleepScoreLFP = saved.SleepScoreLFP;

    %Files written by Buzcode number the channels from 0 only
    if ~isfield(SleepScoreLFP,'SWchannel')
        SleepScoreLFP.SWchannel = SleepScoreLFP.SWchanID+1;
        SleepScoreLFP.THchannel = SleepScoreLFP.THchanID+1;
    end

    if ~isequal(SleepScoreLFP.params.SWWeightsName,SWWeightsName)
       disp(['SlowWave Method used for Channel selection doesn''t match, updating to ',SWWeightsName])
       SleepScoreLFP.params.SWfreqlist_selection = SleepScoreLFP.params.SWfreqlist;
       SleepScoreLFP.params.SWweights_selection = SleepScoreLFP.params.SWweights;
       SleepScoreLFP.params.SWWeightsName_selection = SleepScoreLFP.params.SWWeightsName;
       SleepScoreLFP.params.SWfreqlist = SWfreqlist;
       SleepScoreLFP.params.SWweights = SWweights;
       SleepScoreLFP.params.SWWeightsName = SWWeightsName;
    end

    PickChannelStats = [];
    return
end
disp('Picking SW and TH Channels for SleepScoreLFP.LFP.mat')

%% Pick channels to use
allchannels = 1:session.extracellular.nChannels;

%use all channels unless SWChannels and ThetaChannels are specified... if both specified then we know those are the only good ones
if sum(SWChannels)>0 && sum(ThetaChannels)>0
    goodchannels = union(SWChannels,ThetaChannels);
    badchannels = setdiff(allchannels,goodchannels);
    rejectchannels = union(rejectchannels,badchannels);
end

usechannels = setdiff(allchannels,rejectchannels);

%% Handle specific candidacy of certain channels for SW vs Theta
if sum(SWChannels)==0
    SWChannels = usechannels;
else
    SWChannels = setdiff(SWChannels,rejectchannels);
end
numSWChannels = length(SWChannels);

if sum(ThetaChannels)==0
    ThetaChannels = usechannels;
else
    ThetaChannels = setdiff(ThetaChannels,rejectchannels);
end
numThetaChannels = length(ThetaChannels);

%% Load LFP files from .lfp
allLFP = ce.lfp.load(session,usechannels,'downsample',downsamplefactor,'interval',scoretime);
Fs = allLFP.samplingRate;


%% Set up containers for parfor loop
swhists = zeros(numhistbins,numSWChannels);
dipSW = zeros(numSWChannels,1);
pssfreqs = zeros(numSWChannels,numfreqs);

THhist = zeros(numhistbins,numThetaChannels);
THmeanspec = zeros(numfreqs,numThetaChannels);
peakTH = zeros(numThetaChannels,1);

%% Get info to allow to pick SW channel
parfor (idx = 1:numSWChannels, maxWorkers)
    %Progress Counter
    ce_Counter(idx,numSWChannels,'SW Channels')
    %% Get Slow Wave signal from weighted or slope of the spectrogram
    %Calcualte Z-scored Spectrogram
    LFPchanidx = find(usechannels==SWChannels(idx));

    if usePSS
        [specslope,~] = ce.lfp.powerSpectrumSlope(allLFP,window,window-noverlap,...
            'channels',SWChannels(idx),'frange',[4 90],'nfreqs',100,'IRASA',IRASA);
        broadbandSlowWave = specslope.data;
        pssfreqs(idx,:) = specslope.freqs;
        specdt = 1./specslope.samplingRate;
        t_FFT = specslope.timestamps;

    else
        [FFTspec,~,t_FFT] = spectrogram(single(allLFP.data(:,LFPchanidx)),window*Fs,noverlap*Fs,swFFTfreqs,Fs);
        t_FFT = t_FFT+allLFP.timestamps(1); %Offset for scoretime start
        FFTspec = abs(FFTspec);
        zFFTspec = zscore(log10(FFTspec)');
        % Remove transients before calculating SW histogram
        %this should be it's own whole section - removing/detecting transients
        totz = zscore(abs(sum(zFFTspec')));
        badtimes = find(totz>5);
        zFFTspec(badtimes,:) = 0;

        specdt = mode(diff(t_FFT));
        %Calculate per-bin weights onto SlowWave
        broadbandSlowWave = zFFTspec*SWweights';

    end


    broadbandSlowWave = smoothSignal(broadbandSlowWave,smoothfact./specdt);

    %Remove ignoretimes (after smoothing), before normalizoing
    if ~isempty(ignoretime)
        ignoretimeIDX = ce_InIntervals(t_FFT,ignoretime);
        broadbandSlowWave(ignoretimeIDX) = [];  %% this introduces gaps in a continuous signal... maybe nan fill?
    end
    broadbandSlowWave = ce.sleep.normToRange(broadbandSlowWave,[0 1]);

    %% Histogram and diptest of Slow Wave Power
    [swhist]= hist(broadbandSlowWave,histbins);

    %Record the histogram and dip score for later comparison between chans
    swhists(:,idx) = swhist;
    dipSW(idx) = hartigansDipTest(sort(broadbandSlowWave));
end
if usePSS
    SWfreqlist = pssfreqs(1,:);
end

%% Get info to allow to pick Theta channel
parfor (idx = 1:numThetaChannels, maxWorkers)
    %Progress Counter
    ce_Counter(idx,numThetaChannels,'TH Channels')

    if thIRASA && usePSS %(new way... peak above 1/f)

        [specslope,~] = ce.lfp.powerSpectrumSlope(allLFP,window,window-noverlap,...
            'channels',ThetaChannels(idx),'frange',f_all,'nfreqs',100,'IRASA',thIRASA);
        specdt = 1./specslope.samplingRate;
        t_FFT = specslope.timestamps;
        thspec = specslope.resid';
        thspec(thspec<0)=0;

        thspecfreqs = specslope.freqs';
        thfreqs = (thspecfreqs>=f_theta(1) & thspecfreqs<=f_theta(2));
        thratio = max((thspec(thfreqs,:)),[],1);
        thratio = smoothSignal(thratio,smoothfact./specdt);

    else %(old way... ratio)
        %% Get spectrogram and calculate theta ratio
        LFPchanidx = find(usechannels==ThetaChannels(idx));
        [thspec,~,t_FFT] = spectrogram(single(allLFP.data(:,LFPchanidx)),window*Fs,noverlap*Fs,thFFTfreqs,Fs);
        t_FFT = t_FFT+allLFP.timestamps(1); %Offset for scoretime start
        specdt = mode(diff(t_FFT));
        thspec = (abs(thspec));

        thfreqs = (thFFTfreqs>=f_theta(1) & thFFTfreqs<=f_theta(2));
        thpower = sum((thspec(thfreqs,:)),1);
        allpower = sum((thspec),1);

        thratio = thpower./allpower;    %Narrowband Theta
        thratio = smoothSignal(thratio,smoothfact./specdt);


    end

    %Remove ignoretimes (after smoothing), before normalizoing
    if ~isempty(ignoretime)
        ignoretimeIDX = ce_InIntervals(t_FFT,ignoretime);
        thratio(ignoretimeIDX) = [];
    end
    thratio = ce.sleep.normToRange(thratio,[0 1]);
    %Histogram and diptest of Theta
    THhist(:,idx) = hist(thratio,histbins);

    %% Ratio of Theta Peak to sorrounding in mean spectrum (for selection)
    meanspec = (mean(thspec,2));
    meanthratio = sum((meanspec(thfreqs)))./sum((meanspec(:)));

    %Record the spec and peak ratio for later comparison between chans
    THmeanspec(:,idx) = meanspec;
    peakTH(idx) = meanthratio;

end
%% Sort by dip (bimodality) and pick channels
[~,dipsortSW] = sort(dipSW);
[~,dipsortTH] = sort(peakTH);

goodSWidx = dipsortSW(end); %Channel list Index of the
goodTHidx = dipsortTH(end); %best SW and theta channels

SWchannel = SWChannels(goodSWidx);      %Channel number of the
THchannel = ThetaChannels(goodTHidx);   %best SW and theta channels

%% Load the best channels at sampling frequency needed for clustering later
downsample_save = session.extracellular.srLfp./250;
swthLFP = ce.lfp.load(session,[SWchannel,THchannel],'downsample',downsample_save,'interval',scoretime);

swLFP = (swthLFP.data(:,1));
thLFP = (swthLFP.data(:,2));
t = swthLFP.timestamps;
sf = swthLFP.samplingRate;


%% SleepScoreLFP output
PickChannelStats = struct('dipSW',dipSW,'peakTH',peakTH,'SWChannels',SWChannels,...
    'ThetaChannels',ThetaChannels,'swhists',swhists,'THmeanspec',THmeanspec);

params = struct('SWfreqlist',SWfreqlist,'SWweights',SWweights,'SWWeightsName',SWWeightsName,...
    'Notch60Hz',Notch60Hz,'NotchUnder3Hz',NotchUnder3Hz,'NotchHVS',NotchHVS,...
    'NotchTheta',NotchTheta,'ignoretime',ignoretime,'window',window,...
    'smoothfact',smoothfact,'IRASA',IRASA);

SleepScoreLFP = struct('thLFP',thLFP,'swLFP',swLFP,'THchanID',THchannel-1,'SWchanID',SWchannel-1,...
    'sf',sf,'t',t,'params',params,'SWchannel',SWchannel,'THchannel',THchannel);

if saveFiles
    save(matfilename,'SleepScoreLFP');
end


%% FIGURES %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
if ~SHOWFIG && ~saveFiles
    return
end

%% Show Channels
if SHOWFIG
    chanfig =figure('visible','on');
else
    chanfig =figure('visible','off');
end
normhists = ce.sleep.normToRange(swhists,[0 numSWChannels.*0.6]);
normTHspec = ce.sleep.normToRange(THmeanspec,[0 numThetaChannels.*0.6]);
    subplot(5,2,[7 9])
        imagesc(histbins,1:numSWChannels,swhists(:,dipsortSW)')
        axis xy
        hold on
        plot(histbins,normhists',...
            'color',0.9.*[1 1 1],'linewidth',0.1)
        plot(histbins,normhists(:,goodSWidx)','k','LineWidth',1)
        ylabel('Channel #');xlabel('SW weight')
        title('SW Histogram: All Channels')

    subplot(5,2,[8 10])
        imagesc(log2(thFFTfreqs),1:numThetaChannels,THmeanspec(:,dipsortTH)')
        axis xy
        hold on
        plot(log2(thFFTfreqs),normTHspec',...
            'color',0.9.*[1 1 1],'linewidth',0.1)
        plot(log2(thFFTfreqs),normTHspec(:,goodTHidx)','k','LineWidth',1)
        ylabel('Channel #');xlabel('f (Hz)')
        logScale('x',2)
        axis xy
        title('TH Spectrum: All Channels')

    %Calculate Slow Wave for figure
    if usePSS
        [specslope,spec] = ce.lfp.powerSpectrumSlope(allLFP,window,window-noverlap,...
            'channels',SWchannel,'frange',[4 90]);
        broadbandSlowWave = specslope.data;
        specdt = 1./specslope.samplingRate;
        t_FFT = specslope.timestamps;
        t_spec = spec.timestamps;
        FFTspec = spec.amp';
        swFFTfreqs = spec.freqs;

    else
        [FFTspec,~,t_FFT] = spectrogram(single(allLFP.data(:,usechannels==SWchannel)),window*Fs,noverlap*Fs,swFFTfreqs,Fs);
        t_FFT = t_FFT+allLFP.timestamps(1); %Offset for scoretime start
        t_spec = t_FFT;
        FFTspec = abs(FFTspec);
        zFFTspec = zscore(log10(FFTspec)');
        % Remove transients before calculating SW histogram
        %this should be it's own whole section - removing/detecting transients
        totz = zscore(abs(sum(zFFTspec')));
        badtimes = find(totz>5);
        zFFTspec(badtimes,:) = 0;

        specdt = mode(diff(t_FFT));
        %Calculate per-bin weights onto SlowWave
        broadbandSlowWave = zFFTspec*SWweights';

    end

    broadbandSlowWave = smoothSignal(broadbandSlowWave,smoothfact./specdt);
    %Remove ignoretimes (after smoothing), before normalizoing
    if ~isempty(ignoretime)
        ignoretimeIDX = ce_InIntervals(t_FFT,ignoretime);
        broadbandSlowWave(ignoretimeIDX) = [];
        t_FFT(ignoretimeIDX) = [];
    end

	subplot(5,1,1:2)
        imagesc(t_spec,log2(swFFTfreqs),(FFTspec))
        axis xy; hold on
        plot(t_FFT,ce.sleep.normToRange(broadbandSlowWave,log2(swFFTfreqs([1 end]))),'k','Linewidth',0.1)
        logScale('y',2)
        ylim([log2(swFFTfreqs(1)) log2(swFFTfreqs(end))+0.2])
        xlim(t_FFT([1,end]))

        ylabel({'LFP - FFT','f (Hz)'})
        title(['SW Channel: ',num2str(SWchannel)]);


    %Calculate Theta ratio for plot/return
    [thFFTspec,thFFTfreqs,t_FFT] = spectrogram(single(allLFP.data(:,usechannels==THchannel)),window*Fs,noverlap*Fs,thFFTfreqs,Fs);
    t_FFT = t_FFT+allLFP.timestamps(1); %Offset for scoretime start
    t_spec = t_FFT;
    specdt = mode(diff(t_FFT));
    thFFTspec = (abs(thFFTspec));
    [~,mu,sig] = zscore(log10(thFFTspec)');

    thfreqs = find(thFFTfreqs>=f_theta(1) & thFFTfreqs<=f_theta(2));
    thpower = sum((thFFTspec(thfreqs,:)),1);
    allpower = sum((thFFTspec),1);

    thratio = thpower./allpower;    %Narrowband Theta
    thratio = smoothSignal(thratio,smoothfact./specdt);

    %Remove ignoretimes (after smoothing), before normalizoing
    if ~isempty(ignoretime)
        ignoretimeIDX = ce_InIntervals(t_FFT,ignoretime);
        thratio(ignoretimeIDX) = [];
        t_FFT(ignoretimeIDX) = [];
    end

    subplot(5,1,3)
        imagesc(t_spec,log2(thFFTfreqs),log10(thFFTspec))
        hold on
        plot(t_spec([1,end]),log2(f_theta([1,1])),'w')
        plot(t_spec([1,end]),log2(f_theta([2,2])),'w')
        axis xy
        plot(t_FFT,ce.sleep.normToRange(thratio,log2(thFFTfreqs([1 end]))),'k','Linewidth',0.1)
        logScale('y',2)
        colorlimits = double([min(mu)-2.5*max(sig) max(mu)+2.5*max(sig)]);
        if all(isfinite(colorlimits)) && colorlimits(2)>colorlimits(1)
            caxis(colorlimits)
        end
        ylim([log2(thFFTfreqs(1)) log2(thFFTfreqs(end))+0.2])
        ylabel({'LFP - FFT','f (Hz)'})
        title(['Theta Channel: ',num2str(THchannel)]);
        xlim(t_FFT([1,end]))
        set(gca,'XTick',[]);

if saveFiles
    saveas(chanfig,fullfile(figfolder,[recordingname,'_SWTHChannels']),'jpeg')
end
if ~SHOWFIG
    close(chanfig)
end

end
