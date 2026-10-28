function fig1 = plotNoiseLevels(noiseLevel, badChannels, newBadChannels, data, session, params)
%PLOTNOISELEVELS Display supplied noise diagnostics and optional figure export.
randomState = rng;
randomCleanup = onCleanup(@() rng(randomState)); %#ok<NASGU>
basename = session.general.name;
basepath = session.general.basePath;
time = data.time;
wfF_mean = data.mean;
wfF_std = data.std;
fig1 = figure('name',[basename,' ',params.extraLabel],'Tag','ceWaveformNoise');
try
    subplot(3,2,1)
    plot(time,wfF_mean), ylabel('Mean (uV)')
    if ~isempty(badChannels); title(['Existing bad channels: ' num2str(badChannels)]); else; title('No existing bad channels'); end
    subplot(3,2,2)
    plot(time,wfF_std), ylabel('std (uV)')
    subplot(3,2,3)
    plot((range(wfF_mean))), hold on, plot(badChannels,(range(wfF_mean(:,badChannels))),'or'), plot(newBadChannels,(range(wfF_mean(:,newBadChannels))),'xr')
    if ~isempty(newBadChannels); title(['Bad channels detected: ' num2str(newBadChannels)]); else; title('No new bad channels detected'); end
    subplot(3,2,4)
    plot((mean(wfF_std))), hold on, plot(badChannels,(mean(wfF_std(:,badChannels))),'or'), plot(newBadChannels,(mean(wfF_std(:,newBadChannels))),'xr')
    subplot(3,2,5)
    plot(noiseLevel.range,noiseLevel.std,'.b'), xlabel('range of mean'), ylabel('mean of std'), hold on
    plot(noiseLevel.range(badChannels),noiseLevel.std(badChannels),'or')
    plot(noiseLevel.range(newBadChannels),noiseLevel.std(newBadChannels),'xr')
    if params.saveFig && ishandle(fig1)
        % Saving figure
        saveFig1.path = 1; saveFig1.fileFormat = 1; saveFig1.save = 1;
        ce.plotting.saveFigure(fig1,basepath,[basename, '.getBadChannelsFromDat'],0,saveFig1)
    end
catch exception
    if isgraphics(fig1), delete(fig1); end
    rethrow(exception);
end
end
