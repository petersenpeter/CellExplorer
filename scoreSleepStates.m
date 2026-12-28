function SleepState = scoreSleepStates(session,varargin)
%SCORESLEEPSTATES Score WAKE, NREM and REM sleep states from the LFP of a session.
%
%   SleepState = scoreSleepStates(session)
%   SleepState = scoreSleepStates(basepath)
%   SleepState = scoreSleepStates             uses the current folder
%   SleepState = scoreSleepStates(session,<options>)
%
% States are scored from three signals: broadband slow wave power and theta from
% two LFP channels that are picked automatically, and muscle tone estimated from
% the correlation of the LFP across channels (EMG from LFP).
%
% If you use this scoring in your research, please cite the paper that
% describes the method:
%   Watson BO, Levenstein D, Greene JP, Gelinas JN, Buzsaki G (2016). Network
%   homeostasis and state dynamics of neocortical sleep. Neuron 90(4):839-852.
%   https://doi.org/10.1016/j.neuron.2016.03.036
%
% It is strongly recommended that you
%   1) mark bad (noisy) channels in the session metadata before scoring
%      (gui_session, channel tag 'Bad'),
%   2) use 'ignoretime' to leave out time windows with opto stimulation or
%      behavior with electrical noise,
%   3) check the scoring in SleepScope afterwards. Its key A lets you refine
%      the thresholds.
%
%INPUT
%   session         session struct, or the path of a session folder. The folder
%                   needs basename.lfp, or basename.eeg.
%
%   OPTIONS
%   'overwrite'     (default: false) Compute every step again, and replace
%                   manual scoring as well
%   'ignoreManual'  (default: false) Replace manual scoring from SleepScope
%   'savebool'      (default: true) Save anything
%   'scoretime'     Window of time to score. Default: [0 Inf]
%                   NOTE: must be a continous interval
%   'ignoretime'    Time intervals within scoretime to ignore
%                   (for example, opto stimulation or behavior with artifacts)
%   'winparms'      [FFT window , smooth window] in seconds (Default: [2 15])
%   'SWWeightsName' Default 'PSS': slow waves from the slope of the power
%                   spectrum. If this doesn't work, try 'SWweights.mat', or
%                   'SWweightsHPC.mat' for hippocampal recordings (files with
%                   frequency weights in +ce/+sleep/weights).
%   'Notch60Hz'     With a weights file: set the 57.5-62.5 Hz band to zero
%                   (electrical noise). Default: 0
%   'NotchUnder3Hz' With a weights file: set the 0-3 Hz band to zero (poor
%                   grounding, low frequency movement transients). Default: 0
%   'NotchHVS'      With a weights file: set the 4-10 and 12-18 Hz bands to
%                   zero (prominent high voltage spindles). Default: 0
%   'NotchTheta'    With a weights file: set the 4-10 Hz band to zero. Default: 0
%   'stickytrigger' (default: true) "Sticky" thresholds for slow waves and
%                   muscle tone: a signal must reach halfway between the
%                   threshold and the opposite peak to count as crossing
%                   (reduces flickering)
%   'SWChannels'    Channels that may be picked for the slow wave signal
%                   (default: all)
%   'ThetaChannels' Channels that may be picked for the theta signal
%                   (default: all)
%   'rejectChannels' Channels to leave out, in addition to those tagged Bad in
%                   the session
%   'saveLFP'       (default: true) Save basename.SleepScoreLFP.LFP.mat
%   'parallel'      (default: true) Pick the channels in parallel, which starts
%                   a parallel pool when the Parallel Computing Toolbox is
%                   installed
%   'noPrompts'     (default: true) Set to false to see the figures and to be
%                   asked whether to open SleepScope afterwards
%
% Channels are numbered from 1, as in the session struct. (Buzcode's
% SleepScoreMaster numbers them from 0.)
%
%OUTPUT
%   SleepState      states struct, saved as basename.SleepState.states.mat
%       .ints       .WAKEstate, .NREMstate, .REMstate: [n x 2] start and end
%                   times in seconds
%       .idx        .states (1 WAKE, 3 NREM, 5 REM, 0 not scored), one per
%                   second, with .timestamps and .statenames
%       .episodes       episodes, NREM packets and microarousals, joined
%                       from the states (see ce.sleep.episodesFromStates)
%       .detectorinfo   settings, scoring signals and thresholds
%       .AutoScoreInts  with manual scoring kept: what was scored automatically
%
% Also saved in the session folder:
%   basename.SleepScoreLFP.LFP.mat          LFP of the two channels picked
%   basename.EMGFromLFP.LFP.mat             muscle tone estimated from the LFP
%   StateScoreFigures                       folder with summary figures
%
% From Buzcode, where this function is SleepScoreMaster. DLevenstein and
% BWatson 2015/16. Adapted to CellExplorer and its session metadata.
%
% Licence: GNU General Public License v3, as Buzcode (see +ce/+sleep/LICENSE).

