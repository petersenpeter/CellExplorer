function [unit, view] = computeUnitWaveforms(windows, config, unit)
%COMPUTEUNITWAVEFORMS Calculate one unit from channel x sample x event windows.
% Input samples retain recording precision; LSB converts them to microvolts.
% goodChannels and electrodeGroups use one-based physical channel indices.
% unit may carry the existing shankID; selection preserves the original group
% assignment rule. No sampling, file access, figures or persistence occurs here.
LSB = config.LSB;
sr = config.sr;
nChannels = size(windows,1);
wfWin = size(windows,2)/2;
wfWinKeep = config.wfWinKeep;
b1 = config.b1;
a1 = config.a1;
goodChannels = config.goodChannels;
electrodeGroups = config.electrodeGroups;
nElectrodeGroups = config.nElectrodeGroups;
if isempty(goodChannels)
    error('ce:waveforms:NoGoodChannels','No physical channels remain for peak waveform selection.');
end
keepWaveforms_filt = config.keepWaveforms_filt;
keepWaveforms_raw = config.keepWaveforms_raw;
window_interval = wfWin-ceil(wfWinKeep*sr):wfWin-1+ceil(wfWinKeep*sr);
window_interval2 = wfWin-ceil(1.5*wfWinKeep*sr):wfWin-1+ceil(1.5*wfWinKeep*sr);
g = fittype('a*exp(-x/b)+c','dependent',{'y'},'independent',{'x'},'coefficients',{'a','b','c'});
wf = LSB * permute(double(windows),[2,3,1]);
wfF = zeros((wfWin * 2),size(windows,3),nChannels);
for jjj = 1 : nChannels
    wfF(:,:,jjj) = filtfilt(b1, a1, wf(:,:,jjj));
end
wfF = permute(wfF,[3,1,2]);

for jjj = 1 : nChannels
    wf(:,:,jjj) = detrend(wf(:,:,jjj));
end

wf = permute(wf,[3,1,2]);
wfF2 = mean(wfF(goodChannels,:,:),3)';
[~, maxWaveformCh1] = max(max(wfF2(window_interval,:))-min(wfF2(window_interval,:)));
unit.maxWaveformCh1 = goodChannels(maxWaveformCh1);
unit.maxWaveformCh = unit.maxWaveformCh1-1;

% Assigning shankID to the unit
for jj = 1:nElectrodeGroups
    if any(electrodeGroups{jj} == unit.maxWaveformCh1)
        unit.shankID = jj;
    end
end

rawWaveform_all = mean(wf,3);
unit.rawWaveform = rawWaveform_all(unit.maxWaveformCh1,window_interval);
rawWaveform_std = std((wf(unit.maxWaveformCh1,:,:)-mean(wf(unit.maxWaveformCh1,:,:),3)),0,3);
filtWaveform_all = mean(wfF,3);
unit.filtWaveform = filtWaveform_all(unit.maxWaveformCh1,window_interval);
filtWaveform_std = std((wfF(unit.maxWaveformCh1,:,:)-mean(wfF(unit.maxWaveformCh1,:,:),3)),0,3);

unit.rawWaveform_all = rawWaveform_all(:,window_interval2);
unit.rawWaveform_std = rawWaveform_std(window_interval);
unit.filtWaveform_all = filtWaveform_all(:,window_interval2);
unit.filtWaveform_std = filtWaveform_std(window_interval);
unit.timeWaveform = ([-ceil(wfWinKeep*sr)*(1/sr):1/sr:(ceil(wfWinKeep*sr)-1)*(1/sr)])*1000;
unit.timeWaveform_all = ([-ceil(1.5*wfWinKeep*sr)*(1/sr):1/sr:(ceil(1.5*wfWinKeep*sr)-1)*(1/sr)])*1000;
unit.peakVoltage = range(unit.filtWaveform);
unit.channels_all = [1:nChannels];

[B,I] = sort(range(unit.filtWaveform_all(goodChannels,:),2),'descend');
unit.peakVoltage_sorted = zeros(1,nChannels);
unit.peakVoltage_sorted(1:length(goodChannels)) = B;
unit.maxWaveform_all = zeros(1,nChannels);
unit.maxWaveform_all(1:length(goodChannels)) = goodChannels(I);

% keep all filtered waveforms
if keepWaveforms_filt
    unit.waveforms.filt = wfF(:,window_interval,:);
end

% keep all raw waveforms
if keepWaveforms_raw
    unit.waveforms.raw = wf(:,window_interval,:);
end


% Fitting peakVoltage sorted with exponential function with length constant
if ~isfield(unit,'shankID') || ~isscalar(unit.shankID) || ...
        unit.shankID < 1 || unit.shankID > numel(electrodeGroups) || unit.shankID ~= fix(unit.shankID)
    error('ce:waveforms:InvalidChannels','Peak channel must resolve to a valid electrode group.');
end
nChannelFit = min([16,length(goodChannels),length(electrodeGroups{unit.shankID})]);
if config.hasSpikes && nChannelFit < 3
    error('ce:waveforms:InsufficientFitChannels','Amplitude decay requires at least three eligible channels in the selected group.');
end
x = 1:nChannelFit;
y = unit.peakVoltage_sorted(x);
if config.hasSpikes
    f0 = fit(x',y',g,'StartPoint',[unit.peakVoltage, 5, 5],'Lower',[1, 0.001, 0],'Upper',[5000, 50, 1000]);
    fitCoeffValues = coeffvalues(f0);
    unit.peakVoltage_expFitLengthConstant = fitCoeffValues(2);
else
    unit.peakVoltage_expFitLengthConstant = nan;
end
if nargout > 1
    view.wfF = wfF;
    view.wfF2 = wfF2;
    view.maxWaveformCh1 = maxWaveformCh1;
    view.x = x;
    view.nChannelFit = nChannelFit;
    if exist('fitCoeffValues','var'), view.fitCoeffValues = fitCoeffValues; end
end
end
