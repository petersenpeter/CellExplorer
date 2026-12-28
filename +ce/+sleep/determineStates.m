function [ints, idx, MinTimeWindowParms] = determineStates(...
    SleepScoreMetrics,MinTimeWindowParms,histsandthreshs)
%DETERMINESTATES Divide time into WAKE, NREM and REM from the scoring signals.
%
%   [ints,idx,MinTimeWindowParms] = ce.sleep.determineStates(SleepScoreMetrics)
%   ... = ce.sleep.determineStates(SleepScoreMetrics,MinTimeWindowParms,histsandthreshs)
%
%INPUTS
%   SleepScoreMetrics   from ce.sleep.stateMetrics
%   MinTimeWindowParms  (optional) shortest durations in seconds, a struct with
%                       minSWSsecs, minWnexttoREMsecs, minWinREMsecs,
%                       minREMinWsecs, minREMsecs, minWAKEsecs (default: 6 each)
%   histsandthreshs     (optional) thresholds to use in place of those in
%                       SleepScoreMetrics, for example set by hand in SleepScope
%
%OUTPUTS
%   ints    .WAKEstate, .NREMstate, .REMstate: [n x 2] start and end times (s)
%   idx     .states (1 WAKE, 3 NREM, 5 REM, 0 none), .timestamps, .statenames
%
% From Buzcode (ClusterStates_DetermineStates). DLevenstein and BWatson.
%
% Licence: GNU General Public License v3, as Buzcode (see +ce/+sleep/LICENSE).

%% Basic parameters
% Min Win Parameters (s)
if ~exist('MinTimeWindowParms','var') || isempty(MinTimeWindowParms)
    MinTimeWindowParms = struct('minSWSsecs',6,'minWnexttoREMsecs',6,'minWinREMsecs',6,...
        'minREMinWsecs',6,'minREMsecs',6,'minWAKEsecs',6);
end
minSWSsecs = MinTimeWindowParms.minSWSsecs;
minWnexttoREMsecs = MinTimeWindowParms.minWnexttoREMsecs;
minREMinWsecs = MinTimeWindowParms.minREMinWsecs;
minREMsecs = MinTimeWindowParms.minREMsecs;
minWAKEsecs = MinTimeWindowParms.minWAKEsecs;

% thresholds: those handed in, otherwise those found by stateMetrics
if ~exist('histsandthreshs','var') || isempty(histsandthreshs)
    histsandthreshs = SleepScoreMetrics.histsandthreshs;
end
broadbandSlowWave = SleepScoreMetrics.broadbandSlowWave;
thratio = SleepScoreMetrics.thratio;
motiondata = SleepScoreMetrics.motiondata;
t_clus = SleepScoreMetrics.t_clus;
swthresh = histsandthreshs.swthresh;
THthresh = histsandthreshs.THthresh;
MotionThresh = histsandthreshs.MotionThresh;

%% Thresholds to states

%This switch turns on a "schmidt trigger", or sticky trigger,
%which means that threshold crossings have to reach the
%midpoint between the dip and the opposite peak, this
%reduces noise. Passed through via histsandthreshs from checkboxes in
%SleepScope or 'stickytrigger',true in scoreSleepStates via stateMetrics
stickySW = isfield(histsandthreshs,'stickySW') && histsandthreshs.stickySW;
stickyTH = isfield(histsandthreshs,'stickyTH') && histsandthreshs.stickyTH;
stickyMotion = isfield(histsandthreshs,'stickyMotion') && histsandthreshs.stickyMotion;
scoreQW = isfield(histsandthreshs,'scoreQW') && histsandthreshs.scoreQW;

[~,~,~,~,NREMtimes] = bimodalThreshold(broadbandSlowWave(:),'startbins',15,...
    'setthresh',swthresh,'diptest',false,'Schmidt',stickySW,'0Inf',true);

[~,~,~,~,hightheta] = bimodalThreshold(thratio(:),'startbins',15,...
    'setthresh',THthresh,'diptest',false,'Schmidt',stickyTH,'0Inf',true);

