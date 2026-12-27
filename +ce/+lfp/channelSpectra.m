function spectra = channelSpectra(session,varargin)
%CHANNELSPECTRA Power spectrum of every channel of the LFP file, from a sample of the recording.
%
%   spectra = ce.lfp.channelSpectra(session)
%   spectra = ce.lfp.channelSpectra(session,'channels',1:64,'windows',100)
%
% For choosing channels, for example for sleep scoring: which channels have the
% most delta and theta power, and how steeply their spectrum falls. Short
% windows spread evenly over the recording are read, so that this takes
% seconds for any length of recording.
%
%INPUT
%   session         session struct; the file is basename.lfp (or basename.eeg)
%
%   (optional)
%   'channels'      channels to include, numbered from 1 (default: all)
%   'windows'       number of windows that are read (default: 60)
%   'windowLength'  length of a window in seconds (default: 4), which sets the
%                   frequency resolution: 1/windowLength Hz
%   'interval'      [start stop] in seconds to sample from (default: the
%                   whole recording)
%
%OUTPUT
%   spectra
%       .channels       [1 x nChannels] the channels, numbered from 1
%       .freqs          [nFreqs x 1] frequencies (Hz), up to 100 Hz
%       .power          [nFreqs x nChannels] mean power in the windows
%       .delta          [1 x nChannels] mean power from 1 to 4 Hz
%       .theta          [1 x nChannels] mean power from 5 to 10 Hz
%       .thetaRatio     [1 x nChannels] theta power over the mean power from
%                       2 to 20 Hz: how much theta stands out
%       .slope          [1 x nChannels] slope of the spectrum from 4 to 90 Hz
%                       on logarithmic axes (a steeper fall is more negative)
%       .windows        [nWindows x 2] the windows that were read (s)
%
% Power is in units of the file (squared steps of the converter) per Hz, the
% same for all channels of a recording.

p = inputParser;
addParameter(p,'channels',[],@isnumeric);
addParameter(p,'windows',60,@isnumeric);
addParameter(p,'windowLength',4,@isnumeric);
addParameter(p,'interval',[0 Inf],@isnumeric);
parse(p,varargin{:})
channels = p.Results.channels(:)';
nChannelsFile = session.extracellular.nChannels;
if isempty(channels)
    channels = 1:nChannelsFile;
end
sr = session.extracellular.srLfp;
file = fullfile(session.general.basePath,ce.lfp.fileName(session));

% Windows spread evenly over the recording
info = dir(file);
duration = info.bytes/(2*nChannelsFile*sr);
interval = [max(p.Results.interval(1),0), min(p.Results.interval(2),duration)];
windowLength = min(p.Results.windowLength,diff(interval));
nSamples = floor(windowLength*sr);
nWindows = max(1,min(round(p.Results.windows),floor(diff(interval)/windowLength)));
starts = interval(1) + (0:nWindows-1)'*(diff(interval)-windowLength)/max(nWindows-1,1);

freqs = (0:floor(nSamples/2))'*sr/nSamples;
keep = freqs > 0 & freqs <= 100;
taper = hanning(nSamples);
power = zeros(nnz(keep),numel(channels));
fid = fopen(file,'r');
closeFile = onCleanup(@() fclose(fid));
for w = 1:nWindows
    fseek(fid,floor(starts(w)*sr)*nChannelsFile*2,'bof');
    data = fread(fid,[nChannelsFile nSamples],'int16=>single')';
    if size(data,1) < nSamples
        nWindows = w-1; %the end of the file
        break
    end
    data = detrend(double(data(:,channels))).*taper;
    transform = fft(data);
    density = abs(transform(1:numel(freqs),:)).^2/(sr*sum(taper.^2));
    power = power + 2*density(keep,:);
end
power = power/max(nWindows,1);
freqs = freqs(keep);

spectra.channels = channels;
spectra.freqs = freqs;
spectra.power = power;
spectra.delta = mean(power(freqs >= 1 & freqs <= 4,:),1);
spectra.theta = mean(power(freqs >= 5 & freqs <= 10,:),1);
spectra.thetaRatio = spectra.theta./mean(power(freqs >= 2 & freqs <= 20,:),1);
fitted = freqs >= 4 & freqs <= 90;
spectra.slope = zeros(1,numel(channels));
for c = 1:numel(channels)
    line = polyfit(log10(freqs(fitted)),log10(power(fitted,c)),1);
    spectra.slope(c) = line(1);
end
spectra.windows = [starts(1:nWindows), starts(1:nWindows)+windowLength];

end
