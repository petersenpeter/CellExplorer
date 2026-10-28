function [intervals,indices] = SubtractIntervals(intervals1,intervals2,varargin)
%SubtractIntervals - Subtract intervals.
%
% Given two lists of intervals, subtract from each interval in the first
% list its intersection with each of the intervals in the second list.
%
%  USAGE
%
%    [intervals,indices] = SubtractIntervals(intervals1,intervals2,<options>)
%
%    intervals1     list of reference intervals
%    intervals2     list of intervals to subtract
%    <options>      optional list of property-value pairs (see table below)
%
%    =========================================================================
%     Properties    Values
%    -------------------------------------------------------------------------
%     'strict'      intervals with common bounds are as intersecting ('on')
%                   or disjoint ('off') (default = 'off')
%    =========================================================================
%
%  OUTPUT
%
%    intervals      resulting intervals
%    indices        indices of these intervals in the original list
%
%  SEE
%
%    See also ConsolidateIntervals, ExcludeIntervals, InIntervals, Restrict,
%    FindInInterval, CountInIntervals, PlotIntervals.


% Copyright (C) 2004-2011 by Michaël Zugaro
%
% This program is free software; you can redistribute it and/or modify
% it under the terms of the GNU General Public License as published by
% the Free Software Foundation; either version 3 of the License, or
% (at your option) any later version.

% Default values
% Compatibility entry point. Implementation: ce.processing.intervals.subtract.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = intervals1; end
if nargin >= 2, ceArgs{end+1} = intervals2; end
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.processing.intervals.subtract(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.processing.intervals.subtract(ceArgs{:});
    if nargout >= 1, intervals = ceOutputs{1}; end
    if nargout >= 2, indices = ceOutputs{2}; end
end
end
