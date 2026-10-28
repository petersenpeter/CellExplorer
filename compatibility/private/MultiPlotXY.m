function p = MultiPlotXY(varargin)
%MultiPlotXY - Plot two columns of each input matrix against each other.
%
% Plot the second column of each input matrix as a function of the first column.
% Optionally, alternative pairs of columns can be plotted against each other.
%
%  USAGE
%
%    p = MultiPlotXY(X,columns,Y,columns,...,<options>)
%
%    X              the first data to plot
%    columns        optional pair of columns to plot
%    Y              the second data to plot
%    columns        optional pair of columns to plot
%    ...            additional data and column indices
%    <options>      options for function <a href="matlab:help plot">plot</a>
%

% Copyright (C) 2004-2011 by Michaël Zugaro
%
% This program is free software; you can redistribute it and/or modify
% it under the terms of the GNU General Public License as published by
% the Free Software Foundation; either version 3 of the License, or
% (at your option) any later version.
% Compatibility entry point. Implementation: ce.plotting.plotMultipleTraces.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.plotting.plotMultipleTraces(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.plotting.plotMultipleTraces(ceArgs{:});
    if nargout >= 1, p = ceOutputs{1}; end
end
end
