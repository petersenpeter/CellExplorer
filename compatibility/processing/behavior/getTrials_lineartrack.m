function lineartrack = getTrials_lineartrack(lineartrack, pos_limits,plots)
% Determines trials for position data along a linear track (1-dimensional path)
%
% lineartrack :
%    Required fields in struct:
%    .timestamps : timestamps in seconds
%    .position.linearized : linearized position
%
% pos_limits : two limits in 1D, e.g. [10,90]
%
% lineartrack - Added fields:
%    .trials.ab.start
%    .trials.ab.stop
%    .trials.ab.trials
%    .trials.ab.nTrials
%    .trials.ab.stateName
%    .trials.ba.*
%
%    .states.ab_ba
%    .stateNames.ab_ba
% Compatibility entry point. Implementation: ce.processing.behavior.segmentLinearTrackTrials.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = lineartrack; end
if nargin >= 2, ceArgs{end+1} = pos_limits; end
if nargin >= 3, ceArgs{end+1} = plots; end
if nargout == 0
    ce.processing.behavior.segmentLinearTrackTrials(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.processing.behavior.segmentLinearTrackTrials(ceArgs{:});
    if nargout >= 1, lineartrack = ceOutputs{1}; end
end
end
