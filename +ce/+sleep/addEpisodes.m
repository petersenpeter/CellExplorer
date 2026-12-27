function SleepState = addEpisodes(SleepState)
%ADDEPISODES Add episodes, packets and microarousals to a sleep states struct.
%
%   SleepState = ce.sleep.addEpisodes(SleepState)
%
% The intervals of ce.sleep.episodesFromStates are stored in the states struct
% itself, so that a session needs one file, basename.SleepState.states.mat:
%
%   SleepState.episodes.WAKEepisode, .NREMepisode, .REMepisode
%   SleepState.episodes.NREMpacket, .MA, .MA_REM
%   SleepState.detectorinfo.episodeparms    durations they were made with
%
% They follow from SleepState.ints by fixed rules: call this again after the
% states were changed. scoreSleepStates and SleepScope do.

episodes = ce.sleep.episodesFromStates(SleepState);
SleepState.episodes = episodes.ints;
SleepState.detectorinfo.episodeparms = episodes.detectorinfo.detectionparms.EpisodeDetectionParms;

end
