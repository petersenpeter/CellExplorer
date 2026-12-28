function [specslope,spec] = powerSpectrumSlope(lfp,winsize,dt,varargin)
%[specslope,spec] = ce.lfp.powerSpectrumSlope(lfp,winsize,dt) calculates the
%slope of the power spectrum, a metric of cortical state and E/I balance
%see Gao, Peterson, Voytek 2016;  Waston, Ding, Buzsaki 2017
%
%INPUTS
%   lfp         an lfp structure (see ce.lfp.load)
%               needs fields: lfp.data, lfp.timestamps, lfp.samplingRate
%   winsize     size of the silding time window (s, 2-4 recommended)
%   dt          sliding time interval (s)
%
%   (optional)
%       'frange'    (default: [4 100])
%       'channels'  subset of lfp.channels to calculate the slope for
%                   (default: all)
%       'ints'      Intervals in which to calculate PSS. Default:[0 Inf]
%       'IRASA'     (default: true) use IRASA method to median-smooth power
%                   spectrum before fitting
%                   (Muthukumaraswamy and Liley, NeuroImage 2018)
%       'nfreqs'    number of frequency values used to fitting (default: 200)
%       'showprogress' (default: false) count the time windows while fitting
%
%OUTPUTS
%   specslope
%       .data           [Nt x NChannels] vector of the power spectrum slope
%       .timestamps     [Nt] timestamps
%       .intercept      [Nt x NChannels] vector of the 0-intercept
%       .specgram       [Nt x Nfreqs x Nchannels] the spectrogram
%       .resid          [Nt x Nfreqs x Nchannels] the PSS-removed spectrogram:
%                       with IRASA what is left above the smoothed spectrum,
%                       without it what is left above the fitted line
%   spec                the spectrogram the slope was fitted to
%
% From Buzcode (bz_PowerSpectrumSlope). Left out here: the wavelet spectrogram,
% saving to a file and the summary figure, none of which the sleep scoring uses.
%
% Licence: GNU General Public License v3, as Buzcode (see +ce/+sleep/LICENSE).
%
%DLevenstein 2018
%with IRASA code modified from R. Hardstone & W. Munoz - 2019
%%
p = inputParser;
addParameter(p,'channels',[])
addParameter(p,'frange',[4 100])
addParameter(p,'IRASA',true)
addParameter(p,'nfreqs',200)
addParameter(p,'ints',[0 inf])
addParameter(p,'showprogress',false)
parse(p,varargin{:})
channels = p.Results.channels;
frange = p.Results.frange;
IRASA = p.Results.IRASA;
nfreqs = p.Results.nfreqs;
ints = p.Results.ints;
showprogress = p.Results.showprogress;

%% For multiple lfp channels
if ~isempty(channels)
    usechans = ismember(lfp.channels,channels);
    lfp.data = lfp.data(:,usechans);
    lfp.channels = lfp.channels(usechans);
elseif ~isfield(lfp,'channels')
    lfp.channels = nan;
end

if length(lfp.channels)>1
  %loop each channel and put the stuff in the right place
	for cc = 1:length(lfp.channels)
        ce_Counter(cc,length(lfp.channels),'Channels');
        lfp_temp = lfp;
        lfp_temp.data = lfp_temp.data(:,cc);
        lfp_temp.channels = lfp_temp.channels(cc);
        specslope_temp = ce.lfp.powerSpectrumSlope(lfp_temp,winsize,dt,varargin{:},'channels',[]);

        if ~exist('specslope','var')
            specslope = specslope_temp;
        else
            specslope.data(:,cc) = specslope_temp.data;
            specslope.intercept(:,cc) = specslope_temp.intercept;
            specslope.resid(:,:,cc) = specslope_temp.resid;
            specslope.rsq(:,:,cc) = specslope_temp.rsq;
            specslope.specgram(:,:,cc) = specslope_temp.specgram;
        end

	end
    specslope.channels = lfp.channels;
    spec = [];
    return
end
%% Calcluate spectrogram
noverlap = winsize-dt;