%% Session
if ~exist('session','var') || isempty(session)
    session = loadSession(pwd);
elseif ischar(session) || isstring(session)
    session = loadSession(char(session));
end
basepath = session.general.basePath;
basename = session.general.name;

disp(['Scoring Recording: ',basename]);

%% inputParse for Optional Inputs and Defaults
p = inputParser;
addParameter(p,'overwrite',false)
addParameter(p,'savebool',true)
addParameter(p,'scoretime',[0 Inf])
addParameter(p,'ignoretime',[])
addParameter(p,'SWWeightsName','PSS')
addParameter(p,'Notch60Hz',0)
addParameter(p,'NotchUnder3Hz',0)
addParameter(p,'NotchHVS',0)
addParameter(p,'NotchTheta',0)
addParameter(p,'SWChannels',[])
addParameter(p,'ThetaChannels',[])
addParameter(p,'rejectChannels',[]);
addParameter(p,'noPrompts',true);
addParameter(p,'stickytrigger',true);
addParameter(p,'saveLFP',true);
addParameter(p,'winparms',[2 15]);
addParameter(p,'ignoreManual',false)
addParameter(p,'parallel',true)
parse(p,varargin{:})
overwrite = logical(p.Results.overwrite);
savebool = logical(p.Results.savebool);
scoretime = p.Results.scoretime;
ignoretime = p.Results.ignoretime;
SWWeightsName = p.Results.SWWeightsName;
SWChannels = p.Results.SWChannels;
ThetaChannels = p.Results.ThetaChannels;
rejectChannels = p.Results.rejectChannels;
noPrompts = logical(p.Results.noPrompts);
stickytrigger = p.Results.stickytrigger;
saveLFP = p.Results.saveLFP;
winparms = p.Results.winparms;
ignoreManual = p.Results.ignoreManual;

sleepstatepath = fullfile(basepath,[basename,'.SleepState.states.mat']);

%% Check for existing Manual Scoring
if exist(sleepstatepath,'file') && ~overwrite && ~ignoreManual
   SleepState_old = load(sleepstatepath);
   if isfield(SleepState_old.SleepState,'detectorinfo') && isfield(SleepState_old.SleepState.detectorinfo,'LastManualUpdate')
       disp(['Manual scoring detected... will update the SleepScoreMetrics and AutoScoreInts, ',...
        'but keep previous (manual) scoring.'])
       disp(['To overwrite manual scoring use ''ignoreManual'',true ',...
           'or ''overwrite'',true to overwrite all metrics.'])
       ManScore.ints = SleepState_old.SleepState.ints;
       ManScore.idx = SleepState_old.SleepState.idx;
       ManScore.LastManualUpdate = SleepState_old.SleepState.detectorinfo.LastManualUpdate;
   end
end

%% Get channels not to use
% check that SW/Theta channels exist in rec..
allchannels = 1:session.extracellular.nChannels;
if ~all(ismember(SWChannels(SWChannels~=0),allchannels))
    error('scoreSleepStates:channels','Some of the ''SWChannels'' are not channels of this recording (channels are numbered from 1).')
end
if ~all(ismember(ThetaChannels(ThetaChannels~=0),allchannels))
    error('scoreSleepStates:channels','Some of the ''ThetaChannels'' are not channels of this recording (channels are numbered from 1).')
end

