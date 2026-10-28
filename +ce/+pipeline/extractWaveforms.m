function spikes = extractWaveforms(spikes,session,varargin)
%EXTRACTWAVEFORMS Coordinate raw waveform sampling, calculation and optional view.
% Original getWaveformsFromDat options and output fields remain supported.

[params,recording] = ce.pipeline.waveformRequest(spikes,session,varargin{:});
wfWin_sec = params.wfWin_sec;
wfWinKeep = params.wfWinKeep;
keepWaveforms_filt = params.keepWaveforms_filt;
keepWaveforms_raw = params.keepWaveforms_raw;
basepath = recording.basepath;
basename = recording.basename;
LSB = recording.LSB;
nChannels = recording.nChannels;
sr = recording.sr;
electrodeGroups = recording.electrodeGroups;
nElectrodeGroups = recording.nElectrodeGroups;
precision = recording.precision;
timerVal = tic;

% Determining any extra bad channels from noiselevel of .dat file
noiseLevel = [];
if params.getBadChannelsFromDat
    try
        [session,noiseLevel] = ce.pipeline.detectBadChannels(session,'filtFreq',params.filtFreq,'saveMat',false);
    catch exception
        if params.strictBadChannels, rethrow(exception); end
    end
end

% Removing channels marked as Bad in session struct
bad_channels = ce.data.getBadChannels(session);
if ~isempty(bad_channels)
    badChannels_message = ['Bad channels detected: ' num2str(bad_channels)];
else
    badChannels_message = 'No bad channels detected. ';
end

% Removing channels that does not exist in SpkGrps
if isfield(session.extracellular,'spikeGroups')
    bad_channels = [bad_channels,setdiff([electrodeGroups{:}],[session.extracellular.spikeGroups.channels{:}])];
end

if isempty(bad_channels)
    goodChannels = 1:nChannels;
else
    goodChannels = setdiff(1:nChannels,bad_channels);
end

if isempty(goodChannels)
    error('ce:waveforms:NoGoodChannels','No physical channels remain for peak waveform selection.');
end

int_gt_0 = @(n,sr) (isempty(n)) || (n <= 0 ) || (n >= sr/2) || isnan(n);

if int_gt_0(params.filtFreq(1),sr) && ~int_gt_0(params.filtFreq(1),sr)
    [b1, a1] = butter(3, params.filtFreq(2)/sr*2, 'low');
    filter_message = ['Lowpass filter applied: ' num2str(params.filtFreq(2)),' Hz. '];
elseif int_gt_0(params.filtFreq(2),sr) && ~int_gt_0(params.filtFreq(1),sr)
    [b1, a1] = butter(3, params.filtFreq(1)/sr*2, 'high');
    filter_message = ['Highpass filter applied: ' num2str(params.filtFreq(1)),' Hz. '];
else
    [b1, a1] = butter(3, [params.filtFreq(1),params.filtFreq(2)]/sr*2, 'bandpass');
    filter_message = ['Bandpass filter applied: ', num2str(params.filtFreq(1)) ,' - ',num2str(params.filtFreq(2)),' Hz. '];
end

disp(['Getting waveforms from dat file (nPull=', num2str(params.nPull),'). ', filter_message, badChannels_message])
view = [];
if params.showWaveforms
    view = ce.ui.waveforms.ExtractionView(basepath,basename,params);
    viewCleanup = onCleanup(@() view.abort()); %#ok<NASGU>
end

wfWin = round((wfWin_sec * sr)/2);
window_interval = wfWin-ceil(wfWinKeep*sr):wfWin-1+ceil(wfWinKeep*sr); % +- 0.8 ms of waveform
duration = recording.duration;
rawData = memmapfile(recording.file,'Format',precision,'writable',false);

