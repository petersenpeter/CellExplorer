function coefficients=spikeWaveformPCA(samples,raster,sr,duration,channels)
%SPIKEWAVEFORMPCA Legacy NeuroScope2 waveform PCA, independent of graphics.
% Preserve the original convention: waveform samples are observations and
% spikes are variables. These are coefficients, not conventional PCA scores.
coefficients=zeros(0,2);
width=.0008; halfWidth=round(width*sr);
if isempty(samples) || isempty(raster) || halfWidth<1 || isempty(channels), return; end
keep=raster.times>width & raster.times<duration-width & ismember(raster.channel,channels);
indices=raster.idx(keep);
indices=indices(isfinite(indices) & indices==fix(indices) & ...
    indices-halfWidth>=0 & indices+halfWidth<=size(samples,1));
if numel(indices)<2, return; end
nChannels=numel(channels);
starts=(indices-halfWidth)*nChannels+1;
stops=(indices+halfWidth)*nChannels;
pull=cumsum(accumarray(cumsum([1;stops(:)-starts(:)+1]),[starts(:);0]-[0;stops(:)]-1)+1);
values=samples(:,channels)';
waveforms=reshape(values(pull(1:end-1)),nChannels,halfWidth*2,[]);
waveforms=reshape(permute(waveforms,[2,1,3]),nChannels*halfWidth*2,[]);
coefficients=pca(waveforms,'NumComponents',2);
% A rank-deficient input can return fewer components. Keep a finite second
% coordinate rather than indexing a nonexistent column or dividing by zero.
if size(coefficients,2)<2, coefficients(:,end+1:2)=0; end
end
