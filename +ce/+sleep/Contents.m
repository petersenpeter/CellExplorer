% Sleep state scoring of CellExplorer (ce.sleep)
%
% The steps behind scoreSleepStates, which scores WAKE, NREM and REM from the LFP
% of a session, and behind SleepScope, the editor for checking the result.
% Ported from Buzcode (SleepScoreMaster and TheStateEditor); see UPSTREAM.md in
% this folder for the origin, the authors and the licence.
%
% Start with
%   scoreSleepStates   - Score a session (in the root folder of CellExplorer)
%   SleepScope         - Check and edit the scoring (in the root folder)
%
% Steps of the scoring
%   pickChannels       - Pick the slow wave and the theta channel
%   stateMetrics       - Slow wave, theta and motion signals, and their thresholds
%   determineStates    - Divide time into WAKE, NREM and REM
%   stickyLevels       - The two levels of each sticky threshold
%   clusterStates      - Group the seconds by clustering their features, without thresholds
%   compareStates      - How well two scorings agree: accuracy, kappa and F1 per state
%   episodesFromStates - Join states into episodes, packets and microarousals
%   addEpisodes        - The same, stored in the states struct (SleepState.episodes)
%   updateEpisodesFile - Keep a separate episodes file of a session in step, if it has one
%   summaryFigures     - Save the summary figures
%
% Conversions
%   idxToInts          - State per timestamp to start and end times
%   intsToIdx          - Start and end times to state per second
%   normToRange        - Scale data to a range
%   updateFormat       - Give a scoring of an older Buzcode version today's field names
%
% The LFP is read with ce.lfp.load, and the slow wave signal is ce.lfp.powerSpectrumSlope.
% Needed toolboxes: Signal Processing, and Statistics and Machine Learning. With the
% Parallel Computing Toolbox the channels are picked in parallel.
%
% Channels are numbered from 1 here, as in the session struct. Files keep the
% fields SWchanID and THchanID, numbered from 0 as Buzcode writes them, next to
% SWchannel and THchannel.
