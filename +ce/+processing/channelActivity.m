function result=channelActivity(samples,sr,metric,threshold,polarity)
%CHANNELACTIVITY Current-window measurements of physical samples in microvolts.
% Detection: selected-polarity entries after 300-3000 Hz, third-order Butterworth
% zero-phase filtering; 1 ms dead time; discard 10 ms at either window edge.
% Power: mean-removed, periodic-Hann periodogram integrated over the band.
% Channels containing missing values are unavailable for spectral/detection
% measures; do not concatenate across gaps. No file IO or display scaling.
if nargin<4, threshold=50; end
if nargin<5, polarity='negative'; end
polarity=validatestring(polarity,{'negative','positive','both'});
validateattributes(samples,{'numeric'},{'2d','real'});
validateattributes(sr,{'numeric'},{'scalar','real','finite','positive'});
validateattributes(threshold,{'numeric'},{'scalar','real','finite','nonnegative'});
labels={'Spike crossings (Hz)','Theta power (uV^2)','Spike-band RMS (uV)','RMS (uV)','Peak-to-peak (uV)','Missing (%)'};
validateattributes(metric,{'numeric'},{'scalar','integer','>=',1,'<=',numel(labels)});
[n,channels]=size(samples);
result=struct('values',nan(channels,1),'label',labels{metric},'message','', ...
    'threshold',threshold,'polarity',polarity,'duration',n/sr,'usableDuration',n/sr,'metric',metric);
if n==0, result.message='No loaded samples.'; return; end
if metric>=4
    stats=ce.processing.channelQuality(samples);
    fields={'rms','peakToPeak','missingPercent'}; result.values=stats.(fields{metric-3});
    result.message='Unfiltered samples; RMS includes DC. NaN/Inf excluded from amplitude.'; return
end
band=[300 3000]; if metric==2, band=[4 12]; end
if sr<=2*band(2)
    result.message=sprintf('Requires sampling rate > %g Hz. Select a suitable source.',2*band(2)); return
end
if metric==1
    edge=ceil(.01*sr); usable=n-2*edge; result.usableDuration=max(0,usable/sr);
    if usable<2, result.message='Use a window longer than 20 ms.'; return; end
    [b,a]=butter(3,band/(sr/2),'bandpass');
    for ch=1:channels
        x=double(samples(:,ch)); if any(~isfinite(x)), continue; end
        x=filtfilt(b,a,x-mean(x));
        negative=x(2:end)<-threshold & x(1:end-1)>=-threshold;
        positive=x(2:end)>threshold & x(1:end-1)<=threshold;
        if strcmp(polarity,'negative'), entries=negative;
        elseif strcmp(polarity,'positive'), entries=positive;
        else, entries=negative | positive; end
        crossings=find(entries)+1;
        crossings=crossings(crossings>edge & crossings<=n-edge);
        count=0; last=-inf; deadTime=max(1,ceil(.001*sr));
        for index=reshape(crossings,1,[])
            if index-last>=deadTime, count=count+1; last=index; end
        end
        result.values(ch)=count/result.usableDuration;
    end
    result.message=sprintf('300-3000 Hz; %s polarity; threshold magnitude %g uV; 1 ms dead time; 10 ms edges omitted. Crossings, not sorted units.',polarity,threshold);
else
    if n/sr<3/band(1)
        result.message=sprintf('Use at least %.3g s (three cycles at %g Hz).',3/band(1),band(1)); return
    end
    w=.5-.5*cos(2*pi*(0:n-1)'/n); frequency=(0:floor(n/2))'*sr/n;
    bins=frequency>=band(1) & frequency<=band(2); scale=ones(size(frequency))*2; scale(1)=1;
    if mod(n,2)==0, scale(end)=1; end
    normalization=sr*sum(w.^2);
    for ch=1:channels
        x=double(samples(:,ch)); if any(~isfinite(x)), continue; end
        spectrum=fft(w.*(x-mean(x)));
        power=abs(spectrum(1:numel(frequency))).^2/normalization.*scale;
        result.values(ch)=sum(power(bins))*sr/n;
    end
    if metric==3, result.values=sqrt(result.values); end
    result.message=sprintf('%g-%g Hz; mean removed; Hann spectrum. Missing-data channels omitted.',band(1),band(2));
end
end
