function [noiseLevel, newBadChannels, view] = computeNoiseLevels(windows, config)
%COMPUTENOISELEVELS Filter selected windows and calculate channel noise in uV.
% windows is channel x sample x event, retaining recording precision.
% Threshold decisions return one-based physical channels; metadata and files
% are owned by the caller. This function does not draw random samples.
LSB = config.LSB;
nChannels = size(windows,1);
wfWin = size(windows,2)/2;
b1 = config.b1;
a1 = config.a1;
wf = LSB * permute(double(windows),[2,3,1]);
wfF = zeros((wfWin * 2),size(windows,3),nChannels);
for jjj = 1 : nChannels
    wfF(:,:,jjj) = filtfilt(b1, a1, wf(:,:,jjj));
end
wfF = permute(wfF,[3,1,2]);

wfF_mean = mean(wfF,3)';
wfF_std = std(wfF,0,3)';


wfF_std2 = mean(wfF_std);
wfF_range = range(wfF_mean);
newBadChannels = find(wfF_std2 > config.noiseStdThreshold);
newBadChannels2 = find(wfF_range > config.noiseRangeThreshold);
newBadChannels = unique([newBadChannels,newBadChannels2]);


noiseLevel.std = wfF_std2';
noiseLevel.range = wfF_range';
noiseLevel.units = 'uV';
noiseLevel.metric = 'std';
noiseLevel.channel = [1:numel(wfF_std2)]';

if nargout > 2
    view.mean = wfF_mean;
    view.std = wfF_std;
end
end
