function result=channelQuality(samples)
%CHANNELQUALITY Descriptive measurements of samples-by-channels physical data.
% RMS includes DC; range and RMS exclude NaN/Inf. Missing counts include both.
% Constant means at least two finite samples with exactly equal values. It is
% evidence about this window, not a bad-channel classification.
validateattributes(samples,{'numeric'},{'2d','real'});
n=size(samples,1); channels=size(samples,2);
result=struct('channel',(1:channels)','rms',nan(channels,1), ...
    'peakToPeak',nan(channels,1),'missingCount',zeros(channels,1), ...
    'missingPercent',nan(channels,1),'finiteCount',zeros(channels,1), ...
    'constant',false(channels,1),'samples',n);
% One channel at a time bounds scratch memory. Scaling avoids squaring large
% values directly and keeps the RMS well defined for very small amplitudes.
for channel=1:channels
    values=double(samples(:,channel)); values=values(isfinite(values));
    count=numel(values); result.finiteCount(channel)=count;
    result.missingCount(channel)=n-count;
    if n>0, result.missingPercent(channel)=100*(n-count)/n; end
    if count==0, continue; end
    scale=max(abs(values));
    if scale==0, result.rms(channel)=0;
    else, result.rms(channel)=scale*sqrt(mean((values/scale).^2)); end
    result.peakToPeak(channel)=max(values)-min(values);
    result.constant(channel)=count>=2 && result.peakToPeak(channel)==0;
end
end