for i = 1:length(params.unitsToProcess)
    ii = params.unitsToProcess(i);
    t1 = toc(timerVal);
    if isfield(spikes,'ts')
        spkTmp = spikes.ts{ii}(find(spikes.ts{ii}./sr > wfWin_sec/1.8 & spikes.ts{ii}./sr < duration-wfWin_sec/1.8));
    else
        spkTmp = round(sr * spikes.times{ii}(find(spikes.times{ii} > wfWin_sec/1.8 & spikes.times{ii} < duration-wfWin_sec/1.8)));
    end

    if length(spkTmp) > params.nPull
        spkTmp = spkTmp(randperm(length(spkTmp)));
        spkTmp = sort(spkTmp(1:params.nPull));
    end
    spkTmp = spkTmp(:);
    windows = ce.io.binary.readWaveformWindows(rawData,spkTmp,wfWin,nChannels);
    config = struct('LSB',LSB,'sr',sr,'wfWinKeep',wfWinKeep,'b1',b1,'a1',a1, ...
        'goodChannels',goodChannels,'electrodeGroups',{electrodeGroups}, ...
        'nElectrodeGroups',nElectrodeGroups,'keepWaveforms_filt',keepWaveforms_filt, ...
        'keepWaveforms_raw',keepWaveforms_raw,'hasSpikes',~isempty(spikes.times{ii}));
    unit = struct;
    if isfield(spikes,'shankID') && numel(spikes.shankID) >= ii
        unit.shankID = spikes.shankID(ii);
    end
    if isempty(view)
        unit = ce.processing.waveforms.computeUnitWaveforms(windows,config,unit);
    else
        [unit,diagnostics] = ce.processing.waveforms.computeUnitWaveforms(windows,config,unit);
    end
    fields = fieldnames(unit);
    cellFields = {'rawWaveform','rawWaveform_std','rawWaveform_all', ...
        'filtWaveform','filtWaveform_std','filtWaveform_all','timeWaveform', ...
        'timeWaveform_all','channels_all','peakVoltage_sorted','maxWaveform_all'};
    for fieldIndex = 1:numel(fields)
        name = fields{fieldIndex};
        if strcmp(name,'waveforms')
            retained = fieldnames(unit.waveforms);
            for retainedIndex = 1:numel(retained)
                spikes.waveforms.(retained{retainedIndex}){ii} = unit.waveforms.(retained{retainedIndex});
            end
            spikes.waveforms.times{ii} = spkTmp/sr;
        elseif ismember(name,cellFields)
            spikes.(name){ii} = unit.(name);
        else
            spikes.(name)(ii) = unit.(name);
        end
    end
    clear windows unit
    if ~isempty(view)
        diagnostics.sr = sr;
        diagnostics.time = [-wfWin_sec/2:1/sr:wfWin_sec/2]*1000;
        diagnostics.time = diagnostics.time(1:size(diagnostics.wfF2,1));
        diagnostics.window_interval = window_interval;
        progress = struct('index',i,'unitSeconds',toc(timerVal)-t1,'totalSeconds',toc(timerVal));
        view.update(spikes,ii,spkTmp,diagnostics,progress);
        clear diagnostics
    end
end

spikes.processinginfo.params.WaveformsSource = 'dat file';
spikes.processinginfo.params.WaveformsFiltFreq = params.filtFreq;
spikes.processinginfo.params.Waveforms_nPull = params.nPull;
spikes.processinginfo.params.WaveformsWin_sec = wfWin_sec;
spikes.processinginfo.params.WaveformsWinKeep = wfWinKeep;
spikes.processinginfo.params.WaveformsFilterType = 'butter';
clear rawData

% Successful extraction is the commit boundary for direct-call noise output.
if params.saveMat && ~isempty(noiseLevel), ce.io.saveNoiseLevel(noiseLevel,session); end
if ~isempty(view), view.finish(numel(params.unitsToProcess),toc(timerVal)); end
disp(['Waveform extraction complete. Total duration: ' num2str(round(toc(timerVal)/60)),' minutes'])
end
