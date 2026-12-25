function benchmarkChannelCount(app,showStats)
%BENCHMARKCHANNELCOUNT Time plotting for 5, 10, 15, ... channels in each plot style.
% showStats: average ten windows per step and show the result in a figure.
%
% app: ce.ui.neuroscope.ViewerState of the viewer. Functions still nested in
% ce.ui.neuroscope.createViewer are called as app.fn.<name>.
    % Stream from the end of the file, updating twice per window duration

    app.UI.settings.plotStyleDynamicRange = false;

    app.UI.settings.stream = true;
    app.UI.settings.fileRead = 'bof';
    benchmarkValues = zeros;

    channelOrder = [app.data.session.extracellular.electrodeGroups.channels{:}];
    app.UI.elements.lower.performance.String = 'Benchmarking...';

    for j_displays = 1:5
        if ~app.UI.settings.stream
            return
        end
        i_stream = 1;
        app.UI.settings.plotStyle = j_displays;
        while app.UI.settings.stream && i_stream*5<=numel(channelOrder)
            app.UI.settings.channelList = channelOrder(1:i_stream*5);
            app.fn.initTraces()
            if ~ishandle(app.UI.fig)
                return
            end
            if showStats
                drawnow
                nRuns = 10;
            else
                nRuns = 1;
            end
            streamToc = zeros(1,nRuns);
            for i = 1:nRuns
                app.UI.t0 = app.UI.t0+app.UI.settings.windowDuration;
                app.UI.t0 = max([0,min([app.UI.t0,app.UI.t_total-app.UI.settings.windowDuration])]);
                streamTic = tic;
                app.UI.forceNewData = true;
                app.fn.plotData()
                if showStats
                    drawnow
                end
                streamToc(i) = toc(streamTic);
            end
            benchmarkValues(j_displays,i_stream) = mean(streamToc);
            i_stream = i_stream+1;
            app.UI.elements.lower.performance.String = ['Benchmarking ',num2str(i_stream*5),'/', num2str(numel(channelOrder))];
        end
    end

    if showStats
        fig_benchmark = figure('name','Summary figure','Position',[50 50 1200 900],'visible','off');
        gca1 = gca(fig_benchmark);
        plot(gca1,[1:size(benchmarkValues,2)]*5,benchmarkValues),
        title(gca1,'Benchmark of NeuroScope2'),
        xlabel(gca1,'Channels'),
        ylabel(gca1,'Plotting time (sec)')
        legend({'Downsampled','Range','Raw','LFP','Image'})

        movegui(fig_benchmark,'center'), set(fig_benchmark,'visible','on')
    end

    app.UI.buttons.play1.String = char(9654);
    app.UI.buttons.play2.String = [char(9655) char(9654)];
end
