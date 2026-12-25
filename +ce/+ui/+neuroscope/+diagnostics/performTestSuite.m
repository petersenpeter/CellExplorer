function performTestSuite(app,~,~)
%PERFORMTESTSUITE Drive the viewer through its display options on the open recording.
% Changes plot styles, filters, channel selections, spike and event detection,
% spikes, events, states, behavior and the insets, and replots after each change.
% Run from the menu, or with NeuroScope2(...,'performTestSuite',true).
%
% app: ce.ui.neuroscope.ViewerState of the viewer. Functions still nested in
% ce.ui.neuroscope.createViewer are called as app.fn.<name>.
    disp('Performing test suite...')
    TestSuite_tic = tic;
    settings_preTest = app.UI.settings;

    app.UI.forceNewData = true;
    app.UI.settings.plotStyleDynamicRange = false;
    app.UI.settings.fileRead = 'bof';

    % % % % % % % % % % % % %
    % Ephys traces
    disp('Testing ephys trace functions')

    disp('Testing channel count')
    ce.ui.neuroscope.diagnostics.benchmarkChannelCount(app,false)

    % Test window durations
    disp('Testing window duration')
    ce.ui.neuroscope.diagnostics.benchmarkDuration(app,false)

    app.UI.settings.plotStyle = 3;
    app.UI.settings.windowDuration = 1;

    % Test amplitudes
    scalingFactor = [1 10 100];
    for j = 1:length(scalingFactor)
        app.UI.settings.scalingFactor = scalingFactor(j);
        app.fn.initTraces()
        ce.ui.neuroscope.diagnostics.randomize_t0(app)
        app.fn.plotData()
    end

    % Test filters
    disp('Testing filters')
    app.UI.panel.general.filterToggle.Value = 1;
    src.Style='edit';

    % Band pass filter
    app.UI.panel.general.lowerBand.String = '100';
    app.UI.panel.general.higherBand.String = '200';
    app.fn.changeTraceFilter(src)
    app.fn.plotData()

    % High pass filter
    app.UI.panel.general.lowerBand.String = '200';
    app.UI.panel.general.higherBand.String = '';
    app.fn.changeTraceFilter(src)
    app.fn.plotData()

    % Low pass filter
    app.UI.panel.general.lowerBand.String = '';
    app.UI.panel.general.higherBand.String = '200';
    app.fn.changeTraceFilter(src)
    app.fn.plotData()

    % Turning filters off
    src.Style='other';
    app.UI.panel.general.filterToggle.Value = 0;
    app.fn.changeTraceFilter(src)
    app.fn.plotData()

    % Test electrode group spacing
    app.UI.settings.extraSpacing = true;
    app.fn.initTraces()
    app.fn.plotData()

    app.UI.settings.extraSpacing = false;
    app.fn.initTraces()
    app.fn.plotData()

    % Test plot styles
    disp('Testing plot styles and colors')
    app.UI.forceNewData = true;
    for i = 1:6
        app.UI.settings.plotStyle = i;
        app.fn.initTraces()
        for j = 1:10
            ce.ui.neuroscope.diagnostics.randomize_t0(app)
            app.fn.plotData()
        end
    end

    app.UI.settings.plotStyle = 3;
    app.fn.initTraces()

    % Test plot colors
    for i = 1:8
        app.UI.settings.greyScaleTraces = i;
        for j = 1:10
            ce.ui.neuroscope.diagnostics.randomize_t0(app)
            app.fn.plotData()
        end
    end
    app.UI.settings.greyScaleTraces = 1;

    % Test spike detection
    disp('Testing spike detection')
    app.UI.panel.general.detectSpikes.Value = 1;
    app.UI.panel.general.detectThreshold.String = '20';
    app.fn.toogleDetectSpikes()
    for j = 1:10
        ce.ui.neuroscope.diagnostics.randomize_t0(app)
        app.fn.plotData()
    end

    app.UI.panel.general.detectThreshold.String = '50';
    app.fn.toogleDetectSpikes()
    for j = 1:10
        ce.ui.neuroscope.diagnostics.randomize_t0(app)
        app.fn.plotData()
    end

    % Test waveform extraction for detect spikes
    app.fn.showDetectedSpikeWaveforms()
    for j = 1:10
        ce.ui.neuroscope.diagnostics.randomize_t0(app)
        app.fn.plotData()
    end

    % Show detected spikes below traces
    app.fn.detectedSpikesBelowTrace()
    for j = 1:10
        ce.ui.neuroscope.diagnostics.randomize_t0(app)
        app.fn.plotData()
    end

    app.UI.panel.general.detectSpikes.Value = 0;
    app.fn.toogleDetectSpikes()
    app.fn.detectedSpikesBelowTrace()
    app.fn.showDetectedSpikeWaveforms()

    % Test event detection
    disp('Testing event detection')
    app.UI.panel.general.detectEvents.Value = 1;
    app.UI.panel.general.eventThreshold.String = '20';
    app.fn.toogleDetectEvents()
    for j = 1:10
        ce.ui.neuroscope.diagnostics.randomize_t0(app)
        app.fn.plotData()
    end

    app.UI.panel.general.eventThreshold.String = '50';
    app.fn.toogleDetectEvents()
    for j = 1:10
        ce.ui.neuroscope.diagnostics.randomize_t0(app)
        app.fn.plotData()
    end

    app.UI.panel.general.detectEvents.Value = 0;
    app.fn.toogleDetectEvents()

    % Remove DC
    app.UI.settings.removeDC = true;
    for j = 1:10
        ce.ui.neuroscope.diagnostics.randomize_t0(app)
        app.fn.plotData()
    end
    app.UI.settings.removeDC = false;

    % Medial filter
    app.UI.settings.medianFilter = true;
    for j = 1:10
        ce.ui.neuroscope.diagnostics.randomize_t0(app)
        app.fn.plotData()
    end
    app.UI.settings.medianFilter = false;

    % Test electrode group filter
    for i = 1:size(app.UI.table.electrodeGroups.Data,1)
        app.UI.table.electrodeGroups.Data(:,1) = {true};
        app.UI.table.electrodeGroups.Data{i,1} = false;
        app.fn.editElectrodeGroups()
        for j = 1:10
            ce.ui.neuroscope.diagnostics.randomize_t0(app)
            app.fn.plotData()
        end

        app.UI.table.electrodeGroups.Data(:,1) = {false};
        app.UI.table.electrodeGroups.Data{i,1} = true;
        app.fn.editElectrodeGroups()
        for j = 1:10
            ce.ui.neuroscope.diagnostics.randomize_t0(app)
            app.fn.plotData()
        end
    end
    app.UI.table.electrodeGroups.Data(:,1) = {true};
    app.fn.editElectrodeGroups()

    % Test Channel filters
    for i = 1:10
        app.UI.settings.channelList = unique(ceil(rand(1,20)*app.data.session.extracellular.nChannels));
        app.fn.initTraces()
        for j = 1:2
            ce.ui.neuroscope.diagnostics.randomize_t0(app)
            app.fn.plotData()
        end
    end

    app.UI.settings.channelList = [app.data.session.extracellular.electrodeGroups.channels{:}];
    app.fn.initTraces()

    % Test brain regions filter
    if isfield(app.data.session,'brainRegions') && ~isempty(app.data.session.brainRegions)
        brainRegions = fieldnames(app.data.session.brainRegions);
        for i = 1:length(brainRegions)
            app.UI.settings.brainRegionsToHide = brainRegions(i);
            app.fn.initTraces()
            for j = 1:10
                ce.ui.neuroscope.diagnostics.randomize_t0(app)
                app.fn.plotData()
            end
        end
        app.UI.settings.brainRegionsToHide = [];
        app.fn.initTraces()
    end

    % Test channel coordinates (todo)

    % Test channel tags
    for i = 1:size(app.UI.table.channeltags.Data,1)
        app.UI.settings.channelTags.highlight = i;
        app.UI.settings.channelTags.filter = [];
        app.UI.settings.channelTags.hide = [];
        app.fn.initTraces()
        ce.ui.neuroscope.diagnostics.randomize_t0(app)
        app.fn.plotData()

        app.UI.settings.channelTags.highlight = [];
        app.UI.settings.channelTags.filter = i;
        app.UI.settings.channelTags.hide = [];
        app.fn.initTraces()
        ce.ui.neuroscope.diagnostics.randomize_t0(app)
        app.fn.plotData()

        app.UI.settings.channelTags.highlight = [];
        app.UI.settings.channelTags.filter = [];
        app.UI.settings.channelTags.hide = i;
        app.fn.initTraces()
        ce.ui.neuroscope.diagnostics.randomize_t0(app)
        app.fn.plotData()
    end
    app.UI.settings.channelTags.highlight = [];
    app.UI.settings.channelTags.filter = [];
    app.UI.settings.channelTags.hide = [];
    app.fn.initTraces()
    app.fn.plotData()

    % Test timeseries: analog and digital
    for i = 1:size(app.UI.table.timeseriesdata.Data,1)
        evnt.Indices = i;
        evnt.EditData = true;
        src.Data = app.UI.table.timeseriesdata.Data;
        app.fn.showIntan(src,evnt)

        for j = 1:10
            ce.ui.neuroscope.diagnostics.randomize_t0(app)
            app.fn.plotData()
        end

        evnt.Indices = i;
        evnt.EditData = false;
        src.Data = app.UI.table.timeseriesdata.Data;
        app.fn.showIntan(src,evnt)
    end

    % % % % % % % % % % % % %
    % Spikes
    app.fn.toggleSpikes()
    if app.UI.panel.spikes.showSpikes.Value==1
        disp('Testing spikes')
        app.fn.plotData()

        % Below trace
        app.UI.panel.spikes.showSpikesBelowTrace.Value = 1;
        app.fn.showSpikesBelowTrace()
        app.fn.plotData()

        % Waveforms
        app.UI.panel.spikes.showSpikeWaveforms.Value = 1;
        app.fn.showSpikeWaveforms()
        app.fn.plotData()

        % Spike matrix
        app.UI.settings.showSpikeMatrix = true;
        for j = 1:10
            ce.ui.neuroscope.diagnostics.randomize_t0(app)
            app.fn.plotData()
        end
        app.UI.settings.showSpikeMatrix = false;

        % Population dynamics
        app.UI.panel.spikes.populationRate.Value = 1;
        app.UI.panel.spikes.populationRateWindow.String = '0.01';
        app.UI.panel.spikes.populationRateSmoothing.String = '1';
        app.fn.tooglePopulationRate()
        for j = 1:10
            ce.ui.neuroscope.diagnostics.randomize_t0(app)
            app.fn.plotData()
        end

        app.UI.panel.spikes.populationRateWindow.String = '0.001';
        app.UI.panel.spikes.populationRateSmoothing.String = '100';
        app.fn.tooglePopulationRate()
        for j = 1:10
            ce.ui.neuroscope.diagnostics.randomize_t0(app)
            app.fn.plotData()
        end

        % Resetting values
        app.UI.panel.spikes.showSpikesBelowTrace.Value = 0;
        app.fn.showSpikesBelowTrace()

        app.UI.panel.spikes.showSpikeWaveforms.Value = 0;
        app.fn.showSpikeWaveforms()

        app.UI.settings.showSpikeMatrix = false;
    else
        disp('No spikes testing')
    end

    % % % % % % % % % % % % %
    % Cell metrics
    app.fn.toggleMetrics()
    if app.UI.panel.cell_metrics.useMetrics.Value == 1
        disp('Testing cell metrics')

        % Test putative cell type filter
        if ~isempty(app.UI.listbox.cellTypes.String)
            for i = 1:length(app.UI.listbox.cellTypes.String)
                app.UI.listbox.cellTypes.Value = i;
                app.fn.setCellTypeSelectSubset()
                for j = 1:10
                    ce.ui.neuroscope.diagnostics.randomize_t0(app)
                    app.fn.plotData()
                end
            end
        end

        % testing group data
        for i = 1:length(app.UI.panel.cell_metrics.groupMetric.String)
            app.UI.params.groupMetric = app.UI.panel.cell_metrics.groupMetric.String{i};
            for j = 1:10
                ce.ui.neuroscope.diagnostics.randomize_t0(app)
                app.fn.plotData()
            end
        end
        % Test cell filter

    else
        disp('No cell metrics testing')
    end

    app.UI.panel.spikes.showSpikes.Value=0;
    app.fn.toggleSpikes()

    app.UI.panel.cell_metrics.useMetrics.Value = 0;
    app.fn.toggleMetrics()

    app.UI.panel.spikes.populationRate.Value = 0;
    app.fn.tooglePopulationRate()

    % % % % % % % % % % % % %
    % Events
    if isfield(app.UI.data.detectecFiles,'events') && ~isempty(app.UI.data.detectecFiles.events)
        for j = 1:length(app.UI.data.detectecFiles.events)
            app.UI.settings.eventData = app.UI.data.detectecFiles.events{j};
            app.UI.settings.showEvents(j) = true;
            app.fn.showEvents(j)

            if any(app.UI.settings.showEvents)
                disp(['Testing events: ', app.UI.settings.eventData])
                app.UI.t0 = app.data.events.(app.UI.settings.eventData).time(1)-app.UI.settings.windowDuration/2;
                app.UI.t0 = app.data.events.(app.UI.settings.eventData).time(end)-app.UI.settings.windowDuration/2;

                % processing_steps
                app.UI.settings.processing_steps = true;
                app.fn.initTraces()
                app.fn.randomEvent()

                app.UI.settings.processing_steps = false;
                app.fn.initTraces()
                app.fn.randomEvent()

                % showEventsBelowTrace
                app.UI.settings.showEventsBelowTrace(j) = true;
                app.fn.initTraces()
                app.fn.randomEvent()

                app.UI.settings.showEventsBelowTrace(j) = false;
                app.fn.initTraces()
                app.fn.randomEvent()

                % showEventsIntervals
                app.UI.settings.showEventsIntervals = true;
                app.fn.initTraces()
                app.fn.randomEvent()

                app.UI.settings.showEventsIntervals = false;
                app.fn.initTraces()
                app.fn.randomEvent()

                app.fn.flagEvent()
                app.fn.flagEvent()

                for i = 1:10
                    app.fn.randomEvent()
                end
            else
                disp(['Not events testing for: ', app.UI.settings.eventData])
            end
        end
    else
        disp('No events testing')
    end
    app.UI.table.events_data.Data(:,4) = {false};
    app.UI.settings.showEvents(:) = false;

    % % % % % % % % % % % % %
    % States
    if ~isempty(app.UI.panel.states.files.String)
        for j = 1:length(app.UI.panel.states.files.String)
            app.UI.panel.states.files.Value = j;
            app.UI.settings.statesData = app.UI.panel.states.files.String{app.UI.panel.states.files.Value};
            app.fn.setStatesData()

            if app.UI.settings.showStates
                disp(['Testing states: ', app.UI.settings.statesData])
                for i = 1:10
                    ce.ui.neuroscope.diagnostics.randomize_t0(app)
                    app.fn.plotData()

                    app.fn.nextStates()
                    app.fn.plotData()

                    app.fn.previousStates()
                    app.fn.plotData()
                end

                for i = 1:10
                    app.UI.panel.states.statesNumber.String = num2str(i);
                    app.fn.gotoState()
                    app.fn.plotData()
                end
            else
                disp(['No states testing: ' app.UI.settings.statesData])
            end
            app.fn.showStates()
        end
    end

    % % % % % % % % % % % % %
    % Behavior
    if ~isempty(app.UI.panel.behavior.files.String)
        app.UI.panel.behavior.showBehavior.Value = 1;
        for j = 1:length(app.UI.panel.behavior.files.String)
            app.UI.panel.behavior.files.Value = j;
            app.fn.setBehaviorData()

            if app.UI.settings.showBehavior
                disp(['Testing behavior: ' app.UI.panel.behavior.files.String{app.UI.panel.behavior.files.Value}])
                for i = 1:10
                    ce.ui.neuroscope.diagnostics.randomize_t0(app)
                    app.fn.plotData()

                    app.fn.nextBehavior()
                    app.fn.plotData()

                    app.fn.previousBehavior()
                    app.fn.plotData()

                    % Linearize
                    app.UI.panel.behavior.plotBehaviorLinearized.Value = 1;
                    app.fn.plotBehaviorLinearized()
                    app.fn.plotData()
                    app.UI.panel.behavior.plotBehaviorLinearized.Value = 0;
                    app.fn.plotBehaviorLinearized()

                    % Below traces
                    app.UI.panel.behavior.showBehaviorBelowTrace.Value = 1;
                    app.fn.showBehaviorBelowTrace()
                    app.fn.plotData()
                    app.UI.panel.behavior.showBehaviorBelowTrace.Value = 0;
                    app.fn.showBehaviorBelowTrace()
                end
            else
                disp(['No behavior testing for: ' app.UI.panel.behavior.files.String{app.UI.panel.behavior.files.Value}])
            end
        end

        % Trials
        try
            app.UI.panel.behavior.showTrials.Value = 2;
        end
        app.fn.showTrials()
        if app.UI.settings.showTrials
            disp('Testing behavior trials')
            for i = 1:10
                app.UI.panel.behavior.trialNumber.String = num2str(i);
                app.fn.gotoTrial()
                app.fn.plotData()

                app.fn.nextTrial()
                app.fn.plotData()
                app.fn.previousTrial()
                app.fn.plotData()
            end
            disp('No behavior trials testing')
        end
        app.UI.panel.behavior.showBehavior.Value = 0;
        app.fn.showBehavior()
    end

    % % % % % % % % % % % % %
    % Other plots
    disp('Testing other plots')

    % Spectrogram
    app.UI.panel.spectrogram.showSpectrogram.Value = 1;
    app.UI.panel.spectrogram.spectrogramChannel.String = '1';
    app.UI.panel.spectrogram.spectrogramWindow.String = '0.2';
    app.UI.panel.spectrogram.freq_low.String = '10';
    app.UI.panel.spectrogram.freq_step_size.String = '5';
    app.UI.panel.spectrogram.freq_high.String = '100';

    app.fn.toggleSpectrogram()
    app.fn.plotData()

    app.UI.panel.spectrogram.showSpectrogram.Value = 0;
    app.UI.settings.spectrogram.show = false;

    % CSD
    app.UI.panel.csd.showCSD.Value = 1;
    app.fn.show_CSD()
    for j = 1:10
        ce.ui.neuroscope.diagnostics.randomize_t0(app)
        app.fn.plotData()
    end
    app.UI.panel.csd.showCSD.Value = 0;
    app.UI.settings.CSD.show = false;

    % RMS Noise inset
    disp('Testing RMS inset')
    app.UI.panel.RMSnoiseInset.showRMSnoiseInset.Value = 1;
    app.fn.toggleRMSnoiseInset()
    for j = 1:10
        ce.ui.neuroscope.diagnostics.randomize_t0(app)
        app.fn.plotData()
    end

    app.UI.panel.RMSnoiseInset.filter.Value = 1;
    app.fn.toggleRMSnoiseInset()
    app.fn.plotData()

    app.UI.panel.RMSnoiseInset.filter.Value = 2;
    app.fn.toggleRMSnoiseInset()
    app.fn.plotData()

    app.UI.panel.RMSnoiseInset.filter.Value = 3;
    app.UI.panel.RMSnoiseInset.lowerBand.String = '100';
    app.UI.panel.RMSnoiseInset.higherBand.String = '200';
    app.fn.toggleRMSnoiseInset()
    for j = 1:10
        ce.ui.neuroscope.diagnostics.randomize_t0(app)
        app.fn.plotData()
    end

    app.UI.panel.RMSnoiseInset.showRMSnoiseInset.Value = 0;

    % Instantaneous metrics
    disp('Testing instantaneous metrics')
    app.UI.panel.instantaneousMetrics.showPower.Value = 1;
    app.UI.panel.instantaneousMetrics.showSignal.Value = 1;
    app.UI.panel.instantaneousMetrics.showPhase.Value = 1;
    app.fn.toggleInstantaneousMetrics()
    for j = 1:10
        ce.ui.neuroscope.diagnostics.randomize_t0(app)
        app.fn.plotData()
    end

    app.UI.panel.instantaneousMetrics.showPower.Value = 1;
    app.UI.panel.instantaneousMetrics.showSignal.Value = 1;
    app.UI.panel.instantaneousMetrics.showPhase.Value = 0;
    app.fn.toggleInstantaneousMetrics()
    for j = 1:10
        ce.ui.neuroscope.diagnostics.randomize_t0(app)
        app.fn.plotData()
    end

    app.UI.panel.instantaneousMetrics.showPower.Value = 0;
    app.UI.panel.instantaneousMetrics.showSignal.Value = 1;
    app.UI.panel.instantaneousMetrics.showPhase.Value = 1;
    app.fn.toggleInstantaneousMetrics()
    for j = 1:10
        ce.ui.neuroscope.diagnostics.randomize_t0(app)
        app.fn.plotData()
    end

    app.UI.panel.instantaneousMetrics.showPower.Value = 1;
    app.UI.panel.instantaneousMetrics.showSignal.Value = 0;
    app.UI.panel.instantaneousMetrics.showPhase.Value = 0;
    app.fn.toggleInstantaneousMetrics()
    for j = 1:10
        ce.ui.neuroscope.diagnostics.randomize_t0(app)
        app.fn.plotData()
    end

    app.UI.panel.instantaneousMetrics.showPower.Value = 0;
    app.UI.panel.instantaneousMetrics.showSignal.Value = 0;
    app.UI.panel.instantaneousMetrics.showPhase.Value = 0;
    app.fn.toggleInstantaneousMetrics()

    % % % % % % % % % % % % %
    % Resetting settings
    app.UI.settings = settings_preTest;
    app.fn.resetZoom()
    app.fn.initTraces()
    app.fn.plotData()

    TestSuite_toc = toc(TestSuite_tic);
    app.fn.MsgLog(['Finished test suite (duration: ' num2str(TestSuite_toc,3),' seconds)'],2);
end
