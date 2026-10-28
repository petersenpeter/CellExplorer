function [session,noiseLevel] = getBadChannelsFromDat(session,varargin)
% Extracts samples from the binary file to determine bad channels.
% This function is part of CellExplorer: https://cellexplorer.org/
%
% INPUT + varargin described below
% session metadata struct:  https://cellexplorer.org/datastructure/data-structure-and-format/#session-metadata
%
% By Peter Petersen
% petersen.peter@gmail.com
% Last edited: 22-12-2020
% Compatibility entry point. Implementation: ce.processing.waveforms.detectBadChannels.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = session; end
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.processing.waveforms.detectBadChannels(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.processing.waveforms.detectBadChannels(ceArgs{:});
    if nargout >= 1, session = ceOutputs{1}; end
    if nargout >= 2, noiseLevel = ceOutputs{2}; end
end
end
