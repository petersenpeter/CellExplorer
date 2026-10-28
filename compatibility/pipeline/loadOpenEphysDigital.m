function openephysDig = loadOpenEphysDigital(session)
% function to load digital inputs from Open Ephys and align the data properly
%
% INPUT
% session: session struct
%
% OUTPUTS
% openephysDig.on: on-state changes for each TTL line [in seconds], on{L} for line L (1-indexed)
% openephysDig.off: off-state changes for each TTL line [in seconds]
% openephysDig.ttlLines: TTL lines with at least one state change
% openephysDig.nOnPrFile, nOffPrFile, nTimestampsPrFile: counts per epoch for line 1 (also set for a single epoch)
%
% The states arrays hold the signed line number of each event (+L rising, -L falling) in both the
% legacy (channel_states.npy) and the new (states.npy) format.
%
% By Peter Petersen
% petersen.peter@gmail.com


% Load TTL data
% Each path must contain either:
% Legacy format:
%   1. timestamps.npy
%   2. channel_states.npy
%   3. channels.npy
%   4. full_words.npy
% New format:
%   1. timestamps.npy
%   2. states.npy
%   3. sample_numbers.npy
%   4. full_words.npy
% Compatibility entry point. Implementation: ce.pipeline.importOpenEphysDigital.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = session; end
if nargout == 0
    ce.pipeline.importOpenEphysDigital(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.pipeline.importOpenEphysDigital(ceArgs{:});
    if nargout >= 1, openephysDig = ceOutputs{1}; end
end
end
