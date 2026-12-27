function [SleepStateEpisodes] = episodesFromStates(SleepState,session)
%EPISODESFROMSTATES Join scored sleep states into episodes, packets and microarousals.
%
%   SleepStateEpisodes = ce.sleep.episodesFromStates(SleepState)
%   SleepStateEpisodes = ce.sleep.episodesFromStates(SleepState,session)
%
% Imposes shortest durations and longest interruptions on the WAKE, NREM and REM
% states to make episodes, NREM packets, microarousals and microarousals in
% REM, as defined in Watson et al 2016.
%
% scoreSleepStates and SleepScope keep these intervals in the states file itself
% (SleepState.episodes, see ce.sleep.addEpisodes). With a session given here
% they are also saved as basename.SleepStateEpisodes.states.mat, the separate
% file that Buzcode writes.
%
% INPUTS
%   SleepState  states struct with
%                   SleepState.ints.NREMstate
%                   SleepState.ints.WAKEstate
%                   SleepState.ints.REMstate
%               and, when there is one, SleepState.detectorinfo
%   session     (optional) session struct; given, the result is saved
% 
% OUTPUTS
%	SleepStateEpisodes
%       .ints.WAKEepisode   WAKE states of at least 20 s, bridging
%                           interruptions of up to 40 s
%       .ints.NREMepisode   the same for NREM (interruptions up to 100 s),
%                           split where REM occurs inside
%       .ints.REMepisode    the same for REM (interruptions up to 40 s)
%       .ints.NREMpacket    NREM states of at least 30 s
%       .ints.MA            microarousals: WAKE states of up to 100 s
%       .ints.MA_REM        microarousals directly before REM
%       .detectorinfo       detector information
%
% Called through ce.sleep.addEpisodes by scoreSleepStates, and by SleepScope when
% states are saved.
%
% From Buzcode (StatesToEpisodes). Dan Levenstein & Brendon Watson 2016
%
% Licence: GNU General Public License v3, as Buzcode (see +ce/+sleep/LICENSE).
%%

if ~isfield(SleepState.ints,'NREMstate')
    SleepState.ints.NREMstate = zeros(0,2);
end
if ~isfield(SleepState.ints,'WAKEstate')
    SleepState.ints.WAKEstate = zeros(0,2);
end
if ~isfield(SleepState.ints,'REMstate')
    SleepState.ints.REMstate = zeros(0,2);
end

%Pull inputs from SleepState
NREMints =  SleepState.ints.NREMstate;
WAKEints =  SleepState.ints.WAKEstate;
REMints =  SleepState.ints.REMstate;

%Duration parameters
minPacketDuration = 30;
minWAKEEpisodeDuration = 20;
minNREMEpisodeDuration = 20;
minREMEpisodeDuration = 20;

maxMicroarousalDuration = 100;

maxWAKEEpisodeInterruption = 40;
maxNREMEpisodeInterruption = maxMicroarousalDuration;
maxREMEpisodeInterruption = 40;

detectionparms_episodes = struct('minPacketDuration',minPacketDuration,...
    'minWAKEEpisodeDuration',minWAKEEpisodeDuration,...
    'minNREMEpisodeDuration',minNREMEpisodeDuration,...
    'minREMEpisodeDuration',minREMEpisodeDuration,...
    'maxMicroarousalDuration',maxMicroarousalDuration,...
    'maxWAKEEpisodeInterruption',maxWAKEEpisodeInterruption,...
    'maxNREMEpisodeInterruption',maxNREMEpisodeInterruption,...
    'maxREMEpisodeInterruption',maxREMEpisodeInterruption);

NREMlengths = NREMints(:,2)-NREMints(:,1);
packetintervals = NREMints(NREMlengths>=minPacketDuration,:);

WAKElengths = WAKEints(:,2)-WAKEints(:,1);
MAIntervals = WAKEints(WAKElengths<=maxMicroarousalDuration,:);
WAKEIntervals = WAKEints(WAKElengths>maxMicroarousalDuration,:);

