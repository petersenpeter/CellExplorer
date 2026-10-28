function spikes = getWaveformsFromDat(spikes,session,varargin)
% Extracts raw waveforms from the binary file.
% This function is part of CellExplorer: https://cellexplorer.org/
%
% INPUTS
% Spikes struct:            https://cellexplorer.org/datastructure/data-structure-and-format/#spikes
% session metadata struct:  https://cellexplorer.org/datastructure/data-structure-and-format/#session-metadata
%
% Last edited: 21-12-2020

% Loading preferences
% Compatibility entry point. Implementation: ce.processing.waveforms.extractFromDat.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = spikes; end
if nargin >= 2, ceArgs{end+1} = session; end
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.processing.waveforms.extractFromDat(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.processing.waveforms.extractFromDat(ceArgs{:});
    if nargout >= 1, spikes = ceOutputs{1}; end
end
end
