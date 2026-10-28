function y = Insert(x,lines,where)
%Insert - Insert lines in a matrix.
%
%  USAGE
%
%    result = Insert(matrix,lines,indices)
%
%    array          matrix where the lines should be inserted
%    lines          list of values to insert
%    indices        list of (possibly repeated) matrix line numbers
%                   after which new lines should be inserted (use 0
%                   to insert before first line)
%
%  EXAMPLES
%
%    >> Insert([1;2;3;4;5],[-1;-2;-3],[0;3;5])
%
%    ans =
%
%      -1
%       1
%       2
%       3
%      -2
%       4
%       5
%      -3


% Copyright (C) 2004-2011 by Michaël Zugaro
%
% This program is free software; you can redistribute it and/or modify
% it under the terms of the GNU General Public License as published by
% the Free Software Foundation; either version 3 of the License, or
% (at your option) any later version.
% Compatibility entry point. Implementation: ce.processing.intervals.insertRows.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = x; end
if nargin >= 2, ceArgs{end+1} = lines; end
if nargin >= 3, ceArgs{end+1} = where; end
if nargout == 0
    ce.processing.intervals.insertRows(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.processing.intervals.insertRows(ceArgs{:});
    if nargout >= 1, y = ceOutputs{1}; end
end
end
