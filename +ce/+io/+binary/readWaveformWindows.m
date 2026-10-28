function windows = readWaveformWindows(recording, centers, halfWidth, nChannels)
%READWAVEFORMWINDOWS Read interleaved samples without changing their precision.
% centers are sample offsets in the recording (not seconds). Each window covers
% centers-halfWidth through centers+halfWidth-1, in channel x sample x event
% order. Preserve the caller's event order and duplicate centers.
centers = centers(:);
startIndices = (centers - halfWidth)*nChannels+1;
stopIndices = (centers + halfWidth)*nChannels;
indices = cumsum(accumarray(cumsum([1;stopIndices(:)-startIndices(:)+1]), ...
    [startIndices(:);0]-[0;stopIndices(:)]-1)+1);
windows = reshape(recording.Data(indices(1:end-1)),nChannels,halfWidth*2,[]);
end