%Bad channels of the session
rejectChannels = unique([rejectChannels(:)',get_bad_channels(session)]);

if isempty(rejectChannels)
    disp('No rejected channels - it''s recommended you identify noisy channels to ignore')
end

%% GET A MOTION SIGNAL
% Load/Calculate EMG based on cross-shank correlations
% (high frequency correlation signal = high EMG).
% Schomburg E.W. Neuron 84, 470-485. 2014)
motion = ce_EMGFromLFP(session,'overwrite',overwrite,...
    'rejectChannels',rejectChannels,'noPrompts',noPrompts,...
    'saveMat',savebool);

%% DETERMINE BEST SLOW WAVE AND THETA CHANNELS
%Determine the best channels for Slow Wave and Theta separation.
%Described in Watson et al 2016, with modifications
SleepScoreLFP = ce.sleep.pickChannels(session,...
    'scoretime',scoretime,'SWWeightsName',SWWeightsName,...
    'Notch60Hz',p.Results.Notch60Hz,'NotchUnder3Hz',p.Results.NotchUnder3Hz,...
    'NotchHVS',p.Results.NotchHVS,'NotchTheta',p.Results.NotchTheta,...
    'SWChannels',SWChannels,'ThetaChannels',ThetaChannels,'rejectChannels',rejectChannels,...
    'overwrite',overwrite,'ignoretime',ignoretime,...
    'saveFiles',saveLFP&&savebool,'SHOWFIG',~noPrompts,'parallel',p.Results.parallel,...
    'window',winparms(1),'smoothfact',winparms(2),'IRASA',true);

%% CLUSTER STATES BASED ON SLOW WAVE, THETA, EMG

%Calculate the scoring metrics: broadbandLFP, theta, EMG
disp('Quantifying metrics for state scoring')
[SleepScoreMetrics,StatePlotMaterials] = ce.sleep.stateMetrics(...
    session,SleepScoreLFP,motion,...
    'onSticky',stickytrigger,'ignoretime',ignoretime,...
    'window',winparms(1),'smoothfact',winparms(2),...
    'IRASA',true,'ThIRASA',true);

%Use the calculated scoring metrics to divide time into states
disp('Clustering States Based on EMG, SW, and TH LFP channels')
[ints,idx,MinTimeWindowParms] = ce.sleep.determineStates(SleepScoreMetrics);

%% RECORD PARAMETERS from scoring
detectionparms.userinputs = p.Results;
detectionparms.userinputs.MotionSource = 'EMGfromLFP';
detectionparms.MinTimeWindowParms = MinTimeWindowParms;
detectionparms.SleepScoreMetrics = SleepScoreMetrics;
detectionparms.MotionSource = 'EMGfromLFP';

% note and keep special version of original hists and threshs

SleepState.ints = ints;
SleepState.idx = idx;
SleepState.detectorinfo.detectorname = 'scoreSleepStates';
SleepState.detectorinfo.detectionparms = detectionparms;
SleepState.detectorinfo.detectionparms.histsandthreshs_orig = detectionparms.SleepScoreMetrics.histsandthreshs;
SleepState.detectorinfo.detectiondate = char(datetime('now','Format','yyyy-MM-dd'));
SleepState.detectorinfo.StatePlotMaterials = StatePlotMaterials;

%Put old manual scoring back in
if exist('ManScore','var')
    SleepState.AutoScoreInts = SleepState.ints;
    SleepState.ints = ManScore.ints;
    SleepState.idx = ManScore.idx;
    SleepState.detectorinfo.LastManualUpdate = ManScore.LastManualUpdate;
end

%% JOIN STATES INTO EPISODES
SleepState = ce.sleep.addEpisodes(SleepState);

%Saving SleepStates
if savebool
    save(sleepstatepath,'SleepState','-v7.3');
    ce.sleep.updateEpisodesFile(SleepState,session);

    %% MAKE THE STATE SCORE OUTPUT FIGURE
    ce.sleep.summaryFigures(SleepState,session,~noPrompts);
end

disp(['Sleep Score ',basename,': Complete!']);

%% PROMPT USER TO MANUALLY CHECK DETECTION WITH SLEEPSCOPE
if ~noPrompts
    str = input('Would you like to check the scoring with SleepScope? [Y/N] ','s');
    switch str
        case {'Y','y',''}
            SleepScope(session)
        case {'N','n'}
        otherwise
            disp('Unknown input. Open SleepScope when you want to check the scoring.')
    end
end

end
