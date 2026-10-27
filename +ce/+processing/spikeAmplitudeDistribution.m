function [counts,centers,amplitudes]=spikeAmplitudeDistribution(samples,raster,sr,duration,width)
%SPIKEAMPLITUDEDISTRIBUTION Legacy peak-to-peak waveform histogram.
% Units follow samples; the caller owns source/filter/display scaling choices.
counts=[]; centers=[]; amplitudes=[]; halfWidth=round(width*sr);
if isempty(samples) || isempty(raster) || halfWidth<1, return; end
keep=raster.times>width & raster.times<duration-width;
channels=raster.channel(keep); times=raster.times(keep);
for channel=reshape(unique(channels),1,[])
    indices=round(times(channels==channel)*sr);
    indices=indices(isfinite(indices) & indices-halfWidth>=0 & indices+halfWidth<=size(samples,1));
    if isempty(indices), continue; end
    starts=indices-halfWidth+1; stops=indices+halfWidth;
    pull=cumsum(accumarray(cumsum([1;stops(:)-starts(:)+1]),[starts(:);0]-[0;stops(:)]-1)+1);
    values=samples(:,channel)';
    waveforms=reshape(double(values(pull(1:end-1))),halfWidth*2,[]);
    amplitudes=[amplitudes,max(waveforms)-min(waveforms)]; %#ok<AGROW>
end
if isempty(amplitudes), return; end
% Retain the original 20 edges and rounding for nonzero data. A flat signal
% needs distinct edges; otherwise histcounts rejects the all-zero edge vector.
upper=ceil(max(amplitudes)/10)*10;
if ~isfinite(upper), counts=[]; centers=[]; return; end
if upper<=0, upper=10; end
[counts,edges]=histcounts(amplitudes,linspace(0,upper,20));
centers=edges(1:end-1)+diff(edges(1:2))/2;
end
