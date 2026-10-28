function windows = readWaveformWindows(recording, centers, halfWidth, nChannels)
%READWAVEFORMWINDOWS Read interleaved samples without changing their precision.
% centers are sample offsets in the recording (not seconds). Each window covers
% centers-halfWidth through centers+halfWidth-1, in channel x sample x event
% order. Preserve the caller's event order and duplicate centers.
if ~isnumeric(centers) || ~isreal(centers) || isempty(centers) || ~isvector(centers) || ...
        ~isnumeric(halfWidth) || ~isreal(halfWidth) || ~isscalar(halfWidth) || ~isfinite(halfWidth) || ...
        halfWidth < 1 || halfWidth ~= fix(halfWidth) || ...
        ~isnumeric(nChannels) || ~isreal(nChannels) || ~isscalar(nChannels) || ~isfinite(nChannels) || ...
        nChannels < 1 || nChannels ~= fix(nChannels)
    error('ce:io:InvalidWaveformWindow','Expected sample centers, a positive integer half-width and channel count.');
end
centers = centers(:);
if any(~isfinite(centers) | centers ~= fix(centers) | centers-halfWidth < 0 | ...
        centers+halfWidth > floor(numel(recording.Data)/nChannels))
    error('ce:io:InvalidWaveformWindow','Requested waveform window lies outside complete recording frames.');
end
startIndices = (centers - halfWidth)*nChannels+1;
stopIndices = (centers + halfWidth)*nChannels;
indices = cumsum(accumarray(cumsum([1;stopIndices(:)-startIndices(:)+1]), ...
    [startIndices(:);0]-[0;stopIndices(:)]-1)+1);
windows = reshape(recording.Data(indices(1:end-1)),nChannels,halfWidth*2,[]);
end
