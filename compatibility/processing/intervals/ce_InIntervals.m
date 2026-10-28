function [status,interval,index] = ce_InIntervals(values,intervals,varargin)
%InIntervals - Test which values fall in a list of intervals.
%
%  USAGE
%
%    [status,interval,index] = InIntervals(values,intervals,<options>)
%
%    values         values to test (these need not be ordered)
%    intervals      list of (start,stop) pairs
%    <options>      optional list of property-value pairs (see table below)
%
%    =========================================================================
%     Properties    Values
%    -------------------------------------------------------------------------
%     'verbose'     display information about ongoing processing
%                   (default = 'off')
%    =========================================================================
%
%  OUTPUT
%
%    status         logical indices (1 = belongs to one of the intervals,
%                   0 = belongs to none)
%    interval       for each value, the index of the interval to which
%                   it belongs (0 = none)
%    index          for each value, its index in the interval to which
%                   it belongs (0 = none)
%
%  NOTE
%
%    If the intervals overlap, the outputs 'interval' and 'index' refer to the
%    last overlapping interval (i.e. if one value belongs to intervals #7 and #8,
%    it will be listed as belonging to interval #8).
%
%  SEE
%
%    See also ConsolidateIntervals, SubtractIntervals, ExcludeIntervals,
%    Restrict, FindInInterval, CountInIntervals, PlotIntervals.

% Copyright (C) 2004-2011 by Michaël Zugaro
%
% This program is free software; you can redistribute it and/or modify
% it under the terms of the GNU General Public License as published by
% the Free Software Foundation; either version 3 of the License, or
% (at your option) any later version.

% Default values
% Compatibility entry point. Implementation: ce.processing.intervals.findMembershipLegacy.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = values; end
if nargin >= 2, ceArgs{end+1} = intervals; end
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.processing.intervals.findMembershipLegacy(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.processing.intervals.findMembershipLegacy(ceArgs{:});
    if nargout >= 1, status = ceOutputs{1}; end
    if nargout >= 2, interval = ceOutputs{2}; end
    if nargout >= 3, index = ceOutputs{3}; end
end
end