[~,~,~,~,highMotion] = bimodalThreshold(motiondata(:),'startbins',15,...
    'setthresh',MotionThresh,'diptest',false,'Schmidt',stickyMotion,'0Inf',true);

REMtimes = (~NREMtimes & ~highMotion & hightheta);

%ACTIVE/QUIET WAKE:
WAKEtimes = ~NREMtimes & ~REMtimes;
QWAKEtimes =  WAKEtimes & ~hightheta; %Used later if QWake scored

%%
%Start/end offset due to FFT

%Construct IDX STRUCTURE FOR idxToInts
IDX.statenames = {'WAKE','','NREM','','REM'};
IDX.timestamps = t_clus; %Timestamps pulled from clustering (in stateMetrics)
IDX.states = zeros(size(IDX.timestamps));
IDX.states(NREMtimes) = 3;
IDX.states(REMtimes) = 5;
IDX.states(WAKEtimes) = 1;

if scoreQW
    IDX.states(QWAKEtimes) = 2;
    IDX.statenames{2} = 'QWAKE';
end
%% Fill in gaps with 0, by converting to intervals and then back to indices/timestamps
INT = ce.sleep.idxToInts(IDX);
IDX = ce.sleep.intsToIdx(INT,'statenames',{'WAKE','','NREM','','REM'});
%% Minimum Interuptions



%Make the following repeated chunks of code into a single function.

%Short NREM -> WAKE
Sdur = diff(INT.NREMstate,[],2);
shortSints = Sdur<=minSWSsecs;
shortSidx = ce_InIntervals(IDX.timestamps,INT.NREMstate(shortSints,:));
IDX.states(shortSidx) = 1;   
INT = ce.sleep.idxToInts(IDX);

%Short WAKE (next to REM) -> REM
Wdur = diff(INT.WAKEstate,[],2);
shortWints = Wdur<=minWnexttoREMsecs;
[~,~,WRints,~] = intsNextToInts(INT.WAKEstate,INT.REMstate,1);
[~,~,~,RWints] = intsNextToInts(INT.REMstate,INT.WAKEstate,1);
shortWRidx = ce_InIntervals(IDX.timestamps,INT.WAKEstate(shortWints & (WRints | RWints),:));
IDX.states(shortWRidx) = 5;   
INT = ce.sleep.idxToInts(IDX);

%Short REM (in WAKE) -> WAKE
Rdur = diff(INT.REMstate,[],2);
shortRints =Rdur<=minREMinWsecs;
[~,~,~,WRints] = intsNextToInts(INT.WAKEstate,INT.REMstate,1);
[~,~,RWints,~] = intsNextToInts(INT.REMstate,INT.WAKEstate,1);
shortRWidx = ce_InIntervals(IDX.timestamps,INT.REMstate(shortRints & (WRints & RWints),:));
IDX.states(shortRWidx) = 1;   
INT = ce.sleep.idxToInts(IDX);

%Remaining Short REM (in NREM) -> WAKE
Rdur = diff(INT.REMstate,[],2);
shortRints = Rdur<=minREMsecs;
shortRidx = ce_InIntervals(IDX.timestamps,INT.REMstate(shortRints,:));
IDX.states(shortRidx) = 1;   
INT = ce.sleep.idxToInts(IDX);

%WAKE   (to SWS)     essentiall a minimum MA time
Wdur = diff(INT.WAKEstate,[],2);
shortWints = Wdur<=minWAKEsecs;
shortWidx = ce_InIntervals(IDX.timestamps,INT.WAKEstate(shortWints,:));
IDX.states(shortWidx) = 3;   
INT = ce.sleep.idxToInts(IDX);

%SWS  (to NonMOV)
Sdur = diff(INT.NREMstate,[],2);
shortSints = Sdur<=minSWSsecs;
shortSidx = ce_InIntervals(IDX.timestamps,INT.NREMstate(shortSints,:));
IDX.states(shortSidx) = 1;   
INT = ce.sleep.idxToInts(IDX);

%% Output

ints = INT;
idx = IDX;

end