[episodeintervals{1}] = stateEpisode(WAKEints,maxWAKEEpisodeInterruption,minWAKEEpisodeDuration);
[episodeintervals{2}] = stateEpisode(NREMints,maxNREMEpisodeInterruption,minNREMEpisodeDuration);
[episodeintervals{3}] = stateEpisode(REMints,maxREMEpisodeInterruption,minREMEpisodeDuration);

%% Exclude REM from NREM Episodes (ie if the NREM Episode included REM and not just MA)
OrigNREMEpisodes = episodeintervals{2};%this will be a list of acceptable episodes
AllNewNREMEpisodes = [];%will populate this list with snippets of interrupted episodds

REMints = sortrows(REMints);
if isempty(REMints)
    NREMwRemInside = [];
else
    [~,NREMwRemInside] = ce_InIntervals(REMints(:,1),double(episodeintervals{2}));%NREMs have REM inside
end
NREMwRemInside(NREMwRemInside == 0) = [];
badNrem = unique(NREMwRemInside);
for nix = length(badNrem):-1:1%backwards bc will be cutting out episodes
    tnrem = badNrem(nix);
    thisNREMint = episodeintervals{2}(tnrem,:);
    OrigNREMEpisodes(tnrem,:) = [];%delete bad episodes from permanent list
    
    whichREMinThisNREM = ce_InIntervals(REMints(:,1),thisNREMint);
    whichREMinThisNREM = find(whichREMinThisNREM);
    for rix = 1:length(whichREMinThisNREM)%for every REM inside this NREM
        tREM = whichREMinThisNREM(rix);
        newNREMint = [thisNREMint(1,1) REMints(tREM,1)];%keep segment of NREM before start of REM
        AllNewNREMEpisodes = cat(1,AllNewNREMEpisodes,newNREMint);
        
        thisNREMint = [REMints(tREM,2) thisNREMint(1,2)];%NREM remaining after REM, for next cycle
    end
    AllNewNREMEpisodes = cat(1,AllNewNREMEpisodes,thisNREMint);%toss on whatever's left at the end
end
NREMEpisodes = cat(1,OrigNREMEpisodes,AllNewNREMEpisodes);%combine new and old
NREMEpisodes = sortrows(NREMEpisodes);%sort by start time
NREMEpisodes(diff(NREMEpisodes,[],2)<minNREMEpisodeDuration,:) = [];%get rid of too-short episodes
episodeintervals{2} = NREMEpisodes;

%% Identify MAs preceeding REM and separate them into MA_REM
%Find the MA states that are before (or between two) REM states
[ ~,~,MAInREM,~ ] = intsNextToInts(MAIntervals,REMints);
%"Real" MAs are those that are not before REM state
realMA = setdiff(1:size(MAIntervals,1),MAInREM);

MAInREM = MAIntervals(MAInREM,:);
MAIntervals = MAIntervals(realMA,:);

%% Output
% Output: SleepStateEpisodes
SleepStateEpisodes.ints.NREMepisode = episodeintervals{2};
SleepStateEpisodes.ints.REMepisode = episodeintervals{3};
SleepStateEpisodes.ints.WAKEepisode = episodeintervals{1};
SleepStateEpisodes.ints.NREMpacket = packetintervals;
SleepStateEpisodes.ints.MA = MAIntervals;
SleepStateEpisodes.ints.MA_REM = MAInREM;
if isfield(SleepState,'detectorinfo')
    SleepStateEpisodes.detectorinfo.originaldetectorinfo = SleepState.detectorinfo;
end
SleepStateEpisodes.detectorinfo.detectionparms.EpisodeDetectionParms= detectionparms_episodes;
SleepStateEpisodes.detectorinfo.detectiondate = char(datetime('now','Format','yyyy-MM-dd'));


%% Save
if exist('session','var') && ~isempty(session)
    filename = fullfile(session.general.basePath,[session.general.name,'.SleepStateEpisodes.states.mat']);
    save(filename,'SleepStateEpisodes');
end

end
