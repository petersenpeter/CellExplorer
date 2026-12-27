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
%   episodesFromStates - Join states into episodes, packets and microarousals
%   summaryFigures     - Save the summary figures
%
% Conversions
%   idxToInts          - State per timestamp to start and end times
%   intsToIdx          - Start and end times to state per second
%   normToRange        - Scale data to a range
%
% The LFP is read with ce.lfp.load, and the slow wave signal is ce.lfp.powerSpectrumSlope.
%
% Channels are numbered from 1 here, as in the session struct. Files keep the
% fields SWchanID and THchanID, numbered from 0 as Buzcode writes them, next to
% SWchannel and THchannel.
