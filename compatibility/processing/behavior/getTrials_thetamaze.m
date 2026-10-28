function circular_track = getTrials_thetamaze(circular_track, maze, plots)
% Determines trials for position data along a circular_track (2-dimensional path)
%
% circular_track :
%    Required fields in struct:
%    .timestamps : timestamps in seconds
%    .position.x : x position
%    .position.y : y position
%
% maze : maza parameters
%
% plots : show summary plot?
%
% circular_track - Added fields:
%    .trials.alternation.start
%    .trials.alternation.stop
%    .trials.alternation.trials
%    .trials.alternation.nTrials
%    .trials.alternation.stateName
%
%    .states.left_right
%    .states.error
%    .stateNames.left_right
%    .stateNames.error
% Compatibility entry point. Implementation: ce.processing.behavior.segmentThetaMazeTrials.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = circular_track; end
if nargin >= 2, ceArgs{end+1} = maze; end
if nargin >= 3, ceArgs{end+1} = plots; end
if nargout == 0
    ce.processing.behavior.segmentThetaMazeTrials(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.processing.behavior.segmentThetaMazeTrials(ceArgs{:});
    if nargout >= 1, circular_track = ceOutputs{1}; end
end
end
