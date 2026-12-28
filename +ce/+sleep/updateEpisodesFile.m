function updateEpisodesFile(SleepState,session)
%UPDATEEPISODESFILE Keep an existing basename.SleepStateEpisodes.states.mat in step with the states.
%
%   ce.sleep.updateEpisodesFile(SleepState,session)
%
% Episodes are kept in basename.SleepState.states.mat (SleepState.episodes). A
% session scored with Buzcode also has them in a file of their own; when that
% file exists it is written again, so that it does not go out of date. A
% session without the file does not get one.

filename = fullfile(session.general.basePath,[session.general.name,'.SleepStateEpisodes.states.mat']);
if exist(filename,'file')
    ce.sleep.episodesFromStates(SleepState,session);
end

end
