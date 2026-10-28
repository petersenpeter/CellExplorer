classdef ExtractionView < handle
    %EXTRACTIONVIEW Render completed units and own extraction figure lifetime.
    % Computation supplies diagnostics; this view never samples or writes MATs.
    properties (SetAccess=private)
        Figure
        Completed = false
    end
    properties (Access=private)
        Params
        Basepath
        Basename
    end
    methods
        function obj = ExtractionView(basepath, basename, params)
            randomState = rng;
            randomCleanup = onCleanup(@() rng(randomState)); %#ok<NASGU>
            obj.Basepath = basepath;
            obj.Basename = basename;
            obj.Params = params;
            obj.Figure = figure('Name',['Getting waveforms for ' basename], ...
                'NumberTitle','off','Position',[100,100,1000,800], ...
                'Tag','ceWaveformExtraction');
            try
                movegui(obj.Figure,'center');
            catch exception
                if isgraphics(obj.Figure), delete(obj.Figure); end
                rethrow(exception);
            end
        end
        function update(obj, spikes, ii, spkTmp, data, progress)
            randomState = rng;
            randomCleanup = onCleanup(@() rng(randomState)); %#ok<NASGU>
            if ~isgraphics(obj.Figure)
                error('ce:waveforms:Cancelled','Waveform extraction canceled by user by closing figure window.');
            end
            fig1 = obj.Figure;
            params = obj.Params;
            basepath = obj.Basepath;
            basename = obj.Basename;
            i = progress.index;
            sr = data.sr;
            time = data.time;
            wfF = data.wfF;
            wfF2 = data.wfF2;
            maxWaveformCh1 = data.maxWaveformCh1;
            window_interval = data.window_interval;
            x = data.x;
            nChannelFit = data.nChannelFit;
            fitCoeffValues = data.fitCoeffValues;
            try
                set(groot,'CurrentFigure',fig1)
                subplot(5,3,[1,4]), hold off
                plot(time,wfF2), hold on, plot(time,wfF2(:,maxWaveformCh1),'k','linewidth',2), xlabel('Time (ms)'),title('All channels'),ylabel('Average filtered waveforms across channels (\muV)','Interpreter','tex'),hold off
                subplot(5,3,[2,5]), hold off,
                plot(time,permute(wfF(spikes.maxWaveformCh1(ii),:,:),[2,3,1])), hold on
                plot(time,mean(permute(wfF(spikes.maxWaveformCh1(ii),:,:),[2,3,1]),2),'k','linewidth',2),
                title(['Peak channel = ',num2str(spikes.maxWaveformCh1(ii))]),ylabel('Filtered waveforms from peak channel (\muV)','Interpreter','tex'), xlabel('Time (ms)')

                subplot(5,3,[7,10]), hold off,
                plot(spikes.timeWaveform{ii},vertcat(spikes.rawWaveform{1:ii})'), hold on
                plot(spikes.timeWaveform{ii},spikes.rawWaveform{ii},'-k','linewidth',1.5), xlabel('Time (ms)'), ylabel('Raw waveforms (\muV)','Interpreter','tex'), xlim([-0.8,0.8])
                subplot(5,3,[8,11]), hold off,
                plot(spikes.timeWaveform{ii},vertcat(spikes.filtWaveform{1:ii})'), hold on
                plot(spikes.timeWaveform{ii},spikes.filtWaveform{ii},'-k','linewidth',1.5), xlabel('Time (ms)'), ylabel('Filtered waveforms (\muV)','Interpreter','tex'), xlim([-0.8,0.8])
                subplot(5,3,3), hold off
                plot(spkTmp/sr,permute(range((wfF(spikes.maxWaveformCh1(ii),window_interval,:)),2),[3,2,1]),'.b')
                ylabel('Amplitude (\muV)','Interpreter','tex'), xlabel('Time (sec)'), title(['Spike amplitudes (nPull=' num2str(params.nPull),')'])
                subplot(5,3,6), hold off
                plot(spikes.peakVoltage_sorted{ii},'.-b'), hold on
                plot(x,fitCoeffValues(1)*exp(-x/fitCoeffValues(2))+fitCoeffValues(3),'r'),
                title(['Length constant (\lambda) = ',num2str(spikes.peakVoltage_expFitLengthConstant(ii),2)],'Interpreter','tex'), xlabel('Sorted channels'), ylabel('Amplitude (\muV)','Interpreter','tex'), xlim([1,nChannelFit])
                subplot(5,3,9), hold on
                plot(spikes.peakVoltage_sorted{ii}), title('Processed units'), xlabel('Sorted channels'), ylabel('Amplitude (\muV)','Interpreter','tex'), xlim([1,nChannelFit])
                subplot(5,3,12), hold off,
                histogram(spikes.peakVoltage_expFitLengthConstant(params.unitsToProcess(1:i)),20), xlabel('Length constant (\lambda)','Interpreter','tex'), ylabel('Occurances'), axis tight
                subplot(5,3,15), hold off,
                histogram(spikes.peakVoltage(params.unitsToProcess(1:i)),20), xlabel('Amplitudes (\muV)','Interpreter','tex'), ylabel('Occurances'), axis tight

                subplot(10,3,[28,29]), hold off, title(['Extraction progress for session: ' basename ,' ', params.extraLabel],'interpreter','none')
                rectangle('Position',[0,0,100*i/length(params.unitsToProcess),1],'FaceColor',[0, 0.4470, 0.7410],'EdgeColor',[0, 0.4470, 0.7410] ,'LineWidth',1), xlim([0,100]), ylim([0,1]), set(gca,'xtick',[],'ytick',[])
                xlabel(['Waveforms: ',num2str(i),'/',num2str(length(params.unitsToProcess)),'. ', num2str(round(progress.unitSeconds)),' sec/unit, Duration: ', num2str(round(progress.totalSeconds/60)), '/', num2str(round(progress.totalSeconds/60/i*length(params.unitsToProcess))),' minutes']);

                if params.saveFig && ishandle(fig1)
                    % Saving figure
                    saveFig1.path = 1; saveFig1.fileFormat = 1; saveFig1.save = 1;
                    ce.plotting.saveFigure(fig1,basepath,[basename, '.getWaveformsFromDat_cell_', num2str(params.unitsToProcess(i))],0,saveFig1)
                end
                drawnow;
            catch exception
                if ~isgraphics(obj.Figure)
                    error('ce:waveforms:Cancelled','Waveform extraction canceled by user by closing figure window.');
                end
                rethrow(exception);
            end
            if ~isgraphics(obj.Figure)
                error('ce:waveforms:Cancelled','Waveform extraction canceled by user by closing figure window.');
            end
        end
        function finish(obj, count, totalSeconds)
            randomState = rng;
            randomCleanup = onCleanup(@() rng(randomState)); %#ok<NASGU>
            if isgraphics(obj.Figure)
                obj.Figure.Name = [obj.Basename, ': Waveform extraction complete. ', ...
                    num2str(count),' cells processed.  ',num2str(round(totalSeconds/60)), ...
                    ' minutes total'];
                timestamp = datestr(now, '_dd-mm-yyyy_HH.MM.SS');
                try
                    if obj.Params.saveSummaryFigure
                        ce.plotting.saveFigure(obj.Figure,obj.Basepath, ...
                            [obj.Basename,'.getWaveformsFromDat' timestamp]);
                        disp(['getWaveformsFromDat: Summary figure saved to ', ...
                            fullfile(obj.Basepath,'SummaryFigures', ...
                            [obj.Basename,'.getWaveformsFromDat',timestamp]),'.png']);
                    end
                end
            end
            obj.Completed = true;
        end
        function abort(obj)
            % Called by coordinator cleanup. Successful previews stay open.
            if ~obj.Completed && isgraphics(obj.Figure), delete(obj.Figure); end
        end
    end
end
