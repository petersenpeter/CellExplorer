function events = getIntervalsFromDat(timestamps,session,varargin)
% Extracts event intervals from the binary file.
% This function is part of CellExplorer: https://cellexplorer.org/
%
% INPUTS
% events struct:            https://cellexplorer.org/datastructure/data-structure-and-format/#events
% session metadata struct:  https://cellexplorer.org/datastructure/data-structure-and-format/#session-metadata
%
% Last edited: 21-12-2020
% Compatibility entry point. Implementation: ce.processing.signals.extractEventWindows.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = timestamps; end
if nargin >= 2, ceArgs{end+1} = session; end
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.processing.signals.extractEventWindows(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.processing.signals.extractEventWindows(ceArgs{:});
    if nargout >= 1, events = ceOutputs{1}; end
end
end
