function chanCoords = generateChanCoords_Neuropixel2
% Channels coordinates chanCoords : Channels coordinates struct (probe layout)
% with x and y position for each recording channel saved to basename.chanCoords.channelinfo.mat
% with the following fields:

% x : x position of each channel (in µm; [nChannels x 1]).
% y : y position of each channel (in µm; [nChannels x 1]).
% source : how the channel coordinates were generated
% layout : poly2 layout of the probe
% shankSpacing : spacing between each shank: 250µm
% channel : Channel list ([nChannels x 1]; optional), typically 384 or 385
% verticalSpacing : Vertical spacing between channels (in µm) This works as a simple 2D representation of recordings and will help you determine the location of your neurons. It is also used to determine the spike amplitude length constant of the spike waveforms across channels.
% Compatibility entry point. Implementation: ce.processing.generateNeuropixels2Coordinates.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargout == 0
    ce.processing.generateNeuropixels2Coordinates(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.processing.generateNeuropixels2Coordinates(ceArgs{:});
    if nargout >= 1, chanCoords = ceOutputs{1}; end
end
end
