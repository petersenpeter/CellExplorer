function chanCoords = generateChanCoords_Neuropixel1
% Channels coordinates chanCoords : Channels coordinates struct (probe layout) for Neuropixels 1.0
% (staggered, 70 µm wide single shank, 960 electrodes) with x and y position for each electrode,
% indexed by electrode number (1-indexed: electrode index + 1). Same fields as
% generateChanCoords_Neuropixel2.
%
% Geometry (as in SpikeGLX/SGLXMetaToCoords, np1_stag_70um): electrode e (0-indexed) sits in row
% floor(e/2) and column mod(e,2); x = column*32 + 27 µm on even rows and + 11 µm on odd rows;
% y = row*20 µm.
% Compatibility entry point. Implementation: ce.processing.generateNeuropixels1Coordinates.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargout == 0
    ce.processing.generateNeuropixels1Coordinates(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.processing.generateNeuropixels1Coordinates(ceArgs{:});
    if nargout >= 1, chanCoords = ceOutputs{1}; end
end
end