if IRASA
    maxRescaleFactor = 2.9; %as per Muthukumaraswamy and Liley, NeuroImage 2018
    %Add the padding for edge effects of frequency smoothings (IRASA)
    padding = floor((nfreqs./2).*log10(maxRescaleFactor^2)./log10(frange(2)./frange(1)));
    actualRescaleFactor = 10.^((log10(frange(2)./frange(1)).*padding)./(nfreqs-1)); %Account for rounding
    nfreqs = nfreqs+2*padding;
    frange = frange .* [1/actualRescaleFactor actualRescaleFactor];
end

spec.freqs = logspace(log10(frange(1)),log10(frange(2)),nfreqs);
winsize_sf = round(winsize .*lfp.samplingRate);
noverlap_sf = round(noverlap.*lfp.samplingRate);
[spec.data,~,spec.timestamps] = spectrogram(single(lfp.data),...
    winsize_sf,noverlap_sf,spec.freqs,lfp.samplingRate);

%Interpolate the time stamps to match the LFP timestamps
assumedLFPtimestamps = [0:length(lfp.data)-1]./lfp.samplingRate;
spec.timestamps = interp1(assumedLFPtimestamps,lfp.timestamps,spec.timestamps,'nearest');

%Note: these timestamps are single, as the data handed to spectrogram is.
%ce_InIntervals converts them; Buzcode's InIntervals did not, and the time
%windows it kept depended on what the memory after them held.
keeptimes = ce_InIntervals(spec.timestamps,ints);

spec.amp = log10(abs(spec.data(:,keeptimes)'));
spec.data = spec.data(:,keeptimes)';
spec.timestamps = spec.timestamps(keeptimes)';

%% IRASA before fitting
if IRASA
    %Frequencies inside padding
    validFreqInds = padding+1 : nfreqs-padding;

    %Median smooth the spectrum
    for i_freq = validFreqInds
        inds = [i_freq-padding:i_freq-1 i_freq+1:i_freq+padding];
        resampledData(:,i_freq) = nanmedian(spec.amp(:,inds),2);
    end

    %Calculate the residual from the smoothed spectrum
    spec.osci = (spec.amp(:,validFreqInds))-(resampledData(:,validFreqInds));
    power4fit = resampledData(:,validFreqInds);

    %Return the specgram to requested frequencies
    spec.freqs = spec.freqs(validFreqInds);
    spec.amp = spec.amp(:,validFreqInds);
    spec.data = spec.data(:,validFreqInds);
    spec.IRASAsmooth = power4fit;

    clear resampledData
else
   power4fit = spec.amp;
end

%% Fit the slope of the power spectrogram
rsq = zeros(size(spec.timestamps));
s = zeros(length(spec.timestamps),2);
yresid = zeros(length(spec.timestamps),length(spec.freqs));
x = log10(spec.freqs);
for tt = 1:length(spec.timestamps)
    if showprogress && mod(tt,round(length(spec.timestamps)./100))==0
        ce_Counter(round(100.*tt./length(spec.timestamps)),100,'TimeWindow %')
    end
    %Fit the line
    y=power4fit(tt,:);
    winfit = polyfit(x,y,1); %note... can improve this using least squares method for all timepoints at once...
    %Calculate the residuals (from the full PS)
    yfit =  winfit(1) * x + winfit(2);
    yresid(tt,:) = spec.amp(tt,:) - yfit; %residual between "raw" PS line, not IRASA-smoothed
    %Calculate the rsquared value
    SSresid = sum(yresid(tt,:).^2);
    SStotal = (length(y)-1) * var(y);
    rsq(tt) = 1 - SSresid/SStotal;
    s(tt,:) = winfit;
end

if ~IRASA
    spec.osci = yresid;
end

%% Output Structure
specslope.data = s(:,1);
specslope.intercept = s(:,2);
specslope.timestamps = spec.timestamps;
specslope.specgram = single(spec.amp);
specslope.phase = single(angle(spec.data));
specslope.samplingRate = 1./dt;

specslope.detectionparms.winsize = winsize;
specslope.detectionparms.frange = frange;
specslope.detectionparms.detectiondate = datetime;

specslope.rsq = rsq';
specslope.resid = single(spec.osci);
specslope.freqs = spec.freqs;

specslope.channels = lfp.channels;

end
