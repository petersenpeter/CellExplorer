function controller=createViewer(varargin)
%CREATEVIEWER Prepare an isolated NeuroScope2 controller before session handoff.
% Public callers use NeuroScope2; run/close handles own this viewer lifetime.
controller=[];
% Shortcuts to built-in functions
% initUI, initData, initInputs, initTraces,
% ClickPlot
% In their own files: ce.ui.neuroscope.diagnostics (performTestSuite, benchmarks)
% plotData, plot_ephys, plotSpikeData, plotSpectrogram, plotTemporalStates, plotEventData, plotTimeseriesData, streamData
% plotAnalog, plotDigital, plotBehavior, plotTrials, plotRMSnoiseInset, plotSpikesPCAspace
% showEvents, showBehavior

% State shared by the viewer functions: one handle object, so that a function can
% live in its own file and still read and change it. See ce.ui.neuroscope.ViewerState.
app = ce.ui.neuroscope.ViewerState;
% BEGIN app.fn (generated): nested functions called by viewer functions in their own files
app.fn = struct( ...
    'changeTraceFilter',@changeTraceFilter, 'detectedSpikesBelowTrace',@detectedSpikesBelowTrace, ...
    'editElectrodeGroups',@editElectrodeGroups, 'flagEvent',@flagEvent, 'gotoState',@gotoState, ...
    'gotoTrial',@gotoTrial, 'initTraces',@initTraces, 'MsgLog',@MsgLog, 'nextBehavior',@nextBehavior, ...
    'nextStates',@nextStates, 'nextTrial',@nextTrial, 'plotBehaviorLinearized',@plotBehaviorLinearized, ...
    'plotData',@plotData, 'previousBehavior',@previousBehavior, 'previousStates',@previousStates, ...
    'previousTrial',@previousTrial, 'randomEvent',@randomEvent, 'resetZoom',@resetZoom, ...
    'setBehaviorData',@setBehaviorData, 'setCellTypeSelectSubset',@setCellTypeSelectSubset, ...
    'setStatesData',@setStatesData, 'show_CSD',@show_CSD, 'showBehavior',@showBehavior, ...
    'showBehaviorBelowTrace',@showBehaviorBelowTrace, 'showDetectedSpikeWaveforms',@showDetectedSpikeWaveforms, ...
    'showEvents',@showEvents, 'showIntan',@showIntan, 'showSpikesBelowTrace',@showSpikesBelowTrace, ...
    'showSpikeWaveforms',@showSpikeWaveforms, 'showStates',@showStates, 'showTrials',@showTrials, ...
    'toggleInstantaneousMetrics',@toggleInstantaneousMetrics, 'toggleMetrics',@toggleMetrics, ...
    'toggleRMSnoiseInset',@toggleRMSnoiseInset, 'toggleSpectrogram',@toggleSpectrogram, ...
    'toggleSpikes',@toggleSpikes, 'toogleDetectEvents',@toogleDetectEvents, 'toogleDetectSpikes',@toogleDetectSpikes, ...
    'tooglePopulationRate',@tooglePopulationRate);
% END app.fn
app.readers = ce.io.OwnedFileReaders;
app.initialization=ce.ui.neuroscope.InitializationGuard(app.readers);
initializationCleanup=onCleanup(@() app.initialization.abort());
try
app.binaryCache = [];
app.UI = []; % Struct with UI elements and settings
app.UI.t0 = 0; % Timestamp of the start of the current window (in seconds)
app.data = []; % Contains all external data loaded like data.session, data.spikes, data.events, data.states, data.behavior
app.ephys = []; % Struct with ephys data for current shown time interval, e.g. ephys.raw (raw unprocessed data), ephys.traces (processed data)
app.ephys.traces = [];
app.ephys.sr = [];
app.UI.selectedUnits = [];
app.UI.selectedUnitsColors = [];

app.spikes_raster = []; % Spike raster (used for highlighting, to minimize computations)
app.epoch_plotElements.t0 = [];
app.epoch_plotElements.events = [];
app.raster = [];
app.sliderMovedManually = false;
app.deviceWriter = [];
app.polygon1.handle = gobjects(0);

app.layoutPreferencesFile=fullfile(prefdir,'CellExplorer','NeuroScope2-layout.mat');
app.sidebarExtensions={};
if isdeployed && (isempty(varargin) || ~strcmp(varargin{1},'basepath')) % Check for if NeuroScope2 is running as a deployed app (compiled .exe or .app for windows and mac respectively)
    if ~isempty(varargin) % If a file name is provided it will load it.
        [app.basepath,app.basename,ext] = fileparts(varargin{1});
        if isequal(app.basepath,0)
            app.UI.priority = ext;
            return
        end
    else % Otherwise a file load dialog will be shown
        [file1,app.basepath] = uigetfile('*.mat;*.dat;*.lfp;*.xml','Please select a file with the basename in it from the basepath');
        if ~isequal(file1,0)
            temp1 = strsplit(file1,'.');
            app.basename = temp1{1};
            app.UI.priority = temp1{2};
        else
            return
        end
    end
else
    % Handling inputs if run from Matlab
    p = inputParser;
    addParameter(p,'basepath',pwd,@ischar);
    addParameter(p,'basename',[],@ischar);
    addParameter(p,'session',[],@isstruct);
    addParameter(p,'spikes',[],@ischar);
    addParameter(p,'events',[],@ischar);
    addParameter(p,'states',[],@ischar);
    addParameter(p,'behavior',[],@ischar);
    addParameter(p,'cellinfo',[],@ischar);
    addParameter(p,'channeltag',[],@ischar);
    addParameter(p,'performTestSuite',false,@islogical);
    addParameter(p,'layoutPreferencesFile',app.layoutPreferencesFile,@(x) ischar(x) && ~isempty(x));
    addParameter(p,'sidebarExtensions',{},@iscell);
    addParameter(p,'initialStream','',@(x) ischar(x) && ismember(x,{'','dat','lfp'}));
    parse(p,varargin{:})
    app.parameters = p.Results;
    app.layoutPreferencesFile=p.Results.layoutPreferencesFile;
    app.sidebarExtensions=p.Results.sidebarExtensions;
    app.basepath = p.Results.basepath;
    app.basename = p.Results.basename;
    if isempty(app.basename)
        app.basename = ce.io.basenameFromBasepath(app.basepath);
    end
    if ~isempty(app.parameters.session)
        app.basename = app.parameters.session.general.name;
        app.basepath = app.parameters.session.general.basePath;
    end
end

app.layoutPreferencesFile=ce.io.canonicalPath(app.layoutPreferencesFile);

app.int_gt_0 = @(n,sr) (isempty(n)) || (n <= 0 ) || (n >= sr/2) || isnan(n);

% % % % % % % % % % % % % % % % % % % % % %
% Initialization
% % % % % % % % % % % % % % % % % % % % % %

initUI
if ~isempty(app.parameters) && ~isempty(app.parameters.initialStream), app.UI.priority=app.parameters.initialStream; end
app.UI.departed=false; app.UI.nextViewer=[];
app.UI.journal=ce.curation.ViewerDraftJournal(app.basepath); app.UI.recoveryTimer=[]; app.UI.recoveryError='';
app.UI.fig.CloseRequestFcn=@requestClose;
tabs=struct('general',app.UI.panel.general.main,'spikes',app.UI.panel.spikedata.main, ...
    'other',app.UI.panel.other.main,'analysis',app.UI.panel.analysis.main);
app.UI.sidebarRegistry=ce.ui.neuroscope.SidebarRegistry(app.UI.fig,app.layoutPreferencesFile,tabs);
registerSidebarSections
app.UI.tableBindings={};
for key=fieldnames(app.UI.tableSections)'
    section=app.UI.tableSections.(key{1});
    app.UI.tableBindings{end+1}=app.UI.sidebarRegistry.register(['table_',key{1}],section);
end
bookmarkCallbacks=struct('select',@selectBookmark,'add',@(~,~) bookmarkAction('add'), ...
    'rename',@(~,~) bookmarkAction('rename'),'remove',@(~,~) bookmarkAction('remove'), ...
    'go',@(~,~) goToBookmark(0),'previous',@(~,~) goToBookmark(-1), ...
    'next',@(~,~) goToBookmark(1),'reload',@(~,~) reloadBookmarks(true), ...
    'import',@(~,~) bookmarkAction('import'));
[app.UI.bookmarkSection,app.UI.bookmarkControls]=ce.ui.neuroscope.buildBookmarkSection(app.UI.panel.general.main,app.UI.settings,bookmarkCallbacks);
% Place bookmarks immediately below the existing epoch strip.
contents=app.UI.panel.general.main.Contents;
epochIndex=find(contents==app.UI.panel.epochs.main,1);
app.UI.panel.general.main.Contents=[contents(1:epochIndex);contents(end);contents(epochIndex+1:end-1)];
app.UI.sidebarRegistry.register('general_bookmarks',app.UI.bookmarkSection);
app.UI.bookmarkStore=[];
app.UI.recordingOverview=ce.ui.neuroscope.RecordingOverview(app.UI.epochAxes,@jumpToOverview);
app.UI.overviewBinding=ce.ui.layout.bindSection(app.UI.recordingOverview,app.UI.panel.general.main,app.UI.panel.general.main1);
app.UI.summaryJob=[]; app.UI.signalSummary=[]; app.UI.activitySummary=[]; app.UI.summaryIdentity=[];
app.UI.qualityView=[]; app.UI.activityInset=[]; app.UI.rmsInset=[]; app.UI.channelSelection=[];
app.UI.spikePcaInset=[]; app.UI.spikeAmplitudeInset=[]; app.UI.spikeCountInset=[]; app.UI.spikeMatrixInset=[];
app.UI.pcaCoefficients={[],[]};
summaryCallbacks=struct('source',@(~,~) loadSummaryCache,'build',@(~,~) buildSummary, ...
    'cancel',@(~,~) cancelSummary,'show',@(~,~) updateSummaryPlot);
[app.UI.summarySection,app.UI.summaryControls]=ce.ui.neuroscope.buildSummarySection(app.UI.panel.general.main,app.UI.settings,summaryCallbacks);
contents=app.UI.panel.general.main.Contents; epochIndex=find(contents==app.UI.panel.epochs.main,1);
app.UI.panel.general.main.Contents=[contents(1:epochIndex);contents(end);contents(epochIndex+1:end-1)];
app.UI.sidebarRegistry.register('general_summary',app.UI.summarySection);
initData(app.basepath,app.basename);
initInputs
initTraces
context=struct('fontSize',app.UI.settings.fontsize,'getSession',@() app.data.session,'getTime',@() app.UI.t0);
for index=1:numel(app.sidebarExtensions)
    try
        spec=app.sidebarExtensions{index};
        assert(isstruct(spec) && isscalar(spec) && all(isfield(spec,{'id','tab','build'})), ...
            'ce:ui:InvalidExtension','Each sidebar extension needs id, tab and build fields.');
        app.UI.sidebarRegistry.add(spec.id,spec.tab,spec.build,context);
    catch exception
        warning('NeuroScope2:SidebarExtension','Could not add sidebar extension %d: %s',index,exception.message);
    end
end
app.UI.sidebarRegistry.flush();

if app.UI.settings.audioPlay
    initAudioDeviceWriter
end

% Build the first frame while hidden. A failed candidate never replaces the
% active viewer; its cleanup releases only its own readers and graphics.
plotData;
app.UI.preparedFrame=true;
drawnow;
ready=isfield(app.ephys,'loaded') && app.ephys.loaded && ~isempty(app.ephys.raw);
controller=struct('run',@runViewer,'close',@cleanupViewer,'ready',ready);
app.initialization.release(); delete(initializationCleanup);
catch exception
    % Figure callbacks retain this workspace, so release failed candidates
    % explicitly before propagating the error to the active viewer.
    app.initialization.abort(); delete(initializationCleanup);
    rethrow(exception);
end

    function next=runViewer
% Recovery is offered only for the active viewer, never a hidden candidate.
recovered=recoverDraft(app.UI.sessionFile,app.data.session);
if ~isequaln(recovered,app.data.session)
    app.data.session=recovered; initData(app.basepath,app.basename); initTraces; app.UI.preparedFrame=false;
end
app.UI.recoveryTimer=timer('ExecutionMode','fixedSpacing','Period',10,'BusyMode','drop', ...
    'TimerFcn',@(~,~) checkpointDrafts);
start(app.UI.recoveryTimer);
% Maximazing figure to full screen
if ~verLessThan('matlab', '9.4')
    set(app.UI.fig,'WindowState','maximize'), set(app.UI.fig,'visible','on')
else
    warning('off','MATLAB:HandleGraphics:ObsoletedProperty:JavaFrame')
    set(app.UI.fig,'visible','on')
    drawnow nocallbacks; frame_h = get(app.UI.fig,'JavaFrame'); set(frame_h,'Maximized',1); drawnow nocallbacks;
end

% Perform test suite by input parameter
if ~isempty(app.parameters) && app.parameters.performTestSuite
    app.UI.settings.allow_dialogs = false;
    ce.ui.neuroscope.diagnostics.performTestSuite(app)
    app.UI.t0 = -1;
end

% % % % % % % % % % % % % % % % % % % % % %
% Main while loop of the interface
% % % % % % % % % % % % % % % % % % % % % %

while app.UI.t0 >= 0
    % breaking if figure has been closed
    if ~ishandle(app.UI.fig)
        break
    else
        if ~app.UI.settings.stickySelection
            app.UI.selectedChannels = [];
            app.UI.selectedChannelsColors = [];

            app.UI.selectedUnits = [];
            app.UI.selectedUnitsColors = [];
        end

        % The candidate already prepared its first frame before handoff.
        if app.UI.preparedFrame, app.UI.preparedFrame=false; else, plotData; end

        if app.UI.t0 == app.UI.t_total-app.UI.settings.windowDuration
            app.UI.streamingText = text(app.UI.plot_axis1,app.UI.settings.windowDuration/2,1,'End of file','FontWeight', 'Bold','VerticalAlignment', 'top','HorizontalAlignment','center','color',app.UI.settings.primaryColor,'HitTest','off');
        end

        % Updating epoch axes
        app.UI.recordingOverview.setWindow(app.UI.t0,app.UI.settings.windowDuration,app.UI.t_total);

        % Update UI text and slider
        app.UI.elements.lower.time.String = num2str(app.UI.t0);
        setTimeText(app.UI.t0)

        app.sliderMovedManually = false;
        app.UI.elements.lower.slider.Value = max(0,min(app.UI.t0/max(eps,app.UI.t_total-app.UI.settings.windowDuration)*100,100));
        if app.UI.settings.debug
            drawnow
        end
        app.UI.elements.lower.performance.String = ['  Processing: ' num2str(toc(app.UI.timerInterface),3) ' seconds (', num2str(numel(app.ephys.traces)*2/1024/1024,3) ' MB ephys data)'];
        uiwait(app.UI.fig);

        % Tracking viewed timestamps in file (the history can be used by pressing the backspace key)
        app.UI.settings.stream = false;
        app.UI.t0 = max([0,min([app.UI.t0,app.UI.t_total-app.UI.settings.windowDuration])]);
        if app.UI.track && app.UI.t0_track(end) ~= app.UI.t0
            app.UI.t0_track = [app.UI.t0_track,app.UI.t0];
        end
        app.UI.track = true;
    end
    app.UI.timerInterface = tic;
end

% % % % % % % % % % % % % % % % % % % % % %
% Closing
% % % % % % % % % % % % % % % % % % % % % %

% Closing all file readers
app.readers.close();

% Closing main figure if open
if ishandle(app.UI.fig)
    close(app.UI.fig);
end

% Using google analytics for anonymous tracking of usage
ce.integrations.trackUsage('NeuroScope2',1);

% Unexpected exits retain recovery drafts rather than silently saving sources.
checkpointDrafts;
stopRecoveryTimer;

next=app.UI.nextViewer;
    end

% Embedded functions
% % % % % % % % % % % % % % % % % % % % % %

    function stopSummaryJob
        if isfield(app.UI,'summaryJob') && ~isempty(app.UI.summaryJob)
            if isvalid(app.UI.summaryJob), delete(app.UI.summaryJob); end
            app.UI.summaryJob=[];
        end
    end

    function cancelSummary
        if isempty(app.UI.summaryJob) || ~isvalid(app.UI.summaryJob), return; end
        stopSummaryJob
        app.UI.summaryControls.cancel.Enable='off';
        app.UI.summaryControls.build.Enable='on';
        app.UI.summaryControls.status.String='Build cancelled; previous summary retained.';
    end

    function directory=summaryDirectory
        directory=fullfile(fileparts(app.layoutPreferencesFile),'NeuroScope2-summaries');
    end

    function loadSummaryCache
        stopSummaryJob
        app.UI.summaryControls.cancel.Enable='off'; app.UI.summaryControls.build.Enable='off';
        app.UI.signalSummary=[]; app.UI.summaryIdentity=[];
        try
            if app.UI.summaryControls.source.Value==1
                file=app.UI.data.fileNameLFP; sr=app.data.session.extracellular.srLfp; precision=lfpPrecision;
            else
                file=app.UI.data.fileName; sr=app.data.session.extracellular.sr; precision=app.UI.settings.precision;
            end
            app.UI.summaryIdentity=ce.io.recordingSummaryIdentity(file,app.data.session.extracellular.nChannels,precision,sr,app.UI.settings.leastSignificantBit);
            app.UI.summaryControls.build.Enable='on';
            app.UI.signalSummary=ce.io.recordingSummaryCache(summaryDirectory,app.UI.summaryIdentity);
            if isempty(app.UI.signalSummary)
                app.UI.summaryControls.status.String='Not built. Build scans this signal once.';
            else
                app.UI.summaryControls.status.String='Loaded cached signal summary.';
            end
            omitted=0; if ~isempty(app.UI.signalSummary), omitted=app.UI.signalSummary.invalidCount; end
            app.UI.summaryControls.status.TooltipString=sprintf('All channels; unfiltered RMS/peak. Nonfinite values excluded: %g. Axis labels show the full-scale value. Build / rebuild forces a new scan.',omitted);
        catch exception
            app.UI.summaryControls.status.String='Summary unavailable: see tooltip.';
            app.UI.summaryControls.status.TooltipString=exception.message;
        end
        updateSummaryPlot
    end

    function buildSummary
        stopSummaryJob
        % Refresh identity so an explicit rebuild can follow a changed file.
        previous=app.UI.signalSummary;
        loadSummaryCache
        if isempty(app.UI.summaryIdentity), return; end
        if isempty(app.UI.signalSummary) && ~isempty(previous) && isequal(previous.identity,app.UI.summaryIdentity)
            app.UI.signalSummary=previous; updateSummaryPlot
        end
        try
            app.UI.summaryJob=ce.ui.neuroscope.SummaryJob(app.UI.fig,app.UI.summaryIdentity,@summaryProgress,@summaryCompleted,@summaryFailed);
            app.UI.summaryControls.build.Enable='off'; app.UI.summaryControls.cancel.Enable='on';
            app.UI.summaryControls.status.String='Building summary: 0%';
            app.UI.summaryJob.start();
        catch exception
            summaryFailed(exception);
        end
    end

    function summaryProgress(fraction)
        app.UI.summaryControls.status.String=sprintf('Building summary: %.0f%%',100*fraction);
    end

    function summaryCompleted(result)
        if ~isequal(result.identity,app.UI.summaryIdentity), return; end
        try
            ce.io.recordingSummaryCache(summaryDirectory,app.UI.summaryIdentity,result);
            app.UI.signalSummary=result;
            app.UI.summaryControls.status.String='Summary ready and cached.';
            app.UI.summaryControls.status.TooltipString=sprintf('All %d channels. Nonfinite values excluded: %g. Full-scale labels are in microvolts and total spikes/second.',result.identity.channels,result.invalidCount);
        catch exception
            if ismember(exception.identifier,{'ce:overview:SourceChanged','ce:overview:InvalidSource','ce:overview:MissingSource'})
                app.UI.signalSummary=[]; summaryFailed(exception); return
            end
            % The complete result is useful even if the personal cache is unwritable.
            app.UI.signalSummary=result;
            app.UI.summaryControls.status.String='Summary ready; cache save failed.';
            app.UI.summaryControls.status.TooltipString=exception.message;
        end
        stopSummaryJob
        app.UI.summaryControls.build.Enable='on'; app.UI.summaryControls.cancel.Enable='off';
        updateSummaryPlot
    end

    function summaryFailed(exception)
        stopSummaryJob
        if ismember(exception.identifier,{'ce:overview:SourceChanged','ce:overview:InvalidSource','ce:overview:MissingSource'})
            app.UI.signalSummary=[];
        end
        app.UI.summaryControls.build.Enable='on'; app.UI.summaryControls.cancel.Enable='off';
        app.UI.summaryControls.status.String='Summary failed: see tooltip.';
        app.UI.summaryControls.status.TooltipString=exception.message;
        updateSummaryPlot
    end

    function updateSummaryPlot
        names={'LFP','Raw'}; signal=app.UI.signalSummary; activity=app.UI.activitySummary;
        if ~app.UI.summaryControls.show.Value, signal=[]; activity=[]; end
        app.UI.recordingOverview.setSeries(ce.ui.neuroscope.summarySeries(signal,names{app.UI.summaryControls.source.Value},activity));
        app.UI.overviewBinding.flush();
    end

    function refreshOverviewLanes
        events=struct; states=struct;
        if isfield(app.UI.data.detectecFiles,'events') && isfield(app.data,'events')
            for laneIndex=find(app.UI.settings.showEvents(:)')
                if laneIndex<=numel(app.UI.data.detectecFiles.events)
                    laneName=app.UI.data.detectecFiles.events{laneIndex};
                    if isfield(app.data.events,laneName), events.(laneName)=app.data.events.(laneName); end
                end
            end
        end
        if app.UI.settings.showStates && isfield(app.data,'states') && isfield(app.data.states,app.UI.settings.statesData)
            states=app.data.states.(app.UI.settings.statesData);
        end
        app.UI.recordingOverview.setLanes(ce.ui.neuroscope.overviewLanes(events,states,app.UI.settings.colormap));
        app.UI.overviewBinding.flush();
    end

    function reloadBookmarks(fromDisk)
        if nargin<1, fromDisk=false; end
        try
            if ~fromDisk && ~isempty(app.UI.bookmarkStore) && strcmp(app.UI.bookmarkStore.File,app.UI.sessionFile)
                % A metadata editor Save establishes a new trusted baseline;
                % Apply only replaces the local bookmark draft.
                if ~strcmp(app.UI.bookmarkStore.Revision,app.UI.sessionRevision)
                    currentRevision='';
                    if isfile(app.UI.sessionFile), currentRevision=ce.pipeline.fileFingerprint(app.UI.sessionFile); end
                    if strcmp(currentRevision,app.UI.sessionRevision)
                        app.UI.bookmarkStore.reload(app.UI.sessionRevision);
                    end
                end
                if isfield(app.data.session,'bookmarks')
                    app.UI.bookmarkStore.setDraft(app.data.session.bookmarks);
                end
                refreshBookmarks; return
            end
            directory=fullfile(fileparts(app.layoutPreferencesFile),'NeuroScope2-bookmarks');
            draft=app.data.session;
            if fromDisk && isfield(draft,'bookmarks'), draft=rmfield(draft,'bookmarks'); end
            app.UI.bookmarkStore=ce.curation.SessionBookmarkStore(app.UI.sessionFile,draft,directory);
            if app.UI.bookmarkStore.HasBookmarks
                app.data.session.bookmarks=app.UI.bookmarkStore.Entries;
            elseif isfield(app.data.session,'bookmarks')
                app.data.session=rmfield(app.data.session,'bookmarks');
            end
            if fromDisk && isfield(app.UI,'savedDraft')
                if isfield(app.data.session,'bookmarks')
                    app.UI.savedDraft.session.bookmarks=app.data.session.bookmarks;
                elseif isfield(app.UI.savedDraft.session,'bookmarks')
                    app.UI.savedDraft.session=rmfield(app.UI.savedDraft.session,'bookmarks');
                end
            end
            app.UI.bookmarkControls.status.String='Positions are in seconds.';
            app.UI.bookmarkControls.status.TooltipString='';
        catch exception
            bookmarkError(exception);
        end
        refreshBookmarks
    end

    function refreshBookmarks
        entries=struct('name',{},'time',{});
        if ~isempty(app.UI.bookmarkStore), entries=app.UI.bookmarkStore.Entries; end
        app.UI.recordingOverview.setBookmarks(entries);
        hasEntries=~isempty(entries);
        if hasEntries
            labels=arrayfun(@(item) sprintf('%s  [%.3f s]',item.name,item.time),entries,'UniformOutput',false);
            for item=1:numel(entries)
                if entries(item).time>app.UI.t_total, labels{item}=[labels{item},' (outside recording)']; end
            end
            app.UI.bookmarkControls.selection.String=labels;
            app.UI.bookmarkControls.selection.Value=min(app.UI.bookmarkControls.selection.Value,numel(entries));
        else
            app.UI.bookmarkControls.selection.String={'No bookmarks'}; app.UI.bookmarkControls.selection.Value=1;
        end
        state='off'; if hasEntries, state='on'; end
        set([app.UI.bookmarkControls.selection app.UI.bookmarkControls.rename app.UI.bookmarkControls.remove ...
            app.UI.bookmarkControls.go app.UI.bookmarkControls.previous app.UI.bookmarkControls.next],'Enable',state);
        state='off'; if ~isempty(app.UI.bookmarkStore) && app.UI.t_total>0, state='on'; end
        app.UI.bookmarkControls.add.Enable=state;
        canImport=~isempty(app.UI.bookmarkStore) && app.UI.bookmarkStore.CanImport;
        app.UI.bookmarkSection.setRowVisible('import',canImport);
    end

    function selectBookmark(~,~)
        if isempty(app.UI.bookmarkStore) || isempty(app.UI.bookmarkStore.Entries), return; end
        app.UI.bookmarkControls.name.String=app.UI.bookmarkStore.Entries(app.UI.bookmarkControls.selection.Value).name;
    end

    function bookmarkAction(action)
        if isempty(app.UI.bookmarkStore), return; end
        try
            switch action
                case 'add'
                    if app.UI.t_total<=0, return; end
                    app.UI.bookmarkStore.add(app.UI.bookmarkControls.name.String,max(0,min(app.UI.t0,app.UI.t_total)),app.data.session);
                case 'rename'
                    app.UI.bookmarkStore.rename(app.UI.bookmarkControls.selection.Value,app.UI.bookmarkControls.name.String,app.data.session);
                case 'remove'
                    app.UI.bookmarkStore.remove(app.UI.bookmarkControls.selection.Value,app.data.session);
                case 'import'
                    app.UI.bookmarkStore.importPersonal(app.data.session);
            end
            app.data.session.bookmarks=app.UI.bookmarkStore.Entries;
            app.UI.savedDraft.session.bookmarks=app.UI.bookmarkStore.Entries;
            % Advance only our own metadata revision; external edits remain guarded.
            if strcmp(app.UI.sessionRevision,app.UI.bookmarkStore.PreviousRevision)
                app.UI.sessionRevision=app.UI.bookmarkStore.Revision;
            end
            app.UI.bookmarkControls.status.String='Bookmarks saved in session.';
            app.UI.bookmarkControls.status.TooltipString='';
            refreshBookmarks
            if strcmp(action,'add'), app.UI.bookmarkControls.selection.Value=numel(app.UI.bookmarkStore.Entries); end
        catch exception
            bookmarkError(exception);
        end
    end

    function bookmarkError(exception)
        app.UI.bookmarkControls.status.String='Bookmark error: see tooltip / MATLAB.';
        app.UI.bookmarkControls.status.TooltipString=exception.message;
        warning('NeuroScope2:Bookmarks','%s',exception.message);
    end

    function goToBookmark(direction)
        if isempty(app.UI.bookmarkStore) || isempty(app.UI.bookmarkStore.Entries), return; end
        entries=app.UI.bookmarkStore.Entries;
        if direction==0
            index=app.UI.bookmarkControls.selection.Value;
        else
            index=ce.ui.neuroscope.bookmarkNeighbor(entries,app.UI.bookmarkControls.selection.Value, ...
                app.UI.t0,app.UI.settings.windowDuration,app.UI.t_total,direction);
            if isempty(index), return; end
        end
        if entries(index).time>app.UI.t_total
            app.UI.bookmarkControls.status.String='Bookmark is outside this recording.'; return
        end
        app.UI.bookmarkControls.selection.Value=index; selectBookmark([],[]);
        jumpToOverview(entries(index).time);
    end

    function jumpToOverview(time)
        if ~isnumeric(time) || ~isscalar(time) || ~isfinite(time), return; end
        if ~isempty(app.UI.bookmarkStore)
            entries=app.UI.bookmarkStore.Entries;
            index=app.UI.bookmarkControls.selection.Value;
            % Keep an explicit selection when multiple names share a position.
            if index>numel(entries) || entries(index).time~=time
                index=find([entries.time]==time,1);
            end
            if ~isempty(index)
                app.UI.bookmarkControls.selection.Value=index; selectBookmark([],[]);
            end
        end
        app.UI.settings.stream=false;
        app.UI.t0=max(0,min(time,max(0,app.UI.t_total-app.UI.settings.windowDuration)));
        resetZoom
        uiresume(app.UI.fig);
    end

    function registerSidebarSections
        entries={ ...
            'general_trace',app.UI.traceSection,app.UI.traceSectionListener; ...
            'other_events',app.UI.eventsSection,app.UI.eventsSectionBinding; ...
            'other_states',app.UI.statesSection,app.UI.statesSectionBinding; ...
            'other_behavior',app.UI.behaviorSection,app.UI.behaviorSectionBinding; ...
            'other_timeSeriesActions',app.UI.timeseriesActionsSection,app.UI.timeseriesActionsBinding};
        groups={ ...
            {'general_channels','general_tags','general_notes','general_rawTimeSeries'},app.UI.generalActionSections,app.UI.generalActionBindings; ...
            {'spikes_display','spikes_metrics','spikes_selection','spikes_population','spikes_sorting'},app.UI.spikeSections,app.UI.spikeSectionBindings; ...
            {'analysis_spectrogram','analysis_csd','analysis_rms','analysis_instantaneous','analysis_audio','analysis_quality'},app.UI.analysisSections,app.UI.analysisSectionBindings};
        for group=1:size(groups,1)
            ids=groups{group,1}; sections=groups{group,2}; bindings=groups{group,3};
            for entry=1:numel(ids), entries(end+1,:)={ids{entry},sections{entry},bindings{entry}}; end
        end
        for entry=1:size(entries,1)
            app.UI.sidebarRegistry.register(entries{entry,1},entries{entry,2},entries{entry,3});
        end
    end

    function content=newTableSection(key,parent,title,height)
        userHeight=[];
        if isfield(app.UI.savedTableHeights,key), userHeight=app.UI.savedTableHeights.(key); end
        section=ce.ui.layout.ResizablePanel(parent,title,height,userHeight,@(value) storeTableHeight(key,value));
        app.UI.tableSections.(key)=section; content=section.Content;
    end

    function storeTableHeight(key,value)
        try
            ce.ui.neuroscope.saveTableHeight(app.layoutPreferencesFile,key,value);
        catch exception
            warning('NeuroScope2:TableLayoutSave','Table resized, but its height could not be saved: %s',exception.message);
        end
    end

    function initUI % Initialize the UI (settings, parameters, figure, menu, panels, axis)

        % % % % % % % % % % % % % % % % % % % % % %
        % System settings
        % % % % % % % % % % % % % % % % % % % % % %

        app.UI.forceNewData = true; % Reload raw data on display
        app.UI.timerInterface = tic;
        app.UI.timers.slider = tic;
        app.UI.iLine = 1;
        app.UI.colorLine = lines(256);
        app.UI.freeText = '';
        app.UI.selectedChannels = [];
        app.UI.selectedChannelsColors = [];
        app.UI.legend = {};
        app.UI.settings.saveMetadata = true; % Save metadata on exit
        app.UI.settings.fileRead = 'bof';
        app.UI.settings.channelList = [];
        app.UI.settings.brainRegionsToHide = [];
        app.UI.settings.channelTags.hide = [];
        app.UI.settings.channelTags.filter = [];
        app.UI.settings.channelTags.highlight = [];
        app.UI.settings.normalClick = true;
        app.UI.settings.addEventonClick = 0;
        app.UI.settings.columns = 1;
        app.UI.settings.allow_dialogs = true;

        % Spikes settings
        app.UI.settings.showSpikes = false;

        app.UI.settings.showKilosort = false;
        app.UI.settings.showKlusta = false;
        app.UI.settings.showSpykingcircus = false;
        app.UI.settings.reverseSpikeSorting = 'ascend'; % 'ascend' or 'descend'

        % Cell metrics
        app.UI.settings.useMetrics = false;

        % Event settings
        app.UI.settings.showEvents = false;
        app.UI.settings.eventData = [];

        % Timeseries settings
        app.UI.settings.showTimeseries = false;
        app.UI.settings.timeseriesData = [];

        % States settings
        app.UI.settings.showStates = false;
        app.UI.settings.statesData = [];

        % Behavior settings
        app.UI.settings.showBehavior = false;
        app.UI.settings.behaviorData = [];

        % Intan settings
        app.UI.settings.intan_showAnalog = false;
        app.UI.settings.intan_showAux = false;
        app.UI.settings.intan_showDigital = false;

        % Cell metrics
        app.UI.params.cellTypes = [];
        app.UI.params.cell_class_count = [];
        app.UI.groupData1.groupsList = {'groups','tags','groundTruthClassification'};
        app.UI.tableData.Column1 = 'putativeCellType';
        app.UI.tableData.Column2 = 'firingRate';
        app.UI.params.subsetTable = [];
        app.UI.params.subsetFilter = [];
        app.UI.params.subsetCellType = [];
        app.UI.params.subsetGroups = [];
        app.UI.params.sortingMetric = 'putativeCellType';
        app.UI.params.groupMetric = 'putativeCellType';

        % Audio
        preferences.audioPlay = false; % Can be true or false
        app.UI.settings.playAudioFirst = false; % Must be false
        app.UI.settings.deviceWriterActive = false; % Must be false

        % % % % % % % % % % % % % % % % % % % % % %
        % User preferences/settings
        % % % % % % % % % % % % % % % % % % % % % %

        app.UI.settings = preferences_NeuroScope2(app.UI.settings);
        app.UI.tableSections=struct; app.UI.savedTableHeights=struct;
        try
            app.UI.savedTableHeights=ce.ui.neuroscope.readTableHeights(app.layoutPreferencesFile);
        catch exception
            warning('NeuroScope2:TableLayoutLoad','Using automatic table heights: %s',exception.message);
        end

        % % % % % % % % % % % % % % % % % % % % % %
        % Creating figure
        % % % % % % % % % % % % % % % % % % % % % %

        app.UI.fig = figure('Name','NeuroScope2','NumberTitle','off','renderer','opengl','KeyPressFcn', @keyPress,'KeyReleaseFcn',@keyRelease,'DefaultAxesLooseInset',[.01,.01,.01,.01],'visible','off','pos',[0,0,1600,800],'DefaultTextInterpreter', 'none', 'DefaultLegendInterpreter', 'none', 'MenuBar', 'None');
        app.initialization.Figure=app.UI.fig;
        if ~verLessThan('matlab', '9.3')
            menuLabel = 'Text';
            menuSelectedFcn = 'MenuSelectedFcn';
        else
            menuLabel = 'Label';
            menuSelectedFcn = 'Callback';
        end
        uix.tracking('off')

        % % % % % % % % % % % % % % % % % % % % % %
        % Creating menu

        % NeuroScope2
        app.UI.menu.cellExplorer.topMenu = uimenu(app.UI.fig,menuLabel,'NeuroScope2');
        uimenu(app.UI.menu.cellExplorer.topMenu,menuLabel,'About NeuroScope2',menuSelectedFcn,@AboutDialog);
        uimenu(app.UI.menu.cellExplorer.topMenu,menuLabel,'Benchmark NeuroScope2',menuSelectedFcn,@(varargin) ce.ui.neuroscope.diagnostics.benchmarkStream(app,varargin{:}));
        uimenu(app.UI.menu.cellExplorer.topMenu,menuLabel,'Perform test suite of NeuroScope2',menuSelectedFcn,@(varargin) ce.ui.neuroscope.diagnostics.performTestSuite(app,varargin{:}));
        uimenu(app.UI.menu.cellExplorer.topMenu,menuLabel,'Quit',menuSelectedFcn,@exitNeuroScope2,'Separator','on','Accelerator','W');

        % File
        app.UI.menu.file.topMenu = uimenu(app.UI.fig,menuLabel,'File');
        uimenu(app.UI.menu.file.topMenu,menuLabel,'Load session from folder',menuSelectedFcn,@loadFromFolder);
        uimenu(app.UI.menu.file.topMenu,menuLabel,'Load session from file',menuSelectedFcn,@loadFromFile,'Accelerator','O');
        app.UI.menu.file.recentSessions.main = uimenu(app.UI.menu.file.topMenu,menuLabel,'Recent sessions...','Separator','on');
        uimenu(app.UI.menu.file.topMenu,menuLabel,'Export figure data...',menuSelectedFcn,@exportPlotData,'Separator','on');
        uimenu(app.UI.menu.file.topMenu,menuLabel,'Create video...',menuSelectedFcn,@createVideo,'Separator','on');

        % Session
        app.UI.menu.session.topMenu = uimenu(app.UI.fig,menuLabel,'Session');
        uimenu(app.UI.menu.session.topMenu,menuLabel,'View metadata',menuSelectedFcn,@viewSessionMetaData);
        uimenu(app.UI.menu.session.topMenu,menuLabel,'Save metadata',menuSelectedFcn,@saveSessionMetadata);
        uimenu(app.UI.menu.session.topMenu,menuLabel,'Open basepath',menuSelectedFcn,@openSessionDirectory,'Separator','on');

        % Cell metrics
        app.UI.menu.cellExplorer.topMenu = uimenu(app.UI.fig,menuLabel,'Cell metrics');
        app.UI.menu.cellExplorer.defineGroupData = uimenu(app.UI.menu.cellExplorer.topMenu,menuLabel,'Open group data dialog',menuSelectedFcn,@defineGroupData);
        app.UI.menu.cellExplorer.saveCellMetrics = uimenu(app.UI.menu.cellExplorer.topMenu,menuLabel,'Save cell_metrics',menuSelectedFcn,@saveCellMetrics);
        uimenu(app.UI.menu.cellExplorer.topMenu,menuLabel,'Open CellExplorer',menuSelectedFcn,@openCellExplorer);

        % Settings
        app.UI.menu.display.topMenu = uimenu(app.UI.fig,menuLabel,'Settings');
        app.UI.menu.display.ShowHideMenu = uimenu(app.UI.menu.display.topMenu,menuLabel,'Show full menu',menuSelectedFcn,@ShowHideMenu);
        app.UI.menu.display.removeDC = uimenu(app.UI.menu.display.topMenu,menuLabel,'Remove DC from ephys traces',menuSelectedFcn,@removeDC,'Separator','on');
        app.UI.menu.display.medianFilter = uimenu(app.UI.menu.display.topMenu,menuLabel,'Apply median filter to ephys traces',menuSelectedFcn,@medianFilter);
        app.UI.menu.display.plotTracesInColumns = uimenu(app.UI.menu.display.topMenu,menuLabel,'Multiple columns',menuSelectedFcn,@columnTraces,'Separator','on');
        app.UI.menu.display.plotStyleDynamicRange = uimenu(app.UI.menu.display.topMenu,menuLabel,'Dynamic ephys range plot',menuSelectedFcn,@plotStyleDynamicRange,'Checked','on');
        app.UI.menu.display.narrowPadding = uimenu(app.UI.menu.display.topMenu,menuLabel,'Narrow ephys padding',menuSelectedFcn,@narrowPadding);
        app.UI.menu.display.resetZoomOnNavigation = uimenu(app.UI.menu.display.topMenu,menuLabel,'Reset zoom on navigation',menuSelectedFcn,@resetZoomOnNavigation);
        app.UI.menu.display.showScalebar = uimenu(app.UI.menu.display.topMenu,menuLabel,'Show vertical scale bar',menuSelectedFcn,@showScalebar);
        app.UI.menu.display.showTimeScalebar = uimenu(app.UI.menu.display.topMenu,menuLabel,'Show time scale bar',menuSelectedFcn,@showTimeScalebar);
        app.UI.menu.display.showChannelNumbers = uimenu(app.UI.menu.display.topMenu,menuLabel,'Show channel numbers',menuSelectedFcn,@ShowChannelNumbers);
        app.UI.menu.display.stickySelection = uimenu(app.UI.menu.display.topMenu,menuLabel,'Sticky selection of channels',menuSelectedFcn,@setStickySelection);

        app.UI.menu.display.channelOrder.topMenu = uimenu(app.UI.menu.display.topMenu,menuLabel,'Channel order','Separator','on');
        app.UI.menu.display.channelOrder.option(1) = uimenu(app.UI.menu.display.channelOrder.topMenu,menuLabel,'Electrode groups',menuSelectedFcn,@setChannelOrder);
        app.UI.menu.display.channelOrder.option(2) = uimenu(app.UI.menu.display.channelOrder.topMenu,menuLabel,'Flipped electrode groups',menuSelectedFcn,@setChannelOrder);
        app.UI.menu.display.channelOrder.option(3) = uimenu(app.UI.menu.display.channelOrder.topMenu,menuLabel,'Ascending channel order',menuSelectedFcn,@setChannelOrder);
        app.UI.menu.display.channelOrder.option(4) = uimenu(app.UI.menu.display.channelOrder.topMenu,menuLabel,'Descending channel order',menuSelectedFcn,@setChannelOrder);
        app.UI.menu.display.channelOrder.option(app.UI.settings.channelOrder).Checked = 'on';

        app.UI.menu.display.colorgroups.topMenu = uimenu(app.UI.menu.display.topMenu,menuLabel,'Color groups');
        app.UI.menu.display.colorgroups.option(1) = uimenu(app.UI.menu.display.colorgroups.topMenu,menuLabel,'By electrode groups',menuSelectedFcn,@setColorGroups);
        app.UI.menu.display.colorgroups.option(2) = uimenu(app.UI.menu.display.colorgroups.topMenu,menuLabel,'By channel order',menuSelectedFcn,@setColorGroups);
        app.UI.menu.display.colorgroups.option(3) = uimenu(app.UI.menu.display.colorgroups.topMenu,menuLabel,'By custom-sized channel groups',menuSelectedFcn,@setColorGroups);
        app.UI.menu.display.colorgroups.option(app.UI.settings.colorByChannels).Checked = 'on';


        app.UI.menu.display.colormap = uimenu(app.UI.menu.display.topMenu,menuLabel,'Color maps');
        app.UI.menu.display.changeColormap = uimenu(app.UI.menu.display.colormap,menuLabel,'Change colormap of ephys traces',menuSelectedFcn,@changeColormap);
        app.UI.menu.display.changeSpikesColormap = uimenu(app.UI.menu.display.colormap,menuLabel,'Change colormap of spikes',menuSelectedFcn,@changeSpikesColormap);
        app.UI.menu.display.changeBackgroundColor = uimenu(app.UI.menu.display.colormap,menuLabel,'Change background color & primary color',menuSelectedFcn,@changeBackgroundColor);

        app.UI.menu.display.colormap = uimenu(app.UI.menu.display.topMenu,menuLabel,'Trace parameters');
        app.UI.menu.display.changeLinewidth = uimenu(app.UI.menu.display.colormap,menuLabel,'Change linewidth of ephys traces',menuSelectedFcn,@changeLinewidth);

        app.UI.menu.display.detectedSpikes = uimenu(app.UI.menu.display.topMenu,menuLabel,'Detected spikes','Separator','on');
        app.UI.menu.display.detectedSpikesBelowTrace = uimenu(app.UI.menu.display.detectedSpikes,menuLabel,'Show below traces',menuSelectedFcn,@detectedSpikesBelowTrace);
        app.UI.menu.display.spikesDetectionPolarity = uimenu(app.UI.menu.display.detectedSpikes,menuLabel,'Detect both polarities',menuSelectedFcn,@detectedSpikesPolarity);
        app.UI.menu.display.showDetectedSpikesPopulationRate = uimenu(app.UI.menu.display.detectedSpikes,menuLabel,'Show population rate',menuSelectedFcn,@showDetectedSpikesPopulationRate);
        app.UI.menu.display.showDetectedSpikeWaveforms = uimenu(app.UI.menu.display.detectedSpikes,menuLabel,'Show waveforms',menuSelectedFcn,@showDetectedSpikeWaveforms);
        app.UI.menu.display.colorDetectedSpikesByWidth = uimenu(app.UI.menu.display.detectedSpikes,menuLabel,'Color by waveform width',menuSelectedFcn,@toggleColorDetectedSpikesByWidth);
        app.UI.menu.display.showDetectedSpikesPCAspace = uimenu(app.UI.menu.display.detectedSpikes,menuLabel,'Show PCA space (beta feature)',menuSelectedFcn,@showDetectedSpikesPCAspace);
        app.UI.menu.display.showDetectedSpikesAmplitudeDistribution = uimenu(app.UI.menu.display.detectedSpikes,menuLabel,'Show spike amplitude distribution',menuSelectedFcn,@showDetectedSpikesAmplitudeDistribution);
        app.UI.menu.display.showDetectedSpikesCountAcrossChannels = uimenu(app.UI.menu.display.detectedSpikes,menuLabel,'Show count across channels',menuSelectedFcn,@showDetectedSpikesCountAcrossChannels);

        app.UI.menu.display.detectedEvents = uimenu(app.UI.menu.display.topMenu,menuLabel,'Detected events');
        app.UI.menu.display.detectedEventsBelowTrace = uimenu(app.UI.menu.display.detectedEvents,menuLabel,'Show below traces',menuSelectedFcn,@detectedEventsBelowTrace);

        app.UI.menu.display.debug = uimenu(app.UI.menu.display.topMenu,menuLabel,'Debug','Separator','on',menuSelectedFcn,@toggleDebug);

        % Analysis
        app.UI.menu.analysis.topMenu = uimenu(app.UI.fig,menuLabel,'Analysis');
        try
            initAnalysisToolsMenu
        end
        app.UI.menu.analysis.summaryFigure = uimenu(app.UI.menu.analysis.topMenu,menuLabel,'Summary figure',menuSelectedFcn,@summaryFigure,'Separator','on');


        % BrainSTEM: reviewed two-way metadata synchronization (ce.integrations.brainstem)
        app.UI.menu.brainstem.topMenu = ce.ui.brainstem.addMenu(app.UI.fig,struct('session',@() app.data.session,'adopt',@adoptBrainstemSession,'log',@MsgLog),menuLabel,menuSelectedFcn);

        % Help
        app.UI.menu.help.topMenu = uimenu(app.UI.fig,menuLabel,'Help');
        uimenu(app.UI.menu.help.topMenu,menuLabel,'Mouse and keyboard shortcuts',menuSelectedFcn,@HelpDialog);
        uimenu(app.UI.menu.help.topMenu,menuLabel,'CellExplorer website',menuSelectedFcn,@openWebsite,'Separator','on');
        uimenu(app.UI.menu.help.topMenu,menuLabel,'- About NeuroScope2',menuSelectedFcn,@openWebsite);
        uimenu(app.UI.menu.help.topMenu,menuLabel,'- Tutorial on metadata',menuSelectedFcn,@openWebsite);
        uimenu(app.UI.menu.help.topMenu,menuLabel,'- Documentation on session metadata',menuSelectedFcn,@openWebsite);
        uimenu(app.UI.menu.help.topMenu,menuLabel,'Support',menuSelectedFcn,@openWebsite,'Separator','on');
        uimenu(app.UI.menu.help.topMenu,menuLabel,'- Submit feature request',menuSelectedFcn,@openWebsite);
        uimenu(app.UI.menu.help.topMenu,menuLabel,'- Report an issue',menuSelectedFcn,@openWebsite);

        % % % % % % % % % % % % % % % % % % % % % %
        % Creating UI/panels

        app.UI.grid_panels = uix.GridFlex( 'Parent', app.UI.fig, 'Spacing', 5, 'Padding', 0); % Flexib grid box
        app.UI.panel.left = uix.VBoxFlex('Parent',app.UI.grid_panels,'position',[0 0.66 0.26 0.31]); % Left panel

        app.UI.panel.center = uix.VBox( 'Parent', app.UI.grid_panels, 'Spacing', 0, 'Padding', 0 ); % Center flex box
        % UI.panel.right = uix.VBoxFlex('Parent',UI.grid_panels,'position',[0 0.66 0.26 0.31]); % Right panel
        set(app.UI.grid_panels, 'Widths', [270 -1],'MinimumWidths',[220 1]); % set grid panel size
        % Separation of the center box into three panels: title panel, plot panel and lower info panel
        app.UI.panel.plots = uipanel('position',[0 0 1 1],'BorderType','none','Parent',app.UI.panel.center,'BackgroundColor','k'); % Main plot panel
        % The measured status strip is added after its callback controls are built.

        % Left panel tabs
        app.UI.uitabgroup = uiextras.TabPanel('Parent', app.UI.panel.left, 'Padding', 1,'FontSize',app.UI.settings.fontsize ,'TabSize',50);
        app.UI.panel.general.main1  = uix.ScrollingPanel('Parent',app.UI.uitabgroup, 'Padding', 0 );
        app.UI.panel.general.main  = uix.VBox('Parent',app.UI.panel.general.main1, 'Padding', 1);
        app.UI.panel.spikedata.main1  = uix.ScrollingPanel('Parent',app.UI.uitabgroup, 'Padding', 0 );
        app.UI.panel.spikedata.main  = uix.VBox('Parent',app.UI.panel.spikedata.main1, 'Padding', 1);
        app.UI.panel.other.main1  = uix.ScrollingPanel('Parent',app.UI.uitabgroup, 'Padding', 0 );
        app.UI.panel.other.main  = uix.VBox('Parent',app.UI.panel.other.main1, 'Padding', 1);
        app.UI.panel.analysis.main1  = uix.ScrollingPanel('Parent',app.UI.uitabgroup, 'Padding', 0 );
        app.UI.panel.analysis.main  = uix.VBox('Parent',app.UI.panel.analysis.main1, 'Padding', 1);
        app.UI.uitabgroup.TabNames = {'General', 'Spikes','Other','Analysis'};

        % % % % % % % % % % % % % % % % % % % % % %
        % 1. PANEL: General elements
        % Keep the original compact navigation arrangement.
        navigationCallbacks=struct('play',@(~,~)streamDataButtons,'playEnd',@(~,~)streamDataButtons2, ...
            'back',@(~,~)back,'advance',@(~,~)advance,'increaseAmplitude',@(~,~)increaseAmplitude, ...
            'decreaseAmplitude',@(~,~)decreaseAmplitude,'keyPress',@keyPress);
        [app.UI.panel.general.navigation,app.UI.navigationControls]=ce.ui.neuroscope.buildNavigationSection(app.UI.panel.general.main,app.UI.settings,navigationCallbacks);
        app.UI.buttons.play1=app.UI.navigationControls.play1;
        app.UI.buttons.play2=app.UI.navigationControls.play2;

        % Trace rows own their geometry; retain existing control handles/callbacks.
        traceCallbacks = struct('changePlotStyle',@changePlotStyle,'changeColorScale',@changeColorScale, ...
            'changeTraceFilter',@changeTraceFilter,'extraSpacing',@extraSpacing, ...
            'plotEnergy',@plotEnergy,'toogleDetectEvents',@toogleDetectEvents,'toogleDetectSpikes',@toogleDetectSpikes);
        [app.UI.traceSection,traceControls] = ce.ui.neuroscope.buildTraceSection(app.UI.panel.general.main,app.UI.settings,traceCallbacks);
        for field = fieldnames(traceControls)'
            app.UI.panel.general.(field{1}) = traceControls.(field{1});
        end

        % Electrode groups
        channelContent=newTableSection('channels',app.UI.panel.general.main,'',200);
        app.UI.uitabgroup_channels = uiextras.TabPanel('Parent', channelContent, 'Padding', 1,'FontSize',app.UI.settings.fontsize ,'TabSize',50);
        app.UI.panel.electrodeGroups.main  = uix.VBox('Parent',app.UI.uitabgroup_channels, 'Padding', 1);
        app.UI.panel.chanelList.main  = uix.VBox('Parent',app.UI.uitabgroup_channels, 'Padding', 1);
        app.UI.panel.brainRegions.main  = uix.VBox('Parent',app.UI.uitabgroup_channels, 'Padding', 1);
        app.UI.panel.chanCoords.main  = uix.VBox('Parent',app.UI.uitabgroup_channels, 'Padding', 1);
        app.UI.uitabgroup_channels.TabNames = {'Groups', 'Channels','Regions','Layout'};

        app.UI.table.electrodeGroups = uitable(app.UI.panel.electrodeGroups.main,'Data',{false,'','','',''},'Units','normalized','Position',[0 0 1 1],'ColumnWidth',{20 20 45 200 80},'columnname',{'','','Group','Channels        ','Label'},'RowName',[],'ColumnEditable',[true false false false false],'CellEditCallback',@editElectrodeGroups,'CellSelectionCallback',@ClicktoSelectFromTable);
        generalCallbacks=struct('buttonsElectrodeGroups',@buttonsElectrodeGroups,'buttonsChannelTags',@buttonsChannelTags, ...
            'showTimeseriesBelowTrace',@showTimeseriesBelowTrace,'editIntanMeta',@editIntanMeta,'keyPress',@keyPress);
        [app.UI.channelActionsSection,app.UI.channelActions]=ce.ui.neuroscope.buildChannelActions(app.UI.panel.general.main,app.UI.settings,generalCallbacks);
        app.UI.panel.electrodeGroupsButtons=app.UI.channelActions.main;

        % Channel list
        app.UI.listbox.channelList = uicontrol('Parent',app.UI.panel.chanelList.main,'Style','listbox','Position',[0 0 1 1],'Units','normalized','String',{'1'},'min',0,'Value',1,'fontweight', 'bold','Callback',@buttonChannelList,'KeyPressFcn', {@keyPress});

        % Brain regions
        app.UI.table.brainRegions = uitable(app.UI.panel.brainRegions.main,'Data',{false,'','',''},'Units','normalized','Position',[0 0 1 1],'ColumnWidth',{20 45 125 45},'columnname',{'','Region','Channels','Groups'},'RowName',[],'ColumnEditable',[true false false false],'CellEditCallback',@editBrainregionList);

        % Channel coordinates
        app.UI.chanCoordsAxes = axes('Parent',app.UI.panel.chanCoords.main,'Units','Normalize','Position',[0 0 1 1],'YLim',[0,1],'YTick',[],'XTick',[]); axis tight

        % Channel tags
        app.UI.panel.channelTagsList = newTableSection('channelTags',app.UI.panel.general.main,'Channel tags',140);
        app.UI.table.channeltags = uitable(app.UI.panel.channelTagsList,'Data', {'','',false,false,false,'',''},'Units','normalized','Position',[0 0 1 1],'ColumnWidth',{20 60 20 20 20 55 55},'columnname',{'','Tags',char(8226),'+','-','Channels','Groups'},'RowName',[],'ColumnEditable',[false false true true true true false],'CellEditCallback',@editChannelTags,'CellSelectionCallback',@ClicktoSelectFromTable2);
        [app.UI.tagActionsSection,app.UI.tagActions]=ce.ui.neuroscope.buildTagActions(app.UI.panel.general.main,app.UI.settings,generalCallbacks);
        app.UI.panel.channelTagsButtons=app.UI.tagActions.main;
        [app.UI.notesSection,app.UI.panel.notes]=ce.ui.neuroscope.buildNotesSection(app.UI.panel.general.main,app.UI.settings,@getNotes);

        % Epochs
        app.UI.panel.epochs.main = uipanel('Parent',app.UI.panel.general.main,'title','Recording overview');
        app.UI.epochAxes = axes('Parent',app.UI.panel.epochs.main,'Units','Normalize','Position',[.08 .28 .84 .66],'YLim',[0,1],'YTick',[],'ButtonDownFcn',@ClickEpochs,'XTick',[]); axis tight %,'Color',UI.settings.background,'XColor',UI.settings.primaryColor,'TickLength',[0.005, 0.001],'XMinorTick','on',,'Clipping','off');

        % Time series data
        app.UI.panel.timeseriesdata.main = newTableSection('rawTimeSeries',app.UI.panel.general.main,'Raw time series data',80);
        app.UI.table.timeseriesdata = uitable(app.UI.panel.timeseriesdata.main,'Data',{false,'','',''},'Units','normalized','Position',[0 0 1 1],'ColumnWidth',{20 35 125 45},'columnname',{'','Tag','File name','nChan'},'RowName',[],'ColumnEditable',[true false false false],'CellEditCallback',@showIntan);
        [app.UI.rawTimeseriesSection,app.UI.rawTimeseriesActions]=ce.ui.neuroscope.buildRawTimeseriesActions(app.UI.panel.general.main,app.UI.settings,generalCallbacks);
        app.UI.panel.timeseriesdata.showTimeseriesBelowTrace=app.UI.rawTimeseriesActions.showTimeseriesBelowTrace;

        % Defining flexible panel heights
        set(app.UI.panel.general.main, 'Heights', [65 app.UI.traceSection.PreferredHeight -210 app.UI.channelActionsSection.PreferredHeight -90 app.UI.tagActionsSection.PreferredHeight app.UI.notesSection.PreferredHeight 65 -150 app.UI.rawTimeseriesSection.PreferredHeight],'MinimumHeights',[65 app.UI.traceSection.PreferredHeight 200 app.UI.channelActionsSection.PreferredHeight 140 app.UI.tagActionsSection.PreferredHeight app.UI.notesSection.PreferredHeight 65 80 app.UI.rawTimeseriesSection.PreferredHeight]);
        app.UI.panel.general.main1.MinimumWidths = 218;
        app.UI.traceSectionListener = ce.ui.layout.bindSection(app.UI.traceSection,app.UI.panel.general.main,app.UI.panel.general.main1);
        app.UI.generalActionSections={app.UI.channelActionsSection,app.UI.tagActionsSection,app.UI.notesSection,app.UI.rawTimeseriesSection};
        app.UI.generalActionBindings=cell(size(app.UI.generalActionSections));
        for sectionIndex=1:numel(app.UI.generalActionSections)
            app.UI.generalActionBindings{sectionIndex}=ce.ui.layout.bindSection(app.UI.generalActionSections{sectionIndex},app.UI.panel.general.main,app.UI.panel.general.main1);
        end

        % % % % % % % % % % % % % % % % % % % % % %
        % 2. PANEL: Spikes related metrics

        spikeCallbacks=struct('toggleSpikes',@toggleSpikes, ...
            'showSpikesBelowTrace',@showSpikesBelowTrace, ...
            'setSpikesGroupColors',@setSpikesGroupColors, ...
            'setSpikesYData',@setSpikesYData, ...
            'showSpikeWaveforms',@showSpikeWaveforms, ...
            'showSpikesPCAspace',@showSpikesPCAspace, ...
            'showSpikeMatrix',@showSpikeMatrix, ...
            'reverseSpikeSorting',@reverseSpikeSorting, ...
            'toggleMetrics',@toggleMetrics, ...
            'defineGroupData',@defineGroupData, ...
            'setGroupMetric',@setGroupMetric, ...
            'setSortingMetric',@setSortingMetric, ...
            'filterCellsByText',@filterCellsByText, ...
            'keyPress',@keyPress, ...
            'metricsButtons',@metricsButtons, ...
            'tooglePopulationRate',@tooglePopulationRate, ...
            'showKilosort',@showKilosort, ...
            'showKlusta',@showKlusta, ...
            'showSpykingcircus',@showSpykingcircus);
        [app.UI.spikesSection,app.UI.panel.spikes]=ce.ui.neuroscope.buildSpikesSection(app.UI.panel.spikedata.main,app.UI.settings,spikeCallbacks);
        [app.UI.metricsSection,app.UI.panel.cell_metrics]=ce.ui.neuroscope.buildMetricsSection(app.UI.panel.spikedata.main,app.UI.settings,spikeCallbacks);

        app.UI.panel.cellTypes.main = newTableSection('cellTypes',app.UI.panel.spikedata.main,'Putative cell types',100);
        app.UI.listbox.cellTypes = uicontrol('Parent',app.UI.panel.cellTypes.main,'Style','listbox', 'Units','normalized','Position',[0 0 1 1],'String',{''},'Enable','off','max',20,'min',0,'Value',[],'Callback',@setCellTypeSelectSubset,'KeyPressFcn', @keyPress,'tooltip','Filter putative cell types. Select to filter');

        % Table with list of cells
        app.UI.panel.cellTable.main = newTableSection('cells',app.UI.panel.spikedata.main,'List of cells',160);
        app.UI.table.cells = uitable(app.UI.panel.cellTable.main,'Data', {false,'','',''},'Units','normalized','Position',[0 0 1 1],'ColumnWidth',{20 25 118 55},'columnname',{'','#','Cell type','Rate (Hz)'},'RowName',[],'ColumnEditable',[true false false false],'ColumnFormat',{'logical','char','char','numeric'},'CellEditCallback',@editCellTable,'Enable','off');
        [app.UI.cellSelectionSection,app.UI.cellSelectionControls]=ce.ui.neuroscope.buildCellSelectionSection(app.UI.panel.spikedata.main,app.UI.settings,spikeCallbacks);
        app.UI.panel.metricsButtons=app.UI.cellSelectionControls.main;
        [app.UI.populationSection,populationControls]=ce.ui.neuroscope.buildPopulationSection(app.UI.panel.spikedata.main,app.UI.settings,spikeCallbacks);
        app.UI.panel.populationAnalysis.main=populationControls.main;
        for field={'populationRate','populationRateWindow','populationRateSmoothing'}
            app.UI.panel.spikes.(field{1})=populationControls.(field{1});
        end
        [app.UI.sortingSection,app.UI.panel.spikesorting]=ce.ui.neuroscope.buildSortingSection(app.UI.panel.spikedata.main,app.UI.settings,spikeCallbacks);

        % Defining flexible panel heights
        spikeHeights=[app.UI.spikesSection.PreferredHeight app.UI.metricsSection.PreferredHeight 100 -200 ...
            app.UI.cellSelectionSection.PreferredHeight app.UI.populationSection.PreferredHeight app.UI.sortingSection.PreferredHeight];
        spikeMinimums=spikeHeights; spikeMinimums(3:4)=[60 160];
        set(app.UI.panel.spikedata.main,'Heights',spikeHeights,'MinimumHeights',spikeMinimums);
        app.UI.spikeSections={app.UI.spikesSection,app.UI.metricsSection,app.UI.cellSelectionSection,app.UI.populationSection,app.UI.sortingSection};
        app.UI.spikeSectionBindings=cell(size(app.UI.spikeSections));
        for sectionIndex=1:numel(app.UI.spikeSections)
            app.UI.spikeSectionBindings{sectionIndex}=ce.ui.layout.bindSection(app.UI.spikeSections{sectionIndex},app.UI.panel.spikedata.main,app.UI.panel.spikedata.main1);
        end
        app.UI.panel.spikedata.main1.MinimumWidths = 218;
        ce.ui.layout.fitScrollingStack(app.UI.panel.spikedata.main,app.UI.panel.spikedata.main1);

        % % % % % % % % % % % % % % % % % % % % % %
        % 3. PANEL: Other datatypes

        % Events
        app.UI.panel.events.table = newTableSection('events',app.UI.panel.other.main,'Events (*.events.mat)',180);
        app.UI.table.events_data = uitable(app.UI.panel.events.table,'Data', {'','',false,false,false},'Units','normalized','Position',[0 0 1 1],'ColumnWidth',{20 85 42 50 45},'columnname',{'','Name','Show','Active','Below'},'RowName',[],'ColumnEditable',[false false true true true],'CellEditCallback',@setEventData,'CellSelectionCallback',@table_events_click);

        eventCallbacks=struct('showEventsIntervals',@showEventsIntervals,'processing_steps',@processing_steps, ...
            'saveEvent',@saveEvent,'gotoEvents',@gotoEvents,'previousEvent',@previousEvent, ...
            'randomEvent',@(~,~)randomEvent,'nextEvent',@nextEvent,'flagEvent',@flagEvent, ...
            'addEvent',@addEvent,'addInterval',@addInterval,'removeInterval',@removeInterval,'keyPress',@keyPress);
        [app.UI.eventsSection,eventControls]=ce.ui.neuroscope.buildEventsSection(app.UI.panel.other.main,app.UI.settings,eventCallbacks);
        for field=fieldnames(eventControls)'
            app.UI.panel.events.(field{1})=eventControls.(field{1});
        end

        dataCallbacks=struct('setStatesData',@setStatesData, ...
            'showStates',@showStates, ...
            'previousStates',@previousStates, ...
            'nextStates',@nextStates, ...
            'gotoState',@gotoState, ...
            'setBehaviorData',@setBehaviorData, ...
            'showBehavior',@showBehavior, ...
            'previousBehavior',@previousBehavior, ...
            'nextBehavior',@nextBehavior, ...
            'showBehaviorBelowTrace',@showBehaviorBelowTrace, ...
            'plotBehaviorLinearized',@plotBehaviorLinearized, ...
            'showTrials',@showTrials, ...
            'previousTrial',@previousTrial, ...
            'nextTrial',@nextTrial, ...
            'gotoTrial',@gotoTrial, ...
            'keyPress',@keyPress);
        [app.UI.statesSection,app.UI.panel.states]=ce.ui.neuroscope.buildStatesSection(app.UI.panel.other.main,app.UI.settings,dataCallbacks);
        [app.UI.behaviorSection,app.UI.panel.behavior]=ce.ui.neuroscope.buildBehaviorSection(app.UI.panel.other.main,app.UI.settings,dataCallbacks);

        % Time series
        app.UI.panel.timeseries.table = newTableSection('timeSeries',app.UI.panel.other.main,'Time series (*.timeseries.mat)',120);
        app.UI.table.timeseries_data = uitable(app.UI.panel.timeseries.table,'ColumnFormat',{'char','char','logical',{'Full trace','Window','Custom'},'char','char'},'Units','normalized','Position',[0 0 1 1],'ColumnWidth',{20 85 42 80 80 100},'columnname',{'','Name','Show','Range','Custom limits','Channels'},'RowName',[],'ColumnEditable',[false false true true true true],'CellEditCallback',@setTimeseriesData,'CellSelectionCallback',@table_timeseries_click);
        [app.UI.timeseriesActionsSection,app.UI.timeseriesActions]=ce.ui.neuroscope.buildTimeseriesActions(app.UI.panel.other.main,app.UI.settings,struct('plotTimeSeries',@plotTimeSeries,'keyPress',@keyPress));
        app.UI.panel.timeseries.main=app.UI.timeseriesActions.main;

        % Defining flexible panel heights
        set(app.UI.panel.other.main, 'Heights', [-120 app.UI.eventsSection.PreferredHeight app.UI.statesSection.PreferredHeight app.UI.behaviorSection.PreferredHeight -120 app.UI.timeseriesActionsSection.PreferredHeight],'MinimumHeights',[180 app.UI.eventsSection.PreferredHeight app.UI.statesSection.PreferredHeight app.UI.behaviorSection.PreferredHeight 120 app.UI.timeseriesActionsSection.PreferredHeight]);
        app.UI.panel.other.main1.MinimumWidths = 218;
        app.UI.eventsSectionBinding = ce.ui.layout.bindSection(app.UI.eventsSection,app.UI.panel.other.main,app.UI.panel.other.main1);
        app.UI.statesSectionBinding=ce.ui.layout.bindSection(app.UI.statesSection,app.UI.panel.other.main,app.UI.panel.other.main1);
        app.UI.behaviorSectionBinding=ce.ui.layout.bindSection(app.UI.behaviorSection,app.UI.panel.other.main,app.UI.panel.other.main1);
        app.UI.timeseriesActionsBinding=ce.ui.layout.bindSection(app.UI.timeseriesActionsSection,app.UI.panel.other.main,app.UI.panel.other.main1);

        % % % % % % % % % % % % % % % % % % % % % %
        % 4. PANEL: Analysis

        % Spectrogram
        [app.UI.spectrogramSection,app.UI.panel.spectrogram]=ce.ui.neuroscope.buildSpectrogramSection(app.UI.panel.analysis.main,app.UI.settings,@toggleSpectrogram);

        [app.UI.csdSection,app.UI.panel.csd]=ce.ui.neuroscope.buildCSDSection(app.UI.panel.analysis.main,app.UI.settings,@show_CSD);
        [app.UI.rmsSection,app.UI.panel.RMSnoiseInset]=ce.ui.neuroscope.buildRMSSection(app.UI.panel.analysis.main,app.UI.settings,@toggleRMSnoiseInset);
        [app.UI.instantaneousSection,app.UI.panel.instantaneousMetrics]=ce.ui.neuroscope.buildInstantaneousSection(app.UI.panel.analysis.main,app.UI.settings,@toggleInstantaneousMetrics);
        [app.UI.audioSection,app.UI.panel.audio]=ce.ui.neuroscope.buildAudioSection(app.UI.panel.analysis.main,app.UI.settings,@togglePlayAudio);

        [app.UI.qualitySection,app.UI.qualityControls]=ce.ui.neuroscope.buildQualitySection(app.UI.panel.analysis.main,app.UI.settings,@openChannelQuality,@changeChannelInset,@useActivityChannel,@changeInsetPalette);

        % Every Analysis section measures its own contents.
        app.UI.analysisSections={app.UI.spectrogramSection,app.UI.csdSection,app.UI.rmsSection,app.UI.instantaneousSection,app.UI.audioSection,app.UI.qualitySection};
        analysisHeights=cellfun(@(section) section.PreferredHeight,app.UI.analysisSections);
        set(app.UI.panel.analysis.main,'Heights',analysisHeights,'MinimumHeights',analysisHeights);
        app.UI.panel.analysis.main1.MinimumWidths=218;
        app.UI.analysisSectionBindings=cell(size(app.UI.analysisSections));
        for sectionIndex=1:numel(app.UI.analysisSections)
            app.UI.analysisSectionBindings{sectionIndex}=ce.ui.layout.bindSection(app.UI.analysisSections{sectionIndex},app.UI.panel.analysis.main,app.UI.panel.analysis.main1);
        end
        app.UI.spectrogramSectionBinding=app.UI.analysisSectionBindings{1};

        % % % % % % % % % % % % % % % % % % % % % %
        % Lower info panel elements
        statusCallbacks=struct('setTime',@setTime,'setWindowsSize',@setWindowsSize, ...
            'setScaling',@setScaling,'moveSlider',@moveSlider,'keyPress',@keyPress);
        app.UI.statusStrip=ce.ui.neuroscope.StatusStrip(app.UI.panel.center,app.UI.settings,statusCallbacks);
        app.UI.panel.info=app.UI.statusStrip.Panel;
        app.UI.elements.lower=app.UI.statusStrip.Controls;
        addlistener(app.UI.elements.lower.slider,'Value','PostSet',@movingSlider);
        app.sliderMovedManually=true;
        set(app.UI.panel.center,'Heights',[-1 app.UI.statusStrip.PreferredHeight]);
        app.UI.statusStripBinding=ce.ui.layout.bindSection(app.UI.statusStrip,app.UI.panel.center);

        % % % % % % % % % % % % % % % % % % % % % %
        % Creating plot axes
        app.UI.plot_axis1 = axes('Parent',app.UI.panel.plots,'Units','Normalize','Position',[0 0 1 1],'ButtonDownFcn',@ClickPlot,'Color',app.UI.settings.background,'XColor',app.UI.settings.primaryColor,'TickLength',[0.005, 0.001],'XMinorTick','on','XLim',[0,app.UI.settings.windowDuration],'YLim',[0,1],'YTickLabel',[],'Clipping','off');
        hold on
        app.UI.plot_axis1.XAxis.MinorTick = 'on';
        app.UI.plot_axis1.XAxis.MinorTickValues = 0:0.01:2;
        set(0,'units','pixels');
        ce.ui.interaction.dragZoom(app.UI.plot_axis1,'on');
        app.UI.Pix_SS = get(0,'screensize');
        app.UI.Pix_SS = app.UI.Pix_SS(3)*2;

        setScalingText

    end

    function plotData
        insetLayoutGuard=ce.ui.neuroscope.InsetView.batchLayout(app.UI.plot_axis1); %#ok<NASGU>
        % Generates all data plots
        app.UI.t0 = max([0,min([app.UI.t0,app.UI.t_total-app.UI.settings.windowDuration])]);

        % Persistent inset axes survive trace redraws; hide disabled/stale layers.
        hideSpikeInsets; app.UI.pcaCoefficients={[],[]};

        % Deletes existing plot data
        delete(app.UI.plot_axis1.Children)
        set(app.UI.fig,'CurrentAxes',app.UI.plot_axis1)

        if app.UI.settings.resetZoomOnNavigation
            resetZoom
        end

        app.UI.legend = {};

        % Ephys traces
        if ~app.UI.settings.playAudioFirst
            load_ephys_data
        end
        plot_ephys

        % KiloSort data
        if app.UI.settings.showKilosort
            plotKilosortData(app.UI.t0,app.UI.t0+app.UI.settings.windowDuration,'c')
        end

        % Klusta data
        if app.UI.settings.showKlusta
            plotKlustaData(app.UI.t0,app.UI.t0+app.UI.settings.windowDuration,'g')
        end

        % Spyking circus data
        if app.UI.settings.showSpykingcircus
            plotSpykingcircusData(app.UI.t0,app.UI.t0+app.UI.settings.windowDuration,'m')
        end

        % Spike data
        if app.UI.settings.showSpikes
            plotSpikeData(app.UI.t0,app.UI.t0+app.UI.settings.windowDuration,app.UI.settings.primaryColor,app.UI.plot_axis1)
            if app.UI.settings.showSpikeMatrix, plotSpikeMatrix; end
        end

        % Spectrogram
        if app.UI.settings.spectrogram.show && app.ephys.loaded
            plotSpectrogram
        end

        % Instantaneous metrics
        if app.UI.settings.instantaneousMetrics.show && app.ephys.loaded
            plotInstantaneousMetrics
        end

        % States data
        if app.UI.settings.showStates
            plotTemporalStates(app.UI.t0,app.UI.t0+app.UI.settings.windowDuration)
        end

        % Event data
        if any(app.UI.settings.showEvents)
            if sum(app.UI.settings.showEvents)>1
                addLegend('Events:')
            end
            for i = 1:numel(app.UI.settings.showEvents)
                if app.UI.settings.showEvents(i)
                    eventName = app.UI.data.detectecFiles.events{i};
                    if sum(app.UI.settings.showEvents)>1
                        if strcmp(app.UI.settings.eventData,eventName)
                            addLegend(eventName,app.UI.settings.primaryColor);
                        else
                            addLegend(eventName,app.UI.colors_events(i,:));
                        end
                    end
                    plotEventData(eventName,app.UI.t0,app.UI.t0+app.UI.settings.windowDuration,app.UI.colors_events(i,:));
                end
            end
        end

        % Time series
        if any([app.UI.table.timeseries_data.Data{:,3}])
            if any([app.UI.table.timeseries_data.Data{:,3}])
                addLegend('Timeseries:')
            end
            for i = 1:length(app.UI.data.detectecFiles.timeseries)
                timeserieName = app.UI.data.detectecFiles.timeseries{i};
                if app.UI.settings.timeseries.(timeserieName).show
                    %
                    % if any([UI.table.timeseries_data.Data{:,3}])
                    %     if strcmp(UI.settings.timeserieData,timeserieName)
                    %         addLegend(timeserieName,UI.settings.primaryColor);
                    %     else
                    %         addLegend(timeserieName,UI.colors_timeseries(i,:));
                    %     end
                    % end
                    plotTimeseriesData(timeserieName,app.UI.t0,app.UI.t0+app.UI.settings.windowDuration,app.UI.colors_timeseries(i,:),2);
                end
            end
        end

        % Analog time series
        if app.UI.settings.intan_showAnalog
            plotAnalog('adc')
        end

        % Time series aux (analog)
        if app.UI.settings.intan_showAux
            plotAnalog('aux')
        end

        % Digital time series
        if app.UI.settings.intan_showDigital
            plotDigital('dig')
        end

        % Behavior
        if app.UI.settings.showBehavior
            plotBehavior(app.UI.t0,app.UI.t0+app.UI.settings.windowDuration,[0.5 0.5 0.5])
        end

        % Trials
        if app.UI.settings.showTrials
            plotTrials(app.UI.t0,app.UI.t0+app.UI.settings.windowDuration)
        end

        % Plotting RMS noise inset
        if app.ephys.loaded && app.UI.settings.plotRMSnoiseInset && ~isempty(app.UI.channelOrder)
            plotRMSnoiseInset
        elseif ~isempty(app.UI.rmsInset) && isvalid(app.UI.rmsInset)
            app.UI.rmsInset.hide();
        end

        % Showing detected spikes in a spike-waveform-PCA plot inset
        if app.ephys.loaded && app.UI.settings.detectSpikes && ~isempty(app.UI.channelOrder) && app.UI.settings.showDetectedSpikesPCAspace
            plotSpikesPCAspace(app.raster,2)
        end

        % Showing amplitude distribution of detected spikes in plot inset
        if app.ephys.loaded && app.UI.settings.detectSpikes && ~isempty(app.UI.channelOrder) && app.UI.settings.showDetectedSpikesAmplitudeDistribution
            plotSpikesAmplitudeDistribution(app.raster,app.UI.settings.primaryColor)
        end

        % Showing amplitude distribution of detected spikes in plot inset
        if app.ephys.loaded && app.UI.settings.detectSpikes && ~isempty(app.UI.channelOrder) && app.UI.settings.showDetectedSpikesCountAcrossChannels
            plotSpikesCountAcrossChannels(app.raster)
        end



        if ~isempty(app.UI.legend)
        	text(1/400,0.005,app.UI.legend,'FontWeight', 'Bold','BackgroundColor',app.UI.settings.textBackground,'VerticalAlignment', 'bottom','Units','normalized','HorizontalAlignment','left','HitTest','off','Interpreter','tex')
        end
        updateChannelQuality;
        updateChannelInset;
        selectQualityChannel(app.UI.channelSelection);
    end

    function text_center(message)
        text(app.UI.plot_axis1,0.5,0.5,message,'Color',app.UI.settings.primaryColor,'FontSize',14,'Units','normalized','FontWeight', 'Bold','BackgroundColor',app.UI.settings.textBackground)
    end

    function addLegend(text_string,clr)
        % text_string: text string
        % clr: numeric color

        if nargin==1 % Considered a legend header
            if ischar(app.UI.settings.primaryColor)
                str2rgb=@(x)get(line('color',x),'color');
                clr = str2rgb(app.UI.settings.primaryColor);
            else
                clr = app.UI.settings.primaryColor;
            end
            % Adding empty line above legend header
            if ~isempty(app.UI.legend)
                app.UI.legend = [app.UI.legend;' '];
            end
        end
        text_string = (['\color[rgb]{',ce.ui.formatCommaSeparated(clr),'} ',text_string]);
        app.UI.legend = [app.UI.legend;text_string];
    end

    function load_ephys_data
        % Setting booleans for validating ephys loading and plotting
        app.ephys.loaded = false;
        app.ephys.plotted = false;
        app.ephys.traces = [];
        app.ephys.raw = [];
        app.ephys.qualityKey = [];
        % Filtered detection data belongs only to the current window.
        if isfield(app.ephys,'filt'), app.ephys=rmfield(app.ephys,'filt'); end
        if app.UI.settings.plotStyle == 4 % lfp file
            if app.UI.fid.lfp == -1
                app.UI.settings.stream = false;
                app.ephys.loaded = false;
                text_center('Failed to load LFP data')
                return
            end
            app.ephys.sr = app.data.session.extracellular.srLfp;
            fileID = app.UI.fid.lfp;
        elseif app.UI.fid.ephys == -1 && app.UI.settings.plotStyle == 6
            app.UI.settings.stream = false;
            app.ephys.loaded = false;
            return
        elseif app.UI.settings.plotStyle == 6
            app.ephys.sr = app.data.session.extracellular.sr;
            fileID = app.UI.fid.ephys;
        else % dat file
            if app.UI.fid.ephys == -1
                app.UI.settings.stream = false;
                app.ephys.loaded = false;
                text_center('Failed to load raw data')
                return
            end
            app.ephys.sr = app.data.session.extracellular.sr;
            fileID = app.UI.fid.ephys;
        end

        % Offsets are zero-based samples; the cache contains unscaled samples.
        precision = tracePrecision;
        try
            available = ce.io.binarySampleCount(fileID,app.data.session.extracellular.nChannels,precision);
            app.UI.t_total = available/app.ephys.sr;
            count = min(round(app.UI.samplesToDisplay),available);
            if count == 0
                error('NeuroScope2:EmptyRecording','The recording contains no complete samples.');
            end
            if count ~= app.UI.samplesToDisplay
                app.UI.settings.windowDuration = count/app.ephys.sr;
                initTraces
            end
            if strcmp(app.UI.settings.fileRead,'bof')
                first = min(round(app.UI.t0*app.ephys.sr),available-count);
            else
                first = available-count;
            end
            app.UI.t0 = first/app.ephys.sr;
            if ~isfield(app.ephys,'qualityRevision'), app.ephys.qualityRevision=0; end
            if app.UI.forceNewData
                app.binaryCache = []; app.ephys.qualityRevision=app.ephys.qualityRevision+1;
            end
            [raw,app.binaryCache] = ce.io.readBinaryWindow(fileID,app.data.session.extracellular.nChannels,precision,first,count,app.binaryCache);
            app.ephys.raw = raw*app.UI.settings.leastSignificantBit;
            app.ephys.qualityKey=struct('file',app.binaryCache.file,'token',app.binaryCache.token, ...
                'first',first,'count',count,'channels',size(raw,2),'precision',precision, ...
                'gain',app.UI.settings.leastSignificantBit,'sr',app.ephys.sr,'revision',app.ephys.qualityRevision);
            app.UI.forceNewData = ~strcmp(app.UI.settings.fileRead,'bof');
            app.ephys.loaded = true;
        catch exception
            app.binaryCache = [];
            app.ephys.raw = [];
            app.ephys.traces = [];
            app.UI.settings.stream = false;
            text_center(['Failed to read recording: ',exception.message]);
            return
        end
        app.ephys.nChannels = size(app.ephys.raw,2);
        app.ephys.nSamples = size(app.ephys.raw,1);
        app.UI.t1 = app.UI.t0;

        % Removing DC (substraction of the mean of each channel)
        if app.UI.settings.removeDC
            app.ephys.traces = app.ephys.raw-mean(app.ephys.raw);
        else
            app.ephys.traces = app.ephys.raw;
        end

        % Median filter (substraction of the median at each sample across channels)
        if app.UI.settings.medianFilter
            app.ephys.traces = app.ephys.traces-median(app.ephys.traces,2);
        end

        if app.UI.settings.filterTraces && app.UI.settings.plotStyle == 4
            if app.int_gt_0(app.UI.settings.filter.lowerBand,app.ephys.sr) && ~app.int_gt_0(app.UI.settings.filter.higherBand,app.ephys.sr)
                [b1, a1] = butter(3, app.UI.settings.filter.higherBand/app.ephys.sr*2, 'low');
            elseif app.int_gt_0(app.UI.settings.filter.higherBand,app.ephys.sr) && ~app.int_gt_0(app.UI.settings.filter.lowerBand,app.ephys.sr)
                [b1, a1] = butter(3, app.UI.settings.filter.lowerBand/app.ephys.sr*2, 'high');
            else
                [b1, a1] = butter(3, [app.UI.settings.filter.lowerBand,app.UI.settings.filter.higherBand]/app.ephys.sr*2, 'bandpass');
            end
            app.ephys.traces(:,app.UI.channelOrder) = filtfilt(b1, a1, app.ephys.traces(:,app.UI.channelOrder) * (app.UI.settings.scalingFactor)/1000000);
        elseif app.UI.settings.filterTraces
            if ~isempty(app.UI.settings.filter.higherBand) && app.UI.settings.filter.higherBand < 50 && app.ephys.sr>app.UI.settings.filter.higherBand*100
                % Downsampling to improve filter response at low filter ranges
                n_downsampled = 20;
                sr_downsampled = app.ephys.sr/n_downsampled;
                data_downsampled = downsample(app.ephys.traces(:,app.UI.channelOrder) * (app.UI.settings.scalingFactor)/1000000,n_downsampled);

                if app.int_gt_0(app.UI.settings.filter.lowerBand,app.ephys.sr) && ~app.int_gt_0(app.UI.settings.filter.higherBand,app.ephys.sr)
                    [b1, a1] = butter(3, app.UI.settings.filter.higherBand/sr_downsampled*2, 'low');
                elseif app.int_gt_0(app.UI.settings.filter.higherBand,app.ephys.sr) && ~app.int_gt_0(app.UI.settings.filter.lowerBand,app.ephys.sr)
                    [b1, a1] = butter(3, app.UI.settings.filter.lowerBand/sr_downsampled*2, 'high');
                else
                    [b1, a1] = butter(3, [app.UI.settings.filter.lowerBand,app.UI.settings.filter.higherBand]/sr_downsampled*2, 'bandpass');
                end
                data_downsampled = filtfilt(b1, a1, data_downsampled);
                app.ephys.traces(:,app.UI.channelOrder) = interp1((1:size(data_downsampled,1))/size(data_downsampled,1),data_downsampled,(1:app.ephys.nSamples)/app.ephys.nSamples,'spline');
            else
                app.ephys.traces(:,app.UI.channelOrder) = filtfilt(app.UI.settings.filter.b1,app.UI.settings.filter.a1, app.ephys.traces(:,app.UI.channelOrder) * (app.UI.settings.scalingFactor)/1000000);
            end
        else
            app.ephys.traces(:,app.UI.channelOrder) = app.ephys.traces(:,app.UI.channelOrder) * (app.UI.settings.scalingFactor)/1000000;
        end

        if app.UI.settings.plotEnergy
            for i = app.UI.channelOrder
                app.ephys.traces(:,i) = 2*smooth(abs(app.ephys.traces(:,i)),round(app.UI.settings.energyWindow*app.ephys.sr),'moving');
            end
        end

    end

    function plot_ephys
        if ~app.ephys.loaded, return; end
        % Loading and plotting ephys data
        % There are five plot styles, for optimized plotting performance
        % 1. Downsampled: Shows every 16th sample of the raw data (no filter or averaging)
        % 2. Range: Shows a sample count optimized for the screen resolution. For each sample the max and the min is plotted of data in the corresponding temporal range
        % 3. Raw: Raw data at full sampling rate
        % 4. LFP: .LFP file, typically the raw data has been downpass filtered and downsampled to 1250Hz before this. All samples are shown.
        % 5. Image: Raw data displayed with the imagesc function
        % Only data thas is not currently displayed will be loaded.

        if app.UI.fid.ephys == -1 && app.UI.settings.plotStyle ~= 4
            return
        end

        if app.UI.settings.greyScaleTraces < 5
            colors = app.UI.colors/app.UI.settings.greyScaleTraces;
        elseif app.UI.settings.greyScaleTraces >=5
            colors = ones(size(app.UI.colors))/(app.UI.settings.greyScaleTraces-4);
            colors(1:2:end,:) = colors(1:2:end,:)-0.08*(9-app.UI.settings.greyScaleTraces);
        end

        % CSD Background plot
        if app.UI.settings.CSD.show && numel(app.UI.channelOrder)>1
            plotCSD
        end

        if app.UI.settings.colorByChannels == 1
            electrodeGroupsToPlot = app.UI.settings.electrodeGroupsToPlot;
            channelsList = app.UI.channels;
            colorsList = colors;

        elseif app.UI.settings.colorByChannels == 2
            channelsList2 = app.UI.channelOrder;
            channelsList = {};
            temp = rem(0:numel(channelsList2)-1,app.UI.settings.nColorGroups)+1;
            for i = 1:max(temp)
                channelsList{i} = channelsList2(find(temp==i));
            end
            colors = eval([app.UI.settings.colormap,'(',num2str(numel(channelsList)),')']);
            electrodeGroupsToPlot = 1:max(temp);

            if app.UI.settings.greyScaleTraces < 5
                colors = colors/app.UI.settings.greyScaleTraces;
            elseif app.UI.settings.greyScaleTraces >=5
                colors = ones(size(colors))/(app.UI.settings.greyScaleTraces-4);
                colors(1:2:end,:) = colors(1:2:end,:)-0.08*(9-app.UI.settings.greyScaleTraces);
            end
            colorsList = colors;
        elseif app.UI.settings.colorByChannels == 3
            channelsList2 = app.UI.channelOrder;
            channelsList = {};
            nElectrodes = ceil(numel(channelsList2)/app.UI.settings.nColorGroups);
            electrodeGroupsToPlot = 1:nElectrodes;
            for i = 1:nElectrodes
                channelsList{i} = channelsList2((i-1)*app.UI.settings.nColorGroups+1:min(i*app.UI.settings.nColorGroups,numel(channelsList2)));
            end
            colors = eval([app.UI.settings.colormap,'(',num2str(nElectrodes),')']);

            if app.UI.settings.greyScaleTraces < 5
                colors = colors/app.UI.settings.greyScaleTraces;
            elseif app.UI.settings.greyScaleTraces >=5
                colors = ones(size(colors))/(app.UI.settings.greyScaleTraces-4);
                colors(1:2:end,:) = colors(1:2:end,:)-0.08*(9-app.UI.settings.greyScaleTraces);
            end
            colorsList = colors;
        end

        if app.UI.settings.plotStyle == 1
            % Low sampled values (Faster plotting)
            for iShanks = electrodeGroupsToPlot
                channels = channelsList{iShanks};
                if ~isempty(channels)
                    timeLine = ([1:app.UI.nDispSamples]'/app.UI.nDispSamples*app.UI.settings.windowDuration/app.UI.settings.columns)*ones(1,length(channels))+app.UI.settings.channels_relative_offset(channels);
                    line(app.UI.plot_axis1,timeLine,app.ephys.traces(app.UI.dispSamples,channels)-app.UI.channelOffset(channels),'color',colorsList(iShanks,:), 'HitTest','off','LineWidth',app.UI.settings.linewidth);
                end
            end
        elseif app.UI.settings.plotStyle == 2 && (size(app.ephys.traces,1) > app.UI.settings.plotStyleDynamicThreshold || ~app.UI.settings.plotStyleDynamicRange) % Range values per sample (ala Neuroscope1)
            % Range data (low sampled values with min and max per interval)
            excess_samples = rem(size(app.ephys.traces,1),ceil(app.UI.settings.plotStyleRangeSamples*app.UI.settings.windowDuration));
            ephys_traces3 = app.ephys.traces(1:end-excess_samples,:);
            ephys_traces2 = reshape(ephys_traces3,ceil(app.UI.settings.plotStyleRangeSamples*app.UI.settings.windowDuration),[]);
            app.ephys.traces_min = reshape(min(ephys_traces2),[],size(app.ephys.traces,2));
            app.ephys.traces_max = reshape(max(ephys_traces2),[],size(app.ephys.traces,2));

            for iShanks = electrodeGroupsToPlot
                tist = [];
                timeLine = [];
                channels = channelsList{iShanks};
%                 [~,ia,~] = intersect(UI.channelOrder,channels,'stable');
                tist(1,:,:) = app.ephys.traces_min(:,channels)-app.UI.channelOffset(channels);
                tist(2,:,:) = app.ephys.traces_max(:,channels)-app.UI.channelOffset(channels);
                tist(:,end+1,:) = nan;
                timeLine1 = repmat([1:size(app.ephys.traces_min,1)]/size(app.ephys.traces_min,1)*app.UI.settings.windowDuration/app.UI.settings.columns,numel(channels),1)'+app.UI.settings.channels_relative_offset(channels);
                timeLine(1,:,:) = timeLine1;
                timeLine(2,:,:) = timeLine1;
                timeLine(:,end+1,:) = timeLine(:,end,:);
                line(app.UI.plot_axis1,timeLine(:),tist(:),'color',colorsList(iShanks,:),'LineStyle','-', 'HitTest','off','LineWidth',app.UI.settings.linewidth);
            end

        elseif app.UI.settings.plotStyle == 5
            % Image representation
            timeLine = [1:size(app.ephys.traces,1)]/size(app.ephys.traces,1)*app.UI.settings.windowDuration;

            if app.UI.settings.plotTracesInColumns

                for iShanks = electrodeGroupsToPlot
                    channels = channelsList{iShanks};
                    if ~isempty(channels)
                        multiplier = -app.UI.channelOffset(channels);
                        timeLine1 = timeLine/app.UI.settings.columns+app.UI.settings.channels_relative_offset(channels(1));
                        imagesc(app.UI.plot_axis1,timeLine1,multiplier,app.ephys.traces(:,channels)', 'HitTest','off')
                    end
                end
            else
                multiplier = [size(app.ephys.traces,1)-1:-1:0]/(size(app.ephys.traces,1)-1)*diff(app.UI.dataRange.ephys)+app.UI.dataRange.ephys(1);
                imagesc(app.UI.plot_axis1,timeLine,multiplier,app.ephys.traces(:,app.UI.channelOrder)', 'HitTest','off')
            end

        elseif app.UI.settings.plotStyle == 6
            % No traces

        else % UI.settings.plotStyle == [3,4]
            % Raw data
            timeLine = [1:size(app.ephys.traces,1)]'/size(app.ephys.traces,1)*app.UI.settings.windowDuration/app.UI.settings.columns;
            n_pieces = ceil(size(app.ephys.traces,1)/app.UI.settings.plotStyleDynamicThreshold);
            for iShanks = electrodeGroupsToPlot
                channels = channelsList{iShanks};
                if ~isempty(channels)
                    timeLine1 = timeLine*ones(1,length(channels))+app.UI.settings.channels_relative_offset(channels);
                    for i = 1:n_pieces
                        max_pieces = min(i*app.UI.settings.plotStyleDynamicThreshold,size(app.ephys.traces,1));
                        piece = [(i-1)*app.UI.settings.plotStyleDynamicThreshold+1:max_pieces];
                        line(app.UI.plot_axis1,timeLine1(piece),app.ephys.traces(piece,channels)-app.UI.channelOffset(channels),'color',colorsList(iShanks,:),'LineStyle','-', 'HitTest','off','LineWidth',app.UI.settings.linewidth)
                    end
                end
            end
        end

        if ~isempty(app.UI.settings.channelTags.highlight)
            for i = 1:numel(app.UI.settings.channelTags.highlight)
                channels = app.data.session.channelTags.(app.UI.channelTags{app.UI.settings.channelTags.highlight(i)}).channels;
                if ~isempty(channels)
                    channels = app.UI.channelMap(channels); channels(channels==0) = [];
                    if ~isempty(channels) && any(ismember(channels,app.UI.channelOrder))
                        highlightTraces(channels,app.UI.colors_tags(app.UI.settings.channelTags.highlight(i),:));
                    end
                end
            end
        end

        if app.UI.settings.stickySelection && ~isempty(app.UI.selectedChannels)
            for i = 1:length(app.UI.selectedChannels)
                if ismember(app.UI.selectedChannels(i), app.UI.channelOrder)
                    highlightTraces(app.UI.selectedChannels(i),app.UI.selectedChannelsColors(i,:));
                end
            end
        end

        % Detecting and plotting spikes
        if app.UI.settings.detectSpikes && ~isempty(app.UI.channelOrder)
            [app.UI.settings.filter.b2, app.UI.settings.filter.a2] = butter(3, 500/(app.ephys.sr/2), 'high');
            if app.UI.settings.removeDC
                app.ephys.filt = app.ephys.raw-mean(app.ephys.raw);
            else
                app.ephys.filt = app.ephys.raw;
            end
            app.ephys.filt(:,app.UI.channelOrder) = filtfilt(app.UI.settings.filter.b2, app.UI.settings.filter.a2, app.ephys.filt(:,app.UI.channelOrder));

            app.raster = [];
            app.raster.idx = [];
            app.raster.x = [];
            app.raster.times = [];
            app.raster.y = [];
            app.raster.channel = [];

            for i = 1:numel(app.UI.channelOrder)
                if app.UI.settings.spikesDetectionPolarity
                    idx = find(diff(app.ephys.filt(:,app.UI.channelOrder(i)) < -abs(app.UI.settings.spikesDetectionThreshold))==1 | diff(app.ephys.filt(:,app.UI.channelOrder(i)) > abs(app.UI.settings.spikesDetectionThreshold))==1)+1;
                elseif app.UI.settings.spikesDetectionThreshold>0
                    idx = find(diff(app.ephys.filt(:,app.UI.channelOrder(i)) > app.UI.settings.spikesDetectionThreshold)==1)+1;
                else
                    idx = find(diff(app.ephys.filt(:,app.UI.channelOrder(i)) < app.UI.settings.spikesDetectionThreshold)==1)+1;
                end

                if ~isempty(idx)
                    app.raster.times = [app.raster.times;idx/app.ephys.sr];
                    app.raster.idx = [app.raster.idx;idx];
%                     raster.x = [raster.x;idx/ephys.sr/UI.settings.columns+UI.settings.channels_relative_offset(raster.channel)'];
                    app.raster.channel = [app.raster.channel;app.UI.channelOrder(i)*ones(size(idx))];
                    if app.UI.settings.detectedSpikesBelowTrace
                        app.raster.x = [app.raster.x;idx/app.ephys.sr];
                        raster_y = diff(app.UI.dataRange.detectedSpikes)*(-app.UI.channelScaling(idx,app.UI.channelOrder(i)))+app.UI.dataRange.detectedSpikes(1)+0.004;
                        app.raster.y = [app.raster.y;raster_y];
                    elseif any(app.UI.settings.plotStyle == [5,6])
                        app.raster.x = [app.raster.x;idx/app.ephys.sr/app.UI.settings.columns+app.UI.settings.channels_relative_offset(app.UI.channelOrder(i)*ones(size(idx)))'];
                        app.raster.y = [app.raster.y;-app.UI.channelScaling(idx,app.UI.channelOrder(i))];
                    else
                        app.raster.x = [app.raster.x;idx/app.ephys.sr/app.UI.settings.columns+app.UI.settings.channels_relative_offset(app.UI.channelOrder(i)*ones(size(idx)))'];
                        app.raster.y = [app.raster.y;app.ephys.traces(idx,app.UI.channelOrder(i))-app.UI.channelScaling(idx,app.UI.channelOrder(i))];
                    end
                end
            end

            % Removing artifacts (spike events detected on more than a quater the channels within 1 ms bins (min 20 channels))
%             [~,idxu,idxc] = unique(raster.idx); % Unique values
            [count, ~, idxcount] = histcounts(app.raster.x*1000,[0:app.UI.settings.windowDuration*1000]); % count unique values
            idx2remove = count(idxcount)>max([20,numel(app.UI.channelOrder)/4]); % Finding timepoints to remove
            app.raster.idx(idx2remove) = [];
            app.raster.x(idx2remove) = [];
            app.raster.y(idx2remove) = [];
            app.raster.channel(idx2remove) = [];
            app.raster.times(idx2remove) = [];

            % Showing waveforms of detected spikes
            if app.UI.settings.showDetectedSpikeWaveforms
                if app.UI.settings.colorDetectedSpikesByWidth
                    app.raster = plotSpikeWaveforms(app.raster,app.UI.settings.primaryColor,5);
                else
                    plotSpikeWaveforms(app.raster,app.UI.settings.primaryColor,2);
                end
            end

            % Showing waveforms of detected spikes
            if app.UI.settings.showDetectedSpikesPopulationRate
                if app.UI.settings.showPopulationRate
                    clr1 = app.UI.settings.primaryColor*0.6;
                else
                    clr1 = app.UI.settings.primaryColor;
                end
                if app.UI.settings.colorDetectedSpikesByWidth
                    plotPopulationRate(app.raster,clr1,5);
                else
                    plotPopulationRate(app.raster,clr1,2);
                end
                addLegend('Population rate of detected spikes',clr1)
            end

            if app.UI.settings.showSpikes && ~app.UI.settings.detectedSpikesBelowTrace
                markerType = 'o';
            else
                markerType = app.UI.settings.rasterMarker;
            end

            % Plotting spike rasters
            if app.UI.settings.showDetectedSpikeWaveforms && app.UI.settings.colorDetectedSpikesByWidth
                app.raster.spike_identity;
                unique_electrodeGroups = unique(app.raster.spike_identity);
                spike_identity_colormap = [0.2 0.2 1; 1 0.2 0.2];
                for i = 1:numel(unique_electrodeGroups)
                    idx_uids = app.raster.spike_identity == i;
                    line(app.UI.plot_axis1,app.raster.x(idx_uids), app.raster.y(idx_uids),'Marker',markerType,'LineStyle','none','color',spike_identity_colormap(unique_electrodeGroups(i),:), 'HitTest','off','linewidth',app.UI.settings.spikeRasterLinewidth);
                end
            else
                line(app.UI.plot_axis1,app.raster.x, app.raster.y,'Marker',markerType,'LineStyle','none','color',app.UI.settings.primaryColor, 'HitTest','off','linewidth',app.UI.settings.spikeRasterLinewidth);
            end

        end

        % Detecting and plotting events
        if app.UI.settings.detectEvents && ~isempty(app.UI.channelOrder)
            app.raster = [];
            app.raster.x = [];
            app.raster.y = [];
%             for i = 1:size(ephys.traces,2)
            for i = 1:numel(app.UI.channelOrder)
                if app.UI.settings.eventThreshold>0
                    idx = find(diff(app.ephys.traces(:,app.UI.channelOrder(i))/(app.UI.settings.scalingFactor/1000000) > app.UI.settings.eventThreshold)==1);
                else
                    idx = find(diff(app.ephys.traces(:,app.UI.channelOrder(i))/(app.UI.settings.scalingFactor/1000000) < app.UI.settings.eventThreshold)==1);
                end
                if ~isempty(idx)
%                     raster.x = [raster.x;idx];

                    if app.UI.settings.detectedEventsBelowTrace
                        app.raster.x = [app.raster.x;idx/app.ephys.sr];
                        raster_y = diff(app.UI.dataRange.detectedEvents)*(-app.UI.channelScaling(idx,app.UI.channelOrder(i)))+app.UI.dataRange.detectedEvents(1)+0.004;
                        app.raster.y = [app.raster.y;raster_y];
                    elseif any(app.UI.settings.plotStyle == [5,6])
                        app.raster.x = [app.raster.x;idx/app.ephys.sr];
                        app.raster.y = [app.raster.y;-app.UI.channelScaling(idx,app.UI.channelOrder(i))];
                    else
                        app.raster.x = [app.raster.x;idx/app.ephys.sr/app.UI.settings.columns+app.UI.settings.channels_relative_offset(app.UI.channelOrder(i)*ones(size(idx)))'];
                        app.raster.y = [app.raster.y;app.ephys.traces(idx,app.UI.channelOrder(i))-app.UI.channelScaling(idx,app.UI.channelOrder(i))];
                    end
                end
            end

            line(app.UI.plot_axis1,app.raster.x, app.raster.y,'Marker',app.UI.settings.rasterMarker,'LineStyle','none','color','m', 'HitTest','off');
        end

        % Plotting channel numbers
        if app.UI.settings.showChannelNumbers
            text(app.UI.plot_axis1,zeros(1,numel(app.UI.channelOrder))+app.UI.settings.channels_relative_offset(app.UI.channelOrder),-app.UI.channelOffset(app.UI.channelOrder),strcat(cellstr(num2str(app.UI.channelOrder')),{' '}),'color',app.UI.settings.primaryColor,'VerticalAlignment', 'middle','HorizontalAlignment','right','HitTest','off')
        end

        % Plotting scale bar
        if app.UI.settings.showScalebar
            plot(app.UI.plot_axis1,[0.005,0.005],[0.93,0.98],'-','linewidth',3,'color',app.UI.settings.primaryColor)
            text(app.UI.plot_axis1,0.005,0.955,['  ',num2str(0.05/(app.UI.settings.scalingFactor)*1000,3),' mV'],'FontWeight', 'Bold','VerticalAlignment', 'middle','HorizontalAlignment','left','color',app.UI.settings.primaryColor)
        end

        % Plotting timescale bar
        if app.UI.settings.showTimeScalebar
            plot(app.UI.plot_axis1,[0.94,0.99]*app.UI.settings.windowDuration,[0.01,0.01],'-','linewidth',3,'color',app.UI.settings.primaryColor)
            if app.UI.settings.windowDuration < 20
                text(app.UI.plot_axis1,0.965*app.UI.settings.windowDuration,0.011,['  ',num2str(0.05*(app.UI.settings.windowDuration)*1000,3),' msec'],'FontWeight', 'Bold','VerticalAlignment', 'bottom','HorizontalAlignment','center','color',app.UI.settings.primaryColor)
            else
                text(app.UI.plot_axis1,0.965*app.UI.settings.windowDuration,0.011,['  ',num2str(0.05*(app.UI.settings.windowDuration),3),' sec'],'FontWeight', 'Bold','VerticalAlignment', 'bottom','HorizontalAlignment','center','color',app.UI.settings.primaryColor)
            end
        end
        app.ephys.plotted = true;
    end

    function [values,count] = readAuxiliary(signal,channels,sr,precision)
        values = []; count = 0;
        try
            fid = app.UI.fid.timeSeries.(signal);
            available = ce.io.binarySampleCount(fid,channels,precision);
            requested = round(app.UI.settings.windowDuration*sr);
            first = round(app.UI.t0*sr);
            if ~strcmp(app.UI.settings.fileRead,'bof'), first = max(0,available-requested); end
            count = max(0,min(requested,available-first));
            if count == 0, return; end
            values = ce.io.readBinaryWindow(fid,channels,precision,first,count);
        catch exception
            count = 0;
            text_center(['Failed to read ',signal,': ',exception.message]);
        end
    end

    function plotAnalog(signal)
        sr = app.data.session.timeSeries.(signal).sr;
        precision = app.data.session.timeSeries.(signal).precision;
        [traces_analog,nDispSamples] = readAuxiliary(signal,app.data.session.timeSeries.(signal).nChannels,sr,precision);
        if nDispSamples == 0, return; end
        if app.UI.settings.showTimeseriesBelowTrace
            line(app.UI.plot_axis1,(1:nDispSamples)/sr,traces_analog./2^16*diff(app.UI.dataRange.intan)+app.UI.dataRange.intan(1), 'HitTest','off','Marker','none','LineStyle','-','linewidth',1);
        else
            line(app.UI.plot_axis1,(1:nDispSamples)/sr,traces_analog./2^16, 'HitTest','off','Marker','none','LineStyle','-','linewidth',1.5);
        end
        addLegend(['Analog timeseries: ' signal])
        for i = 1:app.data.session.timeSeries.(signal).nChannels
            addLegend(strrep(app.UI.settings.traceLabels.(signal){i}, '_', ' '),app.UI.colorLine(i,:));
        end
    end

    function plotDigital(signal)
        sr = app.data.session.timeSeries.(signal).sr;
        precision = app.data.session.timeSeries.(signal).precision;
        [traces_digital,nDispSamples] = readAuxiliary(signal,1,sr,precision);
        if nDispSamples == 0, return; end
        traces_digital2 = [];
        for i = 1:app.data.session.timeSeries.(signal).nChannels
            traces_digital2(:,i) = bitget(traces_digital,i)+i*0.001;
        end
        if app.UI.settings.showTimeseriesBelowTrace
            line(app.UI.plot_axis1,(1:nDispSamples)/sr,0.98*traces_digital2*diff(app.UI.dataRange.intan)+app.UI.dataRange.intan(1)+0.004, 'HitTest','off','Marker','none','LineStyle','-');
        else
            line(app.UI.plot_axis1,(1:nDispSamples)/sr,0.98*traces_digital2+0.005, 'HitTest','off','Marker','none','LineStyle','-');
        end
        addLegend(['Digital timeseries: ' signal])
        for i = 1:app.data.session.timeSeries.(signal).nChannels
            addLegend(app.UI.settings.traceLabels.(signal){i},app.UI.colorLine(i,:)*0.8);
        end
    end

    function openChannelQuality(~,~)
        if isempty(app.UI.qualityView) || ~isvalid(app.UI.qualityView)
            app.UI.qualityView=ce.ui.neuroscope.ChannelQualityView(app.UI.fig,@selectQualityChannel,app.UI.settings.fontsize);
        end
        updateChannelQuality;
        app.UI.qualityView.show();
    end

    function updateChannelQuality
        if isempty(app.UI.qualityView) || ~isvalid(app.UI.qualityView), return; end
        if ~app.ephys.loaded || isempty(app.ephys.raw)
            app.UI.qualityView.clear('No loaded signal window.'); return
        end
        coordinates=struct;
        if isfield(app.data.session.extracellular,'chanCoords'), coordinates=app.data.session.extracellular.chanCoords; end
        source='Raw'; if app.UI.settings.plotStyle==4, source='LFP'; end
        info=sprintf('%s | %s | %.6g - %.6g s | %d samples/channel at %g Hz\nUnfiltered uV; RMS includes DC. NaN/Inf excluded from amplitude, counted as missing. Channels are 1-based.', ...
            app.data.session.general.name,source,app.UI.t0,app.UI.t0+size(app.ephys.raw,1)/app.ephys.sr,size(app.ephys.raw,1),app.ephys.sr);
        visible=[];
        if app.ephys.plotted && app.UI.settings.plotStyle~=6, visible=app.UI.channelOrder; end
        app.UI.qualityView.refresh(app.ephys.raw,app.ephys.qualityKey,info,coordinates,visible);
        selectQualityChannel(app.UI.channelSelection);
    end

    function selectQualityChannel(channel)
        app.UI.channelSelection=channel;
        if ~isempty(app.UI.qualityView) && isvalid(app.UI.qualityView), app.UI.qualityView.selectChannel(channel,false); end
        if ~isempty(app.UI.activityInset) && isvalid(app.UI.activityInset), app.UI.activityInset.selectChannel(channel,false); end
        state='off'; label='Click a site to select a channel';
        if ~isempty(channel), state='on'; label=sprintf('Selected physical channel: %d',channel); end
        set([app.UI.qualityControls.theta app.UI.qualityControls.spectrogram],'Enable',state);
        app.UI.qualityControls.selected.String=label;
        if isgraphics(app.UI.fig), app.UI.fig.CurrentAxes=app.UI.plot_axis1; end
        if ~isempty(app.UI.rmsInset) && isvalid(app.UI.rmsInset), app.UI.rmsInset.selectChannel(channel,false); end
        if ~isempty(app.UI.spikeCountInset) && isvalid(app.UI.spikeCountInset), app.UI.spikeCountInset.selectChannel(channel,false); end
        delete(findall(app.UI.plot_axis1,'Tag','ceChannelQualityHighlight'));
        if isempty(channel) || ~app.ephys.loaded || ~app.ephys.plotted || app.UI.settings.plotStyle==6 || ~ismember(channel,app.UI.channelOrder), return; end
        previous=app.UI.plot_axis1.Children;
        if app.UI.settings.plotStyle==5
            x=app.UI.settings.channels_relative_offset(channel)+[0 app.UI.settings.windowDuration/app.UI.settings.columns];
            line(app.UI.plot_axis1,x,-app.UI.channelOffset(channel)*[1 1],'Color',[1 .55 .05],'LineWidth',2,'HitTest','off');
        else
            highlightTraces(channel,[1 .55 .05]);
        end
        created=setdiff(app.UI.plot_axis1.Children,previous);
        set(created,'Tag','ceChannelQualityHighlight');
    end

    function changeChannelInset(~,~)
        if app.UI.qualityControls.showInset.Value
            app.UI.settings.plotRMSnoiseInset=false; app.UI.panel.RMSnoiseInset.showRMSnoiseInset.Value=0;
            if ~isempty(app.UI.rmsInset) && isvalid(app.UI.rmsInset), app.UI.rmsInset.hide(); end
        end
        updateChannelInset;
        uiresume(app.UI.fig);
    end

    function changeInsetPalette(~,~)
        if ~isempty(app.UI.activityInset) && isvalid(app.UI.activityInset)
            app.UI.activityInset.setPalette(app.UI.qualityControls.palette.Value);
        end
        % No data reload, measurement refresh or main trace redraw is needed.
        app.UI.fig.CurrentAxes=app.UI.plot_axis1;
    end

    function updateChannelInset
        if ~app.UI.qualityControls.showInset.Value
            if ~isempty(app.UI.activityInset) && isvalid(app.UI.activityInset), app.UI.activityInset.hide(); end
            return
        end
        if isempty(app.UI.activityInset) || ~isvalid(app.UI.activityInset)
            app.UI.activityInset=ce.ui.neuroscope.ChannelActivityInset(app.UI.fig,app.UI.plot_axis1,@selectQualityChannel);
            app.UI.activityInset.setPalette(app.UI.qualityControls.palette.Value);
        end
        if ~app.ephys.loaded || isempty(app.ephys.raw), app.UI.activityInset.clear(); return; end
        coordinates=struct;
        if isfield(app.data.session.extracellular,'chanCoords'), coordinates=app.data.session.extracellular.chanCoords; end
        source='Raw'; if app.UI.settings.plotStyle==4, source='LFP'; end
        description=sprintf('%s | %.4g-%.4g s | %g Hz',source,app.UI.t0,app.UI.t0+size(app.ephys.raw,1)/app.ephys.sr,app.ephys.sr);
        visible=[]; if app.ephys.plotted && app.UI.settings.plotStyle~=6, visible=app.UI.channelOrder; end
        polarity='negative';
        if app.UI.settings.spikesDetectionPolarity, polarity='both';
        elseif app.UI.settings.spikesDetectionThreshold>0, polarity='positive'; end
        try
            app.UI.activityInset.refresh(app.ephys.raw,app.ephys.qualityKey,app.ephys.sr,app.UI.qualityControls.metric.Value, ...
                abs(app.UI.settings.spikesDetectionThreshold),coordinates,visible,logical(app.UI.qualityControls.lockScale.Value),description,polarity);
        catch exception
            app.UI.activityInset.clear(); app.UI.qualityControls.selected.String=['Map unavailable: ',exception.message];
            app.UI.qualityControls.selected.TooltipString=exception.message;
            app.UI.fig.CurrentAxes=app.UI.plot_axis1; return
        end
        app.UI.qualityControls.selected.TooltipString=sprintf('%s\n%s\n%s',description,app.UI.activityInset.Result.message,app.UI.activityInset.Panel.UserData.layout);
        selectQualityChannel(app.UI.channelSelection);
        app.UI.fig.CurrentAxes=app.UI.plot_axis1;
    end

    function useActivityChannel(kind)
        if isempty(app.UI.channelSelection), return; end
        if strcmp(kind,'theta')
            app.UI.panel.instantaneousMetrics.channel.String=num2str(app.UI.channelSelection);
            app.UI.panel.instantaneousMetrics.lowerBand.String='4'; app.UI.panel.instantaneousMetrics.higherBand.String='12';
            app.UI.panel.instantaneousMetrics.showPower.Value=1;
            app.UI.panel.instantaneousMetrics.showPower.Callback([],[]);
        else
            app.UI.panel.spectrogram.spectrogramChannel.String=num2str(app.UI.channelSelection);
            app.UI.panel.spectrogram.showSpectrogram.Value=1;
            app.UI.panel.spectrogram.showSpectrogram.Callback([],[]);
        end
    end

    function highlightTraces(channels,colorIn)
        % Highlight ephys channel(s)
        if ~isempty(colorIn)
            colorLine = colorIn;
        else
            app.UI.iLine = mod(app.UI.iLine,7)+1;
            colorLine = app.UI.colorLine(app.UI.iLine,:);
        end

        if ~isempty(app.UI.channelOrder)
            if app.UI.settings.plotStyle == 1
                timeLine=(1:app.UI.nDispSamples)'/app.UI.nDispSamples*app.UI.settings.windowDuration/app.UI.settings.columns;
                timeLine=timeLine*ones(1,numel(channels))+app.UI.settings.channels_relative_offset(channels);
                line(app.UI.plot_axis1,timeLine,app.ephys.traces(app.UI.dispSamples,channels)-app.UI.channelOffset(channels), 'HitTest','off','linewidth',1.2,'color',colorLine);
            elseif app.UI.settings.plotStyle == 2 && (size(app.ephys.traces,1) > app.UI.settings.plotStyleDynamicThreshold || ~app.UI.settings.plotStyleDynamicRange)
                tist = [];
                timeLine = [];
                tist(1,:,:) = app.ephys.traces_min(:,channels)-app.UI.channelOffset(channels);
                tist(2,:,:) = app.ephys.traces_max(:,channels)-app.UI.channelOffset(channels);
                tist(:,end+1,:) = nan;
%                 timeLine1 = repmat([1:size(ephys.traces_min,1)]/size(ephys.traces_min,1)*UI.settings.windowDuration,numel(channels),1)';
                timeLine1 = repmat([1:size(app.ephys.traces_min,1)]/size(app.ephys.traces_min,1)*app.UI.settings.windowDuration/app.UI.settings.columns,numel(channels),1)'+app.UI.settings.channels_relative_offset(channels);
                timeLine(1,:,:) = timeLine1;
                timeLine(2,:,:) = timeLine1;
                timeLine(:,end+1,:) = timeLine(:,end,:);
                line(app.UI.plot_axis1,timeLine(:)',tist(:)','LineStyle','-', 'HitTest','off','linewidth',1.2,'color',colorLine);
            else
                timeLine = [1:size(app.ephys.traces,1)]'/size(app.ephys.traces,1)*app.UI.settings.windowDuration/app.UI.settings.columns;
                timeLine1 = timeLine*ones(1,length(channels))+app.UI.settings.channels_relative_offset(channels);
                line(app.UI.plot_axis1,timeLine1,app.ephys.traces(:,channels)-app.UI.channelOffset(channels),'LineStyle','-', 'HitTest','off','linewidth',1.2,'color',colorLine);
            end
        end
    end

    function plotBehavior(t1,t2,colorIn)
        % Plots behavior
        idx = find((app.data.behavior.(app.UI.settings.behaviorData).timestamps > t1 & app.data.behavior.(app.UI.settings.behaviorData).timestamps < t2));
        if ~isempty(idx)
            % PLots behavior data on top of the ephys
            if app.UI.settings.plotBehaviorLinearized & isfield(app.data.behavior.(app.UI.settings.behaviorData).position,'linearized')
                if app.UI.settings.showBehaviorBelowTrace
                    line(app.data.behavior.(app.UI.settings.behaviorData).timestamps(idx)-t1,app.data.behavior.(app.UI.settings.behaviorData).position.linearized(idx)/app.data.behavior.(app.UI.settings.behaviorData).limits.linearized(2)*diff(app.UI.dataRange.behavior)+app.UI.dataRange.behavior(1), 'Color', colorIn, 'HitTest','off','Marker','.','LineStyle','-','linewidth',2)
                else
                    line(app.data.behavior.(app.UI.settings.behaviorData).timestamps(idx)-t1,app.data.behavior.(app.UI.settings.behaviorData).position.linearized(idx)/app.data.behavior.(app.UI.settings.behaviorData).limits.linearized(2), 'Color', colorIn, 'HitTest','off','Marker','.','LineStyle','-','linewidth',2)
                end
            else
                % Shows behavior data in a small inset plot in the lower right corner
                p1 = patch([5*(t2-t1)/6,(t2-t1),(t2-t1),5*(t2-t1)/6]-0.01,[0 0 0.25 0.25]+0.01+app.UI.ephys_offset,'k','HitTest','off','EdgeColor',[0.5 0.5 0.5]);
                alpha(p1,0.4);
                line((app.data.behavior.(app.UI.settings.behaviorData).position.x(idx)-app.data.behavior.(app.UI.settings.behaviorData).limits.x(1))/diff(app.data.behavior.(app.UI.settings.behaviorData).limits.x)*(t2-t1)/6+5*(t2-t1)/6-0.01,(app.data.behavior.(app.UI.settings.behaviorData).position.y(idx)-app.data.behavior.(app.UI.settings.behaviorData).limits.y(1))/diff(app.data.behavior.(app.UI.settings.behaviorData).limits.y)*0.25+0.01+app.UI.ephys_offset, 'Color', colorIn, 'HitTest','off','Marker','none','LineStyle','-','linewidth',2)
                idx2 = [idx(1),idx(round(end/4)),idx(round(end/2)),idx(round(3*end/4))];
                line((app.data.behavior.(app.UI.settings.behaviorData).position.x(idx2)-app.data.behavior.(app.UI.settings.behaviorData).limits.x(1))/diff(app.data.behavior.(app.UI.settings.behaviorData).limits.x)*(t2-t1)/6+5*(t2-t1)/6-0.01,(app.data.behavior.(app.UI.settings.behaviorData).position.y(idx2)-app.data.behavior.(app.UI.settings.behaviorData).limits.y(1))/diff(app.data.behavior.(app.UI.settings.behaviorData).limits.y)*0.25+0.01+app.UI.ephys_offset, 'Color', [0.9,0.5,0.9], 'HitTest','off','Marker','o','LineStyle','none','linewidth',0.5,'MarkerFaceColor',[0.9,0.5,0.9],'MarkerEdgeColor',[0.9,0.5,0.9]);
                line((app.data.behavior.(app.UI.settings.behaviorData).position.x(idx(end))-app.data.behavior.(app.UI.settings.behaviorData).limits.x(1))/diff(app.data.behavior.(app.UI.settings.behaviorData).limits.x)*(t2-t1)/6+5*(t2-t1)/6-0.01,(app.data.behavior.(app.UI.settings.behaviorData).position.y(idx(end))-app.data.behavior.(app.UI.settings.behaviorData).limits.y(1))/diff(app.data.behavior.(app.UI.settings.behaviorData).limits.y)*0.25+0.01+app.UI.ephys_offset, 'Color', [1,0.7,1], 'HitTest','off','Marker','s','LineStyle','none','linewidth',0.5,'MarkerFaceColor',[1,0.7,1],'MarkerEdgeColor',[1,0.7,1]);

                % Showing spikes in the 2D behavior plot
                if app.UI.settings.showSpikes && ~isempty(app.spikes_raster)
                    if app.UI.settings.spikesGroupColors == 4
                        % UI.params.sortingMetric = 'putativeCellType';
                        putativeCellTypes = unique(app.data.cell_metrics.(app.UI.params.groupMetric));
%                         UI.colors_metrics = hsv(numel(putativeCellTypes));
                        app.UI.colors_metrics = eval([app.UI.settings.spikesColormap,'(',num2str(numel(putativeCellTypes)),')']);
                        k = 1;
                        for i = 1:numel(putativeCellTypes)
                            idx2 = app.UI.metricToSpike(ismember(app.data.cell_metrics.(app.UI.params.groupMetric),putativeCellTypes{i}));
                            idx3 = ismember(app.spikes_raster.UID,idx2);
                            if any(idx3)
                                plotBehaviorEvents(app.spikes_raster.x(idx3)+t1,app.UI.colors_metrics(i,:),'o');
                                k = k+1;
                            end
                        end
                    elseif app.UI.settings.spikesGroupColors == 1
%                         uid = data.spikes.spindices(spikes_raster.spin_idx,2);
                        unique_uids = unique(app.spikes_raster.UID);
                        uid_colormap = eval([app.UI.settings.spikesColormap,'(',num2str(numel(unique_uids)),')']);
                        for i = 1:numel(unique_uids)
                            idx_uids = app.spikes_raster.UID == unique_uids(i);
                            plotBehaviorEvents(app.spikes_raster.x(idx_uids)+t1,uid_colormap(i,:),'o')
                        end
                    elseif app.UI.settings.spikesGroupColors == 3
                        unique_electrodeGroups = unique(app.spikes_raster.electrodeGroup)';
                        electrodeGroup_colormap = app.UI.colors;
                        for i = unique_electrodeGroups
                            idx_uids = app.spikes_raster.electrodeGroup' == i;
                            plotBehaviorEvents(app.spikes_raster.x(idx_uids)+t1,electrodeGroup_colormap(i,:),'o')
                        end
                    else
                        plotBehaviorEvents(app.spikes_raster.x+t1,app.UI.settings.primaryColor,'o')
                    end
                end

                % Showing events in the 2D behavior plot
                if any(app.UI.settings.showEvents)
                    idx = find(app.data.events.(app.UI.settings.eventData).time >= t1 & app.data.events.(app.UI.settings.eventData).time <= t2);
                    % Plotting flagged events in a different color
                    if isfield(app.data.events.(app.UI.settings.eventData),'flagged')
                        idx2 = ismember(idx,app.data.events.(app.UI.settings.eventData).flagged);
                        if any(idx2)
                            plotBehaviorEvents(app.data.events.(app.UI.settings.eventData).time(idx(idx2)),'m','s')
                        end
                        idx(idx2) = [];
                    end
                    % Plotting events
                    if any(idx)
                        plotBehaviorEvents(app.data.events.(app.UI.settings.eventData).time(idx),colorIn,'s')
                    end

                    % Plotting added events
                    if isfield(app.data.events.(app.UI.settings.eventData),'added') && ~isempty(isfield(app.data.events.(app.UI.settings.eventData),'added'))
                        idx3 = find(app.data.events.(app.UI.settings.eventData).added >= t1 & app.data.events.(app.UI.settings.eventData).added <= t2);
                        if any(idx3)
                            plotBehaviorEvents(app.data.events.(app.UI.settings.eventData).added(idx3),'c','s')
                        end
                    end
                end
            end
        end

        function plotBehaviorEvents(timestamps,markerColor,markerStyle)
            pos_x = interp1(app.data.behavior.(app.UI.settings.behaviorData).timestamps,app.data.behavior.(app.UI.settings.behaviorData).position.x,timestamps);
            pos_y = interp1(app.data.behavior.(app.UI.settings.behaviorData).timestamps,app.data.behavior.(app.UI.settings.behaviorData).position.y,timestamps);
            line((pos_x-app.data.behavior.(app.UI.settings.behaviorData).limits.x(1))/diff(app.data.behavior.(app.UI.settings.behaviorData).limits.x)*(t2-t1)/6+5*(t2-t1)/6-0.01,(pos_y-app.data.behavior.(app.UI.settings.behaviorData).limits.y(1))/diff(app.data.behavior.(app.UI.settings.behaviorData).limits.y)*0.25+0.01+app.UI.ephys_offset, 'Color', [markerColor,0.5],'Marker',markerStyle,'LineStyle','none','linewidth',1,'MarkerFaceColor',markerColor,'MarkerEdgeColor',markerColor, 'HitTest','off');
        end
    end

    function plotSpikeData(t1,t2,colorIn,axesIn)
        % Plots spikes

        % Determining which units to plot from various filters
        units2plot = [find(ismember(app.data.spikes.maxWaveformCh1,[app.UI.channels{app.UI.settings.electrodeGroupsToPlot}])),app.UI.params.subsetTable,app.UI.params.subsetCellType,app.UI.params.subsetFilter,app.UI.params.subsetGroups];
        units2plot = find(histcounts(units2plot,1:app.data.spikes.numcells+1)==5);

        % Finding the spikes in the spindices to plot by index
        spin_idx = find(app.data.spikes.spindices(:,1) > t1 & app.data.spikes.spindices(:,1) < t2);
        spin_idx = spin_idx(ismember(app.data.spikes.spindices(spin_idx,2),units2plot));

        app.spikes_raster = [];
        if any(spin_idx)
            app.spikes_raster.times = app.data.spikes.spindices(spin_idx,1)-t1;
            app.spikes_raster.UID = app.data.spikes.spindices(spin_idx,2);
            if isfield(app.data.spikes,'shankID')
                app.spikes_raster.electrodeGroup = app.data.spikes.shankID(app.spikes_raster.UID)';
            end
            app.spikes_raster.channel = app.data.spikes.maxWaveformCh1(app.data.spikes.spindices(spin_idx,2))';

            if app.UI.settings.spikesBelowTrace
                app.spikes_raster.x = app.spikes_raster.times;
                app.spikes_raster.idx = round(app.spikes_raster.x*app.ephys.sr);
                if app.UI.settings.useSpikesYData
                    app.spikes_raster.y = (diff(app.UI.dataRange.spikes))*((app.data.spikes.spindices(spin_idx,3)-app.UI.settings.spikes_ylim(1))/diff(app.UI.settings.spikes_ylim))+app.UI.dataRange.spikes(1)+0.004;
                else
                    if app.UI.settings.useMetrics
                        if iscell(app.data.cell_metrics.(app.UI.params.sortingMetric))
                            [~,sortIdx] = sort(app.data.cell_metrics.(app.UI.params.sortingMetric));
                            if strcmp(app.UI.settings.reverseSpikeSorting,'descend')
                                sortIdx = flipud(fliplr(sortIdx));
                            end
                            [~,sortIdx] = sort(sortIdx);
                        else
                            [~,sortIdx] = sort(app.data.cell_metrics.(app.UI.params.sortingMetric),app.UI.settings.reverseSpikeSorting);
                            [~,sortIdx] = sort(sortIdx);
                        end
                        sortIdx = sortIdx(app.UI.spikeToMetric);
                    else
                        sortIdx = sort(1:app.data.spikes.numcells,app.UI.settings.reverseSpikeSorting);
                    end
                    app.spikes_raster.y = (diff(app.UI.dataRange.spikes))*(sortIdx(app.data.spikes.spindices(spin_idx,2))/(app.data.spikes.numcells))+app.UI.dataRange.spikes(1)+0.004;
                end
            else
                app.spikes_raster.x = (app.data.spikes.spindices(spin_idx,1)-t1)/app.UI.settings.columns+app.UI.settings.channels_relative_offset(app.spikes_raster.channel)';
                app.spikes_raster.idx = round(app.spikes_raster.times*app.ephys.sr);

                % Aligning timestamps and determining trace value for each spike
                if app.UI.settings.plotStyle == 1
                    idx2 = round(app.spikes_raster.times*app.UI.nDispSamples/app.UI.settings.windowDuration);
                    idx2(idx2==0)= 1; % realigning spikes events outside a low sampled trace
                    traces = app.ephys.traces(app.UI.dispSamples,:)-app.UI.channelOffset;
                    idx3 = sub2ind(size(traces),idx2,app.spikes_raster.channel);
                    app.spikes_raster.y = traces(idx3);

                elseif app.UI.settings.plotStyle == 2 && (size(app.ephys.traces,1) > app.UI.settings.plotStyleDynamicThreshold || ~app.UI.settings.plotStyleDynamicRange)
                    idx2 = round(app.spikes_raster.times*size(app.ephys.traces_min,1)/app.UI.settings.windowDuration);
                    idx2(idx2==0)= 1; % realigning spikes events outside a low sampled trace
                    traces = app.ephys.traces_min-app.UI.channelOffset;
                    idx3 = sub2ind(size(traces),idx2,app.spikes_raster.channel);
                    app.spikes_raster.y = traces(idx3);
                elseif any(app.UI.settings.plotStyle == [5,6])
                    idx2 = round(app.spikes_raster.times*size(app.ephys.traces,1)/app.UI.settings.windowDuration);
                    idx2(idx2==0)= 1; % realigning spikes events outside a low sampled trace
                    idx3 = sub2ind(size(app.ephys.traces),idx2,app.spikes_raster.channel);
                    app.spikes_raster.y = -app.UI.channelScaling(idx3);
                else
                    idx2 = round(app.spikes_raster.times*size(app.ephys.traces,1)/app.UI.settings.windowDuration);
                    idx2(idx2==0)= 1; % realigning spikes events outside a low sampled trace
                    idx3 = sub2ind(size(app.ephys.traces),idx2,app.spikes_raster.channel);
                    app.spikes_raster.y = app.ephys.traces(idx3)-app.UI.channelScaling(idx3);
                end
            end

            if app.UI.settings.spikesGroupColors == 4
                putativeCellTypes = unique(app.data.cell_metrics.(app.UI.params.groupMetric));
                app.UI.colors_metrics = eval([app.UI.settings.spikesColormap,'(',num2str(numel(putativeCellTypes)),')']);

                addLegend(['Cell metrics: ' app.UI.params.groupMetric])
                for i = 1:numel(putativeCellTypes)
                    idx2 = app.UI.metricToSpike(ismember(app.data.cell_metrics.(app.UI.params.groupMetric),putativeCellTypes{i}));
                    idx3 = ismember(app.data.spikes.spindices(spin_idx,2),idx2);
                    if any(idx3)
                        line(axesIn,app.spikes_raster.x(idx3), app.spikes_raster.y(idx3),'Marker',app.UI.settings.rasterMarker,'LineStyle','none','color',app.UI.colors_metrics(i,:), 'HitTest','off','linewidth',app.UI.settings.spikeRasterLinewidth);
                        addLegend(putativeCellTypes{i},app.UI.colors_metrics(i,:)*0.8);
                    end
                end

            elseif app.UI.settings.spikesGroupColors == 1
                uid = app.data.spikes.spindices(spin_idx,2);
                unique_uids = unique(uid);
                uid_colormap = eval([app.UI.settings.spikesColormap,'(',num2str(numel(unique_uids)),')']);
                for i = 1:numel(unique_uids)
                    idx_uids = uid == unique_uids(i);
                    line(axesIn,app.spikes_raster.x(idx_uids), app.spikes_raster.y(idx_uids),'Marker',app.UI.settings.rasterMarker,'LineStyle','none','color',uid_colormap(i,:), 'HitTest','off','linewidth',app.UI.settings.spikeRasterLinewidth);
                end
            elseif app.UI.settings.spikesGroupColors == 3
                unique_electrodeGroups = unique(app.spikes_raster.electrodeGroup);
                electrodeGroup_colormap = app.UI.colors;
                for i = 1:numel(unique_electrodeGroups)
                    idx_uids = app.spikes_raster.electrodeGroup == unique_electrodeGroups(i);
                    line(axesIn,app.spikes_raster.x(idx_uids), app.spikes_raster.y(idx_uids),'Marker',app.UI.settings.rasterMarker,'LineStyle','none','color',electrodeGroup_colormap(unique_electrodeGroups(i),:), 'HitTest','off','linewidth',app.UI.settings.spikeRasterLinewidth);
                end
            else
                line(axesIn,app.spikes_raster.x, app.spikes_raster.y,'Marker',app.UI.settings.rasterMarker,'LineStyle','none','color',colorIn, 'HitTest','off','linewidth',app.UI.settings.spikeRasterLinewidth);
            end

            % Highlights cells ('tags','groups','groundTruthClassification')
            if ~isempty(app.UI.groupData1)
                uids_toHighlight = [];
                dataTypes = {'tags','groups','groundTruthClassification'};
                for jjj = 1:numel(dataTypes)
                    if isfield(app.UI.groupData1,dataTypes{jjj}) && isfield(app.UI.groupData1.(dataTypes{jjj}),'highlight')
                        fields1 = fieldnames(app.UI.groupData1.(dataTypes{jjj}).highlight);
                        for jj = 1:numel(fields1)
                            if app.UI.groupData1.(dataTypes{jjj}).highlight.(fields1{jj}) == 1 && ~isempty(app.data.cell_metrics.(dataTypes{jjj}).(fields1{jj})) && any(ismember(units2plot,app.UI.metricToSpike(app.data.cell_metrics.(dataTypes{jjj}).(fields1{jj}))))
                                idx_groupData1 = intersect(units2plot,app.UI.metricToSpike(app.data.cell_metrics.(dataTypes{jjj}).(fields1{jj})));
                                uids_toHighlight = [uids_toHighlight,idx_groupData1];
                            end
                        end
                    end
                end
                if ~isempty(uids_toHighlight)
                    highlightUnits(unique(uids_toHighlight),[]);
                end
            end

            if app.UI.settings.stickySelection && ~isempty(app.UI.selectedUnits)
                for i = 1:length(app.UI.selectedUnits)
                    highlightUnits(app.UI.selectedUnits(i),app.UI.selectedUnitsColors(i,:));
                end
            end

            % Population rate
            if app.UI.settings.showPopulationRate
                plotPopulationRate(app.spikes_raster,app.UI.settings.primaryColor,app.UI.settings.spikesGroupColors);
                addLegend('Population rate',app.UI.settings.primaryColor)
            end

            if app.UI.settings.showSpikeWaveforms
                plotSpikeWaveforms(app.spikes_raster,app.UI.settings.primaryColor,app.UI.settings.spikesGroupColors);
            end

            if app.UI.settings.showSpikesPCAspace && app.ephys.loaded
                plotSpikesPCAspace(app.spikes_raster,1)
            end

        end
    end

    function hideSpikeInsets
        for name={'spikePcaInset','spikeAmplitudeInset','spikeCountInset','spikeMatrixInset'}
            view=app.UI.(name{1});
            if ~isempty(view) && isvalid(view), view.hide(); end
        end
    end

    function plotSpikeMatrix
        t1=app.UI.t0; t2=app.UI.t0+app.UI.settings.windowDuration;
        idx=ismember(app.data.spikes.spindices(:,2),app.UI.params.subsetTable) & ...
            ismember(app.data.spikes.spindices(:,2),app.UI.params.subsetCellType) & ...
            ismember(app.data.spikes.spindices(:,2),app.UI.params.subsetFilter) & ...
            ismember(app.data.spikes.spindices(:,2),app.UI.params.subsetGroups) & ...
            app.data.spikes.spindices(:,1)>t1 & app.data.spikes.spindices(:,1)<t2;
        if app.data.spikes.numcells<1, return; end
        counts=histcounts(app.data.spikes.spindices(idx,2),1:app.data.spikes.numcells+1);
        plotRows=numSubplots(app.data.spikes.numcells);
        matrix=zeros(1,prod(plotRows)); matrix(1:app.data.spikes.numcells)=counts;
        matrix=fliplr(reshape(matrix,plotRows(2),plotRows(1)))';
        indices=zeros(1,prod(plotRows)); indices(1:app.data.spikes.numcells)=1:app.data.spikes.numcells;
        indices=fliplr(reshape(indices,plotRows(2),plotRows(1)))';
        if isempty(app.UI.spikeMatrixInset) || ~isvalid(app.UI.spikeMatrixInset)
            app.UI.spikeMatrixInset=ce.ui.neuroscope.SpikeMatrixInset(app.UI.fig,app.UI.plot_axis1);
        end
        app.UI.spikeMatrixInset.refresh(matrix,indices,[app.UI.settings.insetRelativeWidth app.UI.settings.insetRelativeHeight]);
        app.UI.fig.CurrentAxes=app.UI.plot_axis1;
    end

    function raster = plotSpikeWaveforms(raster,lineColor,plotStyle)

%         wfWin_sec =  0.0008; % Default: 2*0.8ms window size
        wfWin_sec = app.UI.settings.spikeWaveformWidth;
        wfWin = round(wfWin_sec * app.ephys.sr); % Windows size in sample

        % Removing spikes around the borders
        indexes = raster.times<=wfWin_sec | raster.times>=app.UI.settings.windowDuration-wfWin_sec;
        raster.channel(indexes)=[];
        raster.idx(indexes)=[];
        if isfield(raster,'UID')
            raster.UID(indexes)=[];
        end
        if isfield(raster,'electrodeGroup')
            raster.electrodeGroup(indexes)=[];
        end
        if isfield(raster,'x')
            raster.x(indexes)=[];
        end
        if isfield(raster,'y')
            raster.y(indexes)=[];
        end
        raster.times(indexes)=[];

        channels_with_spikes = unique(raster.channel);
        chanCoords_x = app.data.session.extracellular.chanCoords.x(app.UI.channelOrder(:));
        chanCoords_x = (chanCoords_x-min(chanCoords_x))/(max(chanCoords_x)-min(chanCoords_x));
        chanCoords_y = app.data.session.extracellular.chanCoords.y(app.UI.channelOrder(:));
        chanCoords_y = (chanCoords_y-min(chanCoords_y))/(max(chanCoords_y)-min(chanCoords_y));
        [~,Locb] = ismember(channels_with_spikes,app.UI.channelOrder(:));

        waveforms = zeros(wfWin*2,numel(raster.channel));
        waveforms_xdata = zeros(wfWin*2,numel(raster.channel));
        for j = 1:numel(channels_with_spikes)
            i = channels_with_spikes(j);
            timestamps = round(raster.times(raster.channel==i) * app.ephys.sr);

            if ~isempty(timestamps)
                startIndicies2 = (timestamps - wfWin)+1;
                stopIndicies2 = (timestamps + wfWin);
                X2 = cumsum(accumarray(cumsum([1;stopIndicies2(:)-startIndicies2(:)+1]),[startIndicies2(:);0]-[0;stopIndicies2(:)]-1)+1);
                if plotStyle == 5 && ~app.UI.settings.filterTraces
                    ephys_data = app.ephys.filt(:,i)';
                else
                    ephys_data = (1000000/app.UI.settings.scalingFactor)*app.ephys.traces(:,i)';
                end

                wf = reshape(double(ephys_data(X2(1:end-1))),1,(wfWin*2),[]);
                wf2 = reshape(permute(wf,[2,1,3]),(wfWin*2),[]);

                if app.UI.settings.showWaveformsBelowTrace
                    x_offset = (0.01+app.UI.settings.waveformsRelativeWidth/2+(0.98-app.UI.settings.waveformsRelativeWidth)*chanCoords_x(Locb(j)))*app.UI.settings.windowDuration;
                    y_offset = 0.029+app.UI.dataRange.spikeWaveforms(1)+(diff(app.UI.dataRange.spikeWaveforms)-0.05)*chanCoords_y(Locb(j));
                else
                    x_offset = 0.005*app.UI.settings.windowDuration;
                    y_offset = -app.UI.channelScaling(1,app.UI.channelOrder(i));
                end
                if ~isempty(wf2)
                    waveforms_xdata(:,raster.channel==i) = repmat([-wfWin+1:wfWin]/(2*wfWin)*app.UI.settings.waveformsRelativeWidth*app.UI.settings.windowDuration,size(wf2,2),1)'+x_offset;
                    waveforms(:,raster.channel==i) = ((wf2-mean(wf2)) * (app.UI.settings.scalingFactor)/1000000)+y_offset;
                end
            end
        end

        % Pulling waveforms
        if ~isempty(waveforms)
            % Drawing background
            if ~app.UI.settings.showWaveformsBelowTrace
                p1 = patch(app.UI.plot_axis1,[0.001,0.002+app.UI.settings.waveformsRelativeWidth*app.UI.settings.windowDuration,0.002+app.UI.settings.waveformsRelativeWidth*app.UI.settings.windowDuration,0.001]+0.005,[0.02 0.02 1 1]-0.01,'k','HitTest','off','EdgeColor',[0.5 0.5 0.5]);
                alpha(p1,0.6);
            end

            % Drawing waveforms
            if plotStyle == 1 % UID
                raster.UID(raster.times<=wfWin_sec | raster.times>=app.UI.settings.windowDuration-wfWin_sec)=[];
                uid = raster.UID;
                unique_uids = unique(uid);
                uid_colormap = eval([app.UI.settings.spikesColormap,'(',num2str(numel(unique_uids)),')']);
                for i = 1:numel(unique_uids)
                    idx_uids = uid == unique_uids(i);
                    xdata = [waveforms_xdata(:,idx_uids);nan(1,sum(idx_uids))];
                    ydata = [waveforms(:,idx_uids);nan(1,sum(idx_uids))];
                    line(app.UI.plot_axis1,xdata(:),ydata(:), 'color', [uid_colormap(i,:),0.4],'HitTest','off')
                end

            elseif plotStyle == 3 % Electrode groups
                raster.electrodeGroup(raster.times<=wfWin_sec | raster.times>=app.UI.settings.windowDuration-wfWin_sec)=[];
                unique_electrodeGroups = unique(raster.electrodeGroup);
                electrodeGroup_colormap = app.UI.colors;
                for i = 1:numel(unique_electrodeGroups)
                    idx_uids = raster.electrodeGroup == unique_electrodeGroups(i);
                    xdata = [waveforms_xdata(:,idx_uids);nan(1,sum(idx_uids))];
                    ydata = [waveforms(:,idx_uids);nan(1,sum(idx_uids))];
                    line(app.UI.plot_axis1,xdata(:),ydata(:), 'color', [electrodeGroup_colormap(unique_electrodeGroups(i),:),0.4],'HitTest','off')
                end

            elseif plotStyle == 2 % Single group
                xdata = [waveforms_xdata;nan(1,size(waveforms,2))];
                ydata = [waveforms;nan(1,size(waveforms,2))];
                line(app.UI.plot_axis1,xdata(:),ydata(:), 'color', [lineColor,0.4],'HitTest','off')

            elseif plotStyle == 5 % Colored by spike waveform width

                [~,idx_min] = min(waveforms(round(wfWin_sec*app.ephys.sr):end,:));
                [~,idx_max] = max(waveforms(round(wfWin_sec*app.ephys.sr):end,:));
                spike_width = idx_max-idx_min;
                spike_identity = double(spike_width>app.UI.settings.interneuronMaxWidth*app.ephys.sr/1000)+1;
                raster.spike_identity = spike_identity;
                unique_electrodeGroups = unique(spike_identity);
                spike_identity_colormap = [0.3 0.3 1; 1 0.3 0.3];
                labels_cell_types = {'Narrow waveform','Wide waveform'};
                addLegend('Spike waveforms')
                for i = 1:numel(unique_electrodeGroups)
                    idx_uids = spike_identity == i;
                    xdata = [waveforms_xdata(:,idx_uids);nan(1,sum(idx_uids))];
                    ydata = [waveforms(:,idx_uids);nan(1,sum(idx_uids))];
                    line(app.UI.plot_axis1,xdata(:),ydata(:), 'color', [spike_identity_colormap(unique_electrodeGroups(i),:),0.5],'HitTest','off')
                    addLegend(labels_cell_types{unique_electrodeGroups(i)},ce.ui.formatCommaSeparated(spike_identity_colormap(unique_electrodeGroups(i),:)));
                end

            elseif plotStyle == 4 % Group data from Cell metrics
                raster.UID(raster.times<=wfWin_sec | raster.times>=app.UI.settings.windowDuration-wfWin_sec)=[];
                putativeCellTypes = unique(app.data.cell_metrics.(app.UI.params.groupMetric));
                app.UI.colors_metrics = eval([app.UI.settings.spikesColormap,'(',num2str(numel(putativeCellTypes)),')']);
                for i = 1:numel(putativeCellTypes)
                    idx2 = app.UI.metricToSpike(ismember(app.data.cell_metrics.(app.UI.params.groupMetric),putativeCellTypes{i}));
                    idx3 = ismember(raster.UID,idx2);
                    if any(idx3)
                        xdata = [waveforms_xdata(:,idx3);nan(1,sum(idx3))];
                        ydata = [waveforms(:,idx3);nan(1,sum(idx3))];
                        line(app.UI.plot_axis1,xdata(:),ydata(:), 'color', [app.UI.colors_metrics(i,:),0.4],'HitTest','off')
                    end
                end
            end
        end
    end

    function raster = plotPopulationRate(raster,lineColor,plotStyle)
        if ~app.UI.settings.populationRateBelowTrace
            app.UI.dataRange.populationRate(2) = 0.1;
        end
        populationBins = 0:app.UI.settings.populationRateWindow:app.UI.settings.windowDuration;
        if plotStyle == 4 % Group data from Cell metrics
            putativeCellTypes = unique(app.data.cell_metrics.(app.UI.params.groupMetric));
            app.UI.colors_metrics = eval([app.UI.settings.spikesColormap,'(',num2str(numel(putativeCellTypes)),')']);

            for i = 1:numel(putativeCellTypes)
                idx2 = app.UI.metricToSpike(ismember(app.data.cell_metrics.(app.UI.params.groupMetric),putativeCellTypes{i}));
                idx3 = ismember(raster.UID,idx2);

                if any(idx3)
                    populationRate = histcounts(raster.x(idx3),populationBins)/app.UI.settings.populationRateWindow/2;
                    if app.UI.settings.populationRateSmoothing == 1
                        populationRate = [populationRate;populationRate];
                        populationRate = populationRate(:);
                        populationBins = [populationBins(1:end-1);populationBins(2:end)];
                        populationBins = populationBins(:);
                    else
                        populationBins = populationBins(1:end-1)+app.UI.settings.populationRateWindow/2;
                        % populationRate = smooth(populationRate,UI.settings.populationRateSmoothing);
                        populationRate = conv(populationRate,ce_gausswin(app.UI.settings.populationRateSmoothing)'/sum(ce_gausswin(app.UI.settings.populationRateSmoothing)),'same');
                    end
                    populationRate = (populationRate/max(populationRate))*diff(app.UI.dataRange.populationRate)+app.UI.dataRange.populationRate(1)+0.001;
                    line(populationBins, populationRate,'Marker','none','LineStyle','-','color',app.UI.colors_metrics(i,:), 'HitTest','off','linewidth',1.5);
                end
            end
        elseif plotStyle == 3 % Electrode groups
            unique_electrodeGroups = unique(raster.electrodeGroup);
            electrodeGroup_colormap = app.UI.colors;
            for i = 1:numel(unique_electrodeGroups)
                idx3 = raster.electrodeGroup==unique_electrodeGroups(i);
                if any(idx3)
                    populationRate = histcounts(raster.x(idx3),populationBins)/app.UI.settings.populationRateWindow/2;
                    if app.UI.settings.populationRateSmoothing == 1
                        populationRate = [populationRate;populationRate];
                        populationRate = populationRate(:);
                        populationBins = [populationBins(1:end-1);populationBins(2:end)];
                        populationBins = populationBins(:);
                    else
                        populationBins = populationBins(1:end-1)+app.UI.settings.populationRateWindow/2;
                        populationRate = conv(populationRate,ce_gausswin(app.UI.settings.populationRateSmoothing)'/sum(ce_gausswin(app.UI.settings.populationRateSmoothing)),'same');
                    end
                    populationRate = (populationRate/max(populationRate))*diff(app.UI.dataRange.populationRate)+app.UI.dataRange.populationRate(1)+0.001;
                    line(populationBins, populationRate,'Marker','none','LineStyle','-','color',electrodeGroup_colormap(unique_electrodeGroups(i),:), 'HitTest','off','linewidth',1.5);
                end
            end

        elseif plotStyle == 5 % Colored by spike waveform width
            spike_identity = raster.spike_identity;
            unique_electrodeGroups = unique(spike_identity);
            spike_identity_colormap = [0.3 0.3 1; 1 0.3 0.3];
            labels_cell_types = {'Narrow waveform','Wide waveform'};
%             addLegend('Population rate: waveform width')
            for i = 1:numel(unique_electrodeGroups)
                idx_uids = spike_identity == i;
                populationRate = histcounts(raster.x(idx_uids),populationBins)/app.UI.settings.populationRateWindow/2;
                if app.UI.settings.populationRateSmoothing == 1
                    populationRate = [populationRate;populationRate];
                    populationRate = populationRate(:);
                    populationBins = [populationBins(1:end-1);populationBins(2:end)];
                    populationBins = populationBins(:);
                else
                    populationBins = populationBins(1:end-1)+app.UI.settings.populationRateWindow/2;
                    populationRate = conv(populationRate,ce_gausswin(app.UI.settings.populationRateSmoothing)'/sum(ce_gausswin(app.UI.settings.populationRateSmoothing)),'same');
                end
                populationRate = (populationRate/max(populationRate))*diff(app.UI.dataRange.populationRate)+app.UI.dataRange.populationRate(1)+0.001;
                line(populationBins, populationRate,'Marker','none','LineStyle','-','color',[spike_identity_colormap(unique_electrodeGroups(i),:),0.5], 'HitTest','off','linewidth',1.5);
%                 addLegend(labels_cell_types{unique_electrodeGroups(i)},ce.ui.formatCommaSeparated(spike_identity_colormap(unique_electrodeGroups(i),:)));
            end

        else % 1: UID, 2: Single group
            populationRate = histcounts(raster.x,populationBins)/app.UI.settings.populationRateWindow;
            if app.UI.settings.populationRateSmoothing == 1
                populationRate = [populationRate;populationRate];
                populationRate = populationRate(:);
                populationBins = [populationBins(1:end-1);populationBins(2:end)];
                populationBins = populationBins(:);
            else
                populationBins = populationBins(1:end-1)+app.UI.settings.populationRateWindow/2;
                populationRate = conv(populationRate,gausswin(app.UI.settings.populationRateSmoothing)'/sum(gausswin(app.UI.settings.populationRateSmoothing)),'same');
            end
            populationRate = (populationRate/max(populationRate))*diff(app.UI.dataRange.populationRate)+app.UI.dataRange.populationRate(1)+0.001;
            line(populationBins, populationRate,'Marker','none','LineStyle','-','color',lineColor, 'HitTest','off','linewidth',1.5);
        end

    end

    function plotSpikesPCAspace(raster,source)
        group=app.UI.settings.PCAspace_electrodeGroup;
        if ~isscalar(group) || ~isfinite(group) || group~=fix(group) || group<1 || group>numel(app.UI.channels), return; end
        samples=app.ephys.traces;
        if isfield(app.ephys,'filt'), samples=app.ephys.filt; end
        app.UI.pcaCoefficients{source}=ce.processing.spikeWaveformPCA(samples,raster,app.ephys.sr, ...
            app.UI.settings.windowDuration,app.UI.channels{group});
        if isempty(app.UI.spikePcaInset) || ~isvalid(app.UI.spikePcaInset)
            app.UI.spikePcaInset=ce.ui.neuroscope.SpikePcaInset(app.UI.fig,app.UI.plot_axis1);
        end
        app.UI.spikePcaInset.refresh(app.UI.pcaCoefficients,[.5 .5 1;app.UI.settings.primaryColor], ...
            [app.UI.settings.insetRelativeWidth app.UI.settings.insetRelativeHeight]);
        app.UI.fig.CurrentAxes=app.UI.plot_axis1;
    end

    function plotSpikesAmplitudeDistribution(raster,lineColor)
        samples=app.ephys.traces; units='display units';
        if ~app.UI.settings.filterTraces && isfield(app.ephys,'filt')
            samples=app.ephys.filt; units=[char(181),'V'];
        end
        [counts,centers]=ce.processing.spikeAmplitudeDistribution(samples,raster,app.ephys.sr, ...
            app.UI.settings.windowDuration,app.UI.settings.spikeWaveformWidth);
        if isempty(app.UI.spikeAmplitudeInset) || ~isvalid(app.UI.spikeAmplitudeInset)
            app.UI.spikeAmplitudeInset=ce.ui.neuroscope.SpikeAmplitudeInset(app.UI.fig,app.UI.plot_axis1);
        end
        app.UI.spikeAmplitudeInset.refresh(counts,centers,lineColor, ...
            [app.UI.settings.insetRelativeWidth app.UI.settings.insetRelativeHeight],units);
        app.UI.fig.CurrentAxes=app.UI.plot_axis1;
    end

    function plotSpikesCountAcrossChannels(raster)
        counts=zeros(1,app.data.session.extracellular.nChannels);
        for channel=reshape(app.UI.channelOrder,1,[]), counts(channel)=sum(raster.channel==channel); end
        groups=cell(1,numel(app.UI.settings.electrodeGroupsToPlot)); colors=zeros(numel(groups),3);
        for k=1:numel(groups)
            group=app.UI.settings.electrodeGroupsToPlot(k);
            [~,ia]=intersect(app.UI.channelOrder,app.UI.channels{group},'stable');
            groups{k}=app.UI.channelOrder(ia); colors(k,:)=app.UI.colors(group,:);
        end
        if isempty(app.UI.spikeCountInset) || ~isvalid(app.UI.spikeCountInset)
            app.UI.spikeCountInset=ce.ui.neuroscope.SpikeCountInset(app.UI.fig,app.UI.plot_axis1,@selectQualityChannel);
        end
        app.UI.spikeCountInset.refresh(counts,groups,colors,[app.UI.settings.insetRelativeWidth app.UI.settings.insetRelativeHeight]);
        app.UI.fig.CurrentAxes=app.UI.plot_axis1;
    end

    function highlightUnits(units2plot,colorIn)
        % Highlight ephys channel(s)
        if ~isempty(colorIn)
            colorLine = colorIn;
        else
            app.UI.iLine = mod(app.UI.iLine,7)+1;
            colorLine = app.UI.colorLine(app.UI.iLine,:);
        end
        idx = ismember(app.spikes_raster.UID,units2plot);
        uid = app.spikes_raster.UID(idx);
        raster_x = app.spikes_raster.x(idx);
        raster_y = app.spikes_raster.y(idx);

        if numel(units2plot) == 1
            line(raster_x, raster_y,'Marker',app.UI.settings.rasterMarker,'LineStyle','none','color',colorLine, 'HitTest','off','linewidth',3);
        else
            uid_colormap = eval([app.UI.settings.spikesColormap,'(',num2str(numel(units2plot)),')']);
            for i = 1:numel(units2plot)
                idx_uids = uid == units2plot(i);
                line(raster_x(idx_uids), raster_y(idx_uids),'Marker',app.UI.settings.rasterMarker,'LineStyle','none','color',uid_colormap(i,:), 'HitTest','off','linewidth',3);
            end
        end
    end

    function plotKilosortData(t1,t2,colorIn)
        % Plots spikes
        idx = app.data.spikes_kilosort.spindices(:,1) > t1 & app.data.spikes_kilosort.spindices(:,1) < t2 &  ismember(app.data.spikes_kilosort.spindices(:,3),app.UI.channelOrder);
        if any(idx)
            app.raster = [];
            app.raster.x = app.data.spikes_kilosort.spindices(idx,1)-t1;
            idx2 = round(app.raster.x*size(app.ephys.traces,1)/app.UI.settings.windowDuration);
            if app.UI.settings.kilosortBelowTrace
                sortIdx = 1:app.data.spikes_kilosort.numcells;
                app.raster.y = (diff(app.UI.dataRange.kilosort))*(sortIdx(app.data.spikes_kilosort.spindices(idx,2))/(app.data.spikes_kilosort.numcells))+app.UI.dataRange.kilosort(1);
                text(1/400,app.UI.dataRange.kilosort(2),'Kilosort','color',colorIn,'FontWeight', 'Bold','BackgroundColor',app.UI.settings.textBackground, 'HitTest','off','VerticalAlignment', 'top')
            else
                idx3 = sub2ind(size(app.ephys.traces),idx2,app.data.spikes_kilosort.spindices(idx,3));
                app.raster.y = app.ephys.traces(idx3)-app.UI.channelScaling(idx3);
            end
            line(app.raster.x, app.raster.y,'Marker','o','LineStyle','none','color',colorIn, 'HitTest','off','linewidth',app.UI.settings.spikeRasterLinewidth);
        end
    end

    function plotSpykingcircusData(t1,t2,colorIn)
        % Plots spikes
        units2plot = find(ismember(app.data.spikes_spykingcircus.maxWaveformCh1,[app.UI.channels{app.UI.settings.electrodeGroupsToPlot}]));
        idx = app.data.spikes_spykingcircus.spindices(:,1) > t1 & app.data.spikes_spykingcircus.spindices(:,1) < t2;
        if any(idx)
            app.raster = [];
            app.raster.x = app.data.spikes_spykingcircus.spindices(idx,1)-t1;
            idx2 = round(app.raster.x*size(app.ephys.traces,1)/app.UI.settings.windowDuration);
            if app.UI.settings.spykingcircusBelowTrace
                sortIdx = 1:app.data.spikes_spykingcircus.numcells;
                app.raster.y = (diff(app.UI.dataRange.spykingcircus))*(sortIdx(app.data.spikes_spykingcircus.spindices(idx,2))/(app.data.spikes_spykingcircus.numcells))+app.UI.dataRange.spykingcircus(1);
                text(1/400,app.UI.dataRange.spykingcircus(2),'SpyKING Circus','color',colorIn,'FontWeight', 'Bold','BackgroundColor',app.UI.settings.textBackground, 'HitTest','off','VerticalAlignment', 'top')
            else
                idx3 = sub2ind(size(app.ephys.traces),idx2,app.data.spikes_spykingcircus.maxWaveformCh1(app.data.spikes_spykingcircus.spindices(idx,2))');
                app.raster.y = app.ephys.traces(idx3)-app.UI.channelScaling(idx3);
            end
            line(app.raster.x, app.raster.y,'Marker','o','LineStyle','none','color',colorIn, 'HitTest','off','linewidth',app.UI.settings.spikeRasterLinewidth);
        end
    end

    function plotKlustaData(t1,t2,colorIn)
        % Plots spikes
        units2plot = find(ismember(app.data.spikes_klusta.maxWaveformCh1,[app.UI.channels{app.UI.settings.electrodeGroupsToPlot}]));
        idx = app.data.spikes_klusta.spindices(:,1) > t1 & app.data.spikes_klusta.spindices(:,1) < t2;
        if any(idx)
            app.raster = [];
            app.raster.x = app.data.spikes_klusta.spindices(idx,1)-t1;
            idx2 = round(app.raster.x*size(app.ephys.traces,1)/app.UI.settings.windowDuration);
            if app.UI.settings.klustaBelowTrace
                sortIdx = 1:app.data.spikes_klusta.numcells;
                app.raster.y = (diff(app.UI.dataRange.klusta))*(sortIdx(app.data.spikes_klusta.spindices(idx,2))/(app.data.spikes_klusta.numcells))+app.UI.dataRange.klusta(1);
                text(1/400,app.UI.dataRange.klusta(2),'SpyKING Circus','color',colorIn,'FontWeight', 'Bold','BackgroundColor',app.UI.settings.textBackground, 'HitTest','off','VerticalAlignment', 'top')
            else
                idx3 = sub2ind(size(app.ephys.traces),idx2,app.data.spikes_klusta.maxWaveformCh1(app.data.spikes_klusta.spindices(idx,2))');
                app.raster.y = app.ephys.traces(idx3)-app.UI.channelScaling(idx3);
            end
            line(app.raster.x, app.raster.y,'Marker','o','LineStyle','none','color',colorIn, 'HitTest','off','linewidth',app.UI.settings.spikeRasterLinewidth);
        end
    end

    function plotEventData(eventName,t1,t2,colorIn1)
        if strcmp(app.UI.settings.eventData,eventName)
        	colorIn1 = app.UI.settings.primaryColor;
        end

        % Plot events
        ydata = app.UI.dataRange.events';
        events_idx = find(strcmp(eventName,app.UI.data.detectecFiles.events));

        % Setting y-limits of event rasters
        if app.UI.settings.processing_steps && ~any(app.UI.settings.showEventsBelowTrace & app.UI.settings.showEvents)
            ydata2 = [app.UI.dataRange.processing(2);1];
        elseif any(app.UI.settings.showEventsBelowTrace & app.UI.settings.showEvents) && ~app.UI.settings.showEventsBelowTrace(events_idx)
            ydata2 = [ydata(2);1];
        elseif ~app.UI.settings.showEventsBelowTrace(events_idx)
            ydata2 = [0;1];
        else
            nBelow = sum(app.UI.settings.showEvents & app.UI.settings.showEventsBelowTrace);
            y_height = diff(ydata)/nBelow;
            events_idx_below = find(strcmp(eventName,app.UI.data.detectecFiles.events(app.UI.settings.showEvents & app.UI.settings.showEventsBelowTrace)))-1;
            ydata2 = [ydata(1);ydata(1)+y_height]+y_height*events_idx_below;
        end

        % Setting linewidth
        if app.UI.settings.showEventsBelowTrace(events_idx)
            linewidth = 1.5;
        else
            linewidth = 0.8;
        end

        % Detmermining events within
        idx = find(app.data.events.(eventName).time >= t1 & app.data.events.(eventName).time <= t2);

        % Plotting flagged events in a different color
        if isfield(app.data.events.(eventName),'flagged')
            idx2 = ismember(idx,app.data.events.(eventName).flagged);
            if any(idx2)
                plotEventLines(app.data.events.(eventName).time(idx(idx2))-t1,'m',linewidth)
                addLegend('Flagged events',[1, 0, 1]);
            end
            idx(idx2) = [];
        end

        % Plotting events
        if any(idx)
            plotEventLines(app.data.events.(eventName).time(idx)-t1,colorIn1,linewidth)
        end

        % Plotting added events
        if isfield(app.data.events.(eventName),'added') && ~isempty(isfield(app.data.events.(eventName),'added'))
            idx3 = find(app.data.events.(eventName).added >= t1 & app.data.events.(eventName).added <= t2);
            if any(idx3)
                plotEventLines(app.data.events.(eventName).added(idx3)-t1,'c',linewidth)
                addLegend('Added events',[0, 1, 1]);
            end
        end

        % Plotting manually created event intervals
        if app.UI.settings.showEventsIntervals && isfield(app.data.events.(eventName),'added_intervals')
            idx3 = find(app.data.events.(eventName).added_intervals(:,2) >= t1 & app.data.events.(eventName).added_intervals(:,1) <= t2);
            if any(idx3)
                statesData = app.data.events.(eventName).added_intervals(idx3,:)-t1;
                p1 = patch(double([statesData,flip(statesData,2)])',[ydata2(1);ydata2(1);ydata2(2);ydata2(2)]*ones(1,size(statesData,1)),'b','EdgeColor','b','HitTest','off');
                alpha(p1,0.2);
                addLegend('Added event intervals',[0, 0, 1]);
            end
        end

        spec_text = {};
        if strcmp(app.UI.settings.eventData,eventName)
            % Plotting processing steps
            if app.UI.settings.processing_steps && isfield(app.data.events.(eventName),'processing_steps')
                fields2plot = fieldnames(app.data.events.(eventName).processing_steps);
                app.UI.colors_processing_steps = hsv(numel(fields2plot));
                ydata1 = app.UI.dataRange.processing(1)+[0;diff(app.UI.dataRange.processing)/10];
%                 addLegend(['Processing steps: ' eventName])
                for i = 1:numel(fields2plot)
                    idx5 = find(app.data.events.(eventName).processing_steps.(fields2plot{i}) >= t1 & app.data.events.(eventName).processing_steps.(fields2plot{i}) <= t2);
                    if any(idx5)
                        line([1;1]*app.data.events.(eventName).processing_steps.(fields2plot{i})(idx5)'-t1,0.00435*i+ydata1*ones(1,numel(idx5)),'Marker','none','LineStyle','-','color',app.UI.colors_processing_steps(i,:), 'HitTest','off','linewidth',2);
                        addLegend(strrep(fields2plot{i}, '_', ' '),app.UI.colors_processing_steps(i,:)*0.8);
                    else
                        addLegend(fields2plot{i},[0.5, 0.5, 0.5]);
                    end
                end

                % Specs
                idx_center = find(app.data.events.(eventName).time == t1+app.UI.settings.windowDuration/2);
                if ~isempty(idx_center)
                    if isfield(app.data.events.(eventName),'peakNormedPower')
                        spec_text = [spec_text;['Power: ', num2str(app.data.events.(eventName).peakNormedPower(idx_center))]];
                    end
                end
            end

            % Plotting event intervals
            if app.UI.settings.showEventsIntervals
                statesData = app.data.events.(eventName).timestamps(idx,:)-t1;
                if ~isempty(statesData)
                    p1 = patch(double([statesData,flip(statesData,2)])',[ydata2(1);ydata2(1);ydata2(2);ydata2(2)]*ones(1,size(statesData,1)),'g','EdgeColor','g','HitTest','off');
                    alpha(p1,0.1);
                    % Duration text
                    idx_center = find(app.data.events.(eventName).time == t1+app.UI.settings.windowDuration/2);
                    if ~isempty(idx_center)
                        if isfield(app.data.events.(eventName),'timestamps')
                            spec_text = [spec_text;['Duration: ', num2str(diff(app.data.events.(eventName).timestamps(idx_center,:))),' sec']];
                        end
                    end
                end
            end

            if ~isempty(spec_text)
                text(1/400+app.UI.settings.windowDuration/2,1,spec_text,'color',[1 1 1],'FontWeight', 'Bold','BackgroundColor',app.UI.settings.textBackground, 'HitTest','off','Units','normalized','verticalalignment','top')
            end

            % Highlighting detection channel
            if isfield(app.data.events.(eventName),'detectorParams')
                detector_channel = app.data.events.(eventName).detectorParams.channel+1;
            elseif isfield(app.data.events.(eventName),'detectorinfo') & isfield(app.data.events.(eventName).detectorinfo,'detectionchannel')
                detector_channel = app.data.events.(eventName).detectorinfo.detectionchannel+1;
            else
                detector_channel = [];
            end
            if ~isempty(detector_channel) && ismember(detector_channel,app.UI.channelOrder)
                highlightTraces(detector_channel,app.UI.settings.primaryColor)
            end

        end


        function plotEventLines(timestamps,clr,linewidth)
            timestamps = timestamps(:)';
            if app.UI.settings.plotTracesInColumns &&  ~app.UI.settings.showEventsBelowTrace(events_idx)
                timestamps1 = timestamps'/app.UI.settings.columns+app.UI.settings.channels_relative_offset(app.UI.channelOrder);
                xdata3 = ones(3,1)*timestamps1(:)';

                ydata3 = zeros(length(timestamps),1)-app.UI.channelOffset(app.UI.channelOrder);
                ydata3 = [-app.UI.settings.columns_height/2;app.UI.settings.columns_height/2;nan]+ydata3(:)';

                line(xdata3(:),ydata3(:),'Marker','none','LineStyle','-','color',clr, 'HitTest','off','linewidth',linewidth);
            else
                line([1;1]*timestamps,ydata2*ones(1,numel(timestamps)),'Marker','none','LineStyle','-','color',clr, 'HitTest','off','linewidth',linewidth);

            end
        end
    end

    function plotTimeseriesData(timeserieName,t1,t2,colorIn,linewidth)
        % Plot time series
        idx = app.data.timeseries.(timeserieName).timestamps>=t1 & app.data.timeseries.(timeserieName).timestamps<=t2;
        if any(idx)
            switch app.UI.settings.timeseries.(timeserieName).range
                case 'Full trace'
                    lowerBoundary = app.UI.settings.timeseries.(timeserieName).lowerBoundary(app.UI.settings.timeseries.(timeserieName).channels);
                    upperBoundary = app.UI.settings.timeseries.(timeserieName).upperBoundary(app.UI.settings.timeseries.(timeserieName).channels);
                case 'Window'
                    lowerBoundary = min(app.data.timeseries.(timeserieName).data(idx,app.UI.settings.timeseries.(timeserieName).channels));
                    upperBoundary = max(app.data.timeseries.(timeserieName).data(idx,app.UI.settings.timeseries.(timeserieName).channels));
                case 'Custom'
                    lowerBoundary = app.UI.settings.timeseries.(timeserieName).custom(1);
                    upperBoundary = app.UI.settings.timeseries.(timeserieName).custom(2);
            end
            if length(app.UI.settings.timeseries.(timeserieName).channels)>1
                colorIn_map = (colorIn' * linspace(0.7,1,length(app.UI.settings.timeseries.(timeserieName).channels)))';
                for i_channels = 1:length(app.UI.settings.timeseries.(timeserieName).channels)
                    lowerBoundary1 = lowerBoundary(i_channels);
                    upperBoundary1 = upperBoundary(i_channels);
                    line(app.data.timeseries.(timeserieName).timestamps(idx)-t1,(app.data.timeseries.(timeserieName).data(idx,app.UI.settings.timeseries.(timeserieName).channels(i_channels)) - lowerBoundary1)./(upperBoundary1-lowerBoundary1),'color',colorIn_map(i_channels,:), 'HitTest','off','linewidth',linewidth,'LineStyle','none','Marker','*');
                    if isfield(app.data.timeseries.(timeserieName),'channelNames') && length(app.data.timeseries.(timeserieName).channelNames)>=i_channels
                        addLegend([timeserieName,': ', app.data.timeseries.(timeserieName).channelNames{app.UI.settings.timeseries.(timeserieName).channels(i_channels)}],colorIn_map(i_channels,:));
                    end
                end
                if ~isfield(app.data.timeseries.(timeserieName),'channelNames')
                    addLegend(timeserieName,colorIn);
                end
            else
                line(app.data.timeseries.(timeserieName).timestamps(idx)-t1,(app.data.timeseries.(timeserieName).data(idx,app.UI.settings.timeseries.(timeserieName).channels) - lowerBoundary)./(upperBoundary-lowerBoundary),'color',colorIn, 'HitTest','off','linewidth',linewidth,'LineStyle','none','Marker','*');
                addLegend(timeserieName,colorIn);
            end

        end
    end

    function plotTrials(t1,t2)
        % Plot trials
        intervals = [app.data.behavior.(app.UI.settings.behaviorData).trials.(app.UI.settings.trialsData).start,app.data.behavior.(app.UI.settings.behaviorData).trials.(app.UI.settings.trialsData).end];
        idx = (intervals(:,1)<t2 & intervals(:,2)>t1);
        patch_range = app.UI.dataRange.trials;
        if any(idx)
            intervals = intervals(idx,:)-t1;
            intervals(intervals<0) = 0; intervals(intervals>t2-t1) = t2-t1;
            p1 = patch(double([intervals,flip(intervals,2)])',[patch_range(1);patch_range(1);patch_range(2);patch_range(2)]*ones(1,size(intervals,1)),'g','EdgeColor','g','HitTest','off');
            alpha(p1,0.3);
            text(intervals(:,1),patch_range(2)*ones(1,size(intervals,1)),strcat({' Trial '}, num2str(find(idx))),'FontWeight', 'Bold','Color',app.UI.settings.primaryColor,'margin',0.1,'VerticalAlignment', 'top')
        end
    end

    function plotSpectrogram
        if ismember(app.UI.settings.spectrogram.channel,app.UI.channelOrder)
            spectrogram_range = app.UI.dataRange.spectrogram;
            window = app.UI.settings.spectrogram.window;
            freq_range = app.UI.settings.spectrogram.freq_range;
            y_ticks = app.UI.settings.spectrogram.y_ticks;

            [s, ~, t] = spectrogram(app.ephys.traces(:,app.UI.settings.spectrogram.channel)*5, round(app.ephys.sr*app.UI.settings.spectrogram.window) ,round(app.ephys.sr*app.UI.settings.spectrogram.window*0.95), app.UI.settings.spectrogram.freq_range, app.ephys.sr);
            multiplier = [0:size(s,1)-1]/(size(s,1)-1)*diff(spectrogram_range)+spectrogram_range(1);

            scaling = 200;
            axis_labels = interp1(freq_range,multiplier,y_ticks);
            image(app.UI.plot_axis1,'XData',t,'YData',multiplier,'CData',scaling*log10(abs(s)), 'HitTest','off');
            text(app.UI.plot_axis1,t(1)*ones(size(y_ticks)),axis_labels,num2str(y_ticks(:)),'FontWeight', 'Bold','color',app.UI.settings.primaryColor,'margin',1, 'HitTest','off','HorizontalAlignment','left','BackgroundColor',[0 0 0 0.5]);
            if ismember(app.UI.settings.spectrogram.channel,app.UI.channelOrder)
                highlightTraces(app.UI.settings.spectrogram.channel,'m')
            end
        end
    end

    function plotInstantaneousMetrics
        if app.int_gt_0(app.UI.settings.instantaneousMetrics.lowerBand,app.ephys.sr) && app.int_gt_0(app.UI.settings.instantaneousMetrics.higherBand,app.ephys.sr)
            return
        elseif app.int_gt_0(app.UI.settings.instantaneousMetrics.lowerBand,app.ephys.sr) && ~app.int_gt_0(app.UI.settings.instantaneousMetrics.higherBand,app.ephys.sr)
            filtered = ce.processing.butterworthZeroPhase(app.ephys.raw(:,app.UI.settings.instantaneousMetrics.channel),3, app.UI.settings.instantaneousMetrics.higherBand/(app.ephys.sr/2), 'low');
        elseif app.int_gt_0(app.UI.settings.instantaneousMetrics.higherBand,app.ephys.sr) && ~app.int_gt_0(app.UI.settings.instantaneousMetrics.lowerBand,app.ephys.sr)
            filtered = ce.processing.butterworthZeroPhase(app.ephys.raw(:,app.UI.settings.instantaneousMetrics.channel),3, app.UI.settings.instantaneousMetrics.lowerBand/(app.ephys.sr/2), 'high');
        else
            filtered = ce.processing.butterworthZeroPhase(app.ephys.raw(:,app.UI.settings.instantaneousMetrics.channel),3, [app.UI.settings.instantaneousMetrics.lowerBand,app.UI.settings.instantaneousMetrics.higherBand]/(app.ephys.sr/2), 'bandpass');
        end
        filtered = filtered';

        timestamps = [1:length(filtered)]/app.ephys.sr;

        % Compute instantaneous phase and amplitude
        h = hilbert(filtered);
        phase = angle(h);
        amplitude = abs(h);
        unwrapped = unwrap(phase);

        % Compute instantaneous frequency
%         frequency = diff(medfilt1(unwrapped,12*16))./diff(timestamps)/(2*pi);
        frequency = diff(unwrapped)./diff(timestamps)/(2*pi);

        dataRange = diff(app.UI.dataRange.instantaneousMetrics)/(app.UI.settings.instantaneousMetrics.showSignal+app.UI.settings.instantaneousMetrics.showPower+app.UI.settings.instantaneousMetrics.showPhase+0.001);

        k = (app.UI.settings.instantaneousMetrics.showSignal+app.UI.settings.instantaneousMetrics.showPower+app.UI.settings.instantaneousMetrics.showPhase);
        addLegend('Instantaneous metrics');
        k = k-1;
        filtered = ((filtered-min(filtered))/(max(filtered)-min(filtered)))*dataRange+app.UI.dataRange.instantaneousMetrics(1)+dataRange*k+0.001;
        if app.UI.settings.instantaneousMetrics.showSignal
            line(timestamps, filtered,'Marker','none','LineStyle','-','color','m', 'HitTest','off','linewidth',1);
            addLegend('Filtered trace',[1 0 1]);
            k = k-1;
        end

%         if UI.settings.instantaneousMetrics.showFrequency
%             frequency = (frequency/max(frequency))*dataRange+UI.dataRange.instantaneousMetrics(1)+dataRange*k+0.001;
%             line(timestamps(1:end-1), frequency,'Marker','none','LineStyle','-','color','g', 'HitTest','off','linewidth',1);
%             addLegend('Frequency',[0 1 0]);
%             k = k-1;
%         end
        if app.UI.settings.instantaneousMetrics.showPower
            amplitude = (amplitude/max(amplitude))*dataRange+app.UI.dataRange.instantaneousMetrics(1)+dataRange*k+0.001;
            line(timestamps, amplitude,'Marker','none','LineStyle','-','color','r', 'HitTest','off','linewidth',1);
            addLegend('Amplitude',[1 0 0]);
            k = k-1;
        end

        if app.UI.settings.instantaneousMetrics.showPhase
            phase = ((phase+pi)/(2*pi))*dataRange+app.UI.dataRange.instantaneousMetrics(1)+dataRange*k+0.001;
            line(timestamps, phase,'Marker','.','LineStyle','none','color','b', 'HitTest','off','linewidth',1);
            addLegend('Phase',[0 0 1]);
        end

        if ismember(app.UI.settings.instantaneousMetrics.channel,app.UI.channelOrder)
            highlightTraces(app.UI.settings.instantaneousMetrics.channel,'m')
        end
    end

    function plotRMSnoiseInset
        if ~isempty(app.UI.rmsInset) && isvalid(app.UI.rmsInset), app.UI.rmsInset.hide(); end
        if app.UI.fid.ephys == -1
            return
        end

        % Shows RMS noise in a small inset plot in the upper right corner
        if app.UI.settings.plotRMSnoise_apply_filter == 1
            rms1 = rms(app.ephys.raw); % Already in microvolts, independent of display scaling.
        elseif app.UI.settings.plotRMSnoise_apply_filter == 2
            rms1 = rms(app.ephys.traces/(app.UI.settings.scalingFactor/1000000));
        else
            if app.int_gt_0(app.UI.settings.plotRMSnoise_lowerBand,app.ephys.sr) && app.int_gt_0(app.UI.settings.plotRMSnoise_higherBand,app.ephys.sr)
                app.UI.settings.plotRMSnoise_apply_filter = false;
                app.UI.settings.plotRMSnoise_apply_filter = 1;
                app.UI.panel.RMSnoiseInset.filter.Value = 1;
                return
            elseif app.int_gt_0(app.UI.settings.plotRMSnoise_lowerBand,app.ephys.sr) && ~app.int_gt_0(app.UI.settings.plotRMSnoise_higherBand,app.ephys.sr)
                [app.UI.settings.RMSnoise_filter.b1, app.UI.settings.RMSnoise_filter.a1] = butter(3, app.UI.settings.plotRMSnoise_higherBand/(app.ephys.sr/2), 'low');
            elseif app.int_gt_0(app.UI.settings.plotRMSnoise_higherBand,app.ephys.sr) && ~app.int_gt_0(app.UI.settings.plotRMSnoise_lowerBand,app.ephys.sr)
                [app.UI.settings.RMSnoise_filter.b1, app.UI.settings.RMSnoise_filter.a1] = butter(3, app.UI.settings.plotRMSnoise_lowerBand/(app.ephys.sr/2), 'high');
            else
                [app.UI.settings.RMSnoise_filter.b1, app.UI.settings.RMSnoise_filter.a1] = butter(3, [app.UI.settings.plotRMSnoise_lowerBand,app.UI.settings.plotRMSnoise_higherBand]/(app.ephys.sr/2), 'bandpass');
            end
            rms1(app.UI.channelOrder) = rms(filtfilt(app.UI.settings.RMSnoise_filter.b1, app.UI.settings.RMSnoise_filter.a1, app.ephys.raw(:,app.UI.channelOrder)));
        end
        groups=cell(1,numel(app.UI.settings.electrodeGroupsToPlot));
        colors=zeros(numel(groups),3);
        for k=1:numel(groups)
            group=app.UI.settings.electrodeGroupsToPlot(k);
            [~,ia,~]=intersect(app.UI.channelOrder,app.UI.channels{group},'stable');
            groups{k}=app.UI.channelOrder(ia); colors(k,:)=app.UI.colors(group,:);
        end
        if isempty(app.UI.rmsInset) || ~isvalid(app.UI.rmsInset)
            app.UI.rmsInset=ce.ui.neuroscope.RmsInset(app.UI.fig,app.UI.plot_axis1,@selectQualityChannel);
        end
        app.UI.rmsInset.refresh(rms1,groups,colors,[app.UI.settings.insetRelativeWidth app.UI.settings.insetRelativeHeight]);
        app.UI.fig.CurrentAxes=app.UI.plot_axis1;
    end

    function plotTemporalStates(t1,t2)
        % Plot states
        if isfield(app.data,'states')
            if isfield(app.data.states.(app.UI.settings.statesData),'ints')
                states1  = app.data.states.(app.UI.settings.statesData).ints;
            else
                states1  = app.data.states.(app.UI.settings.statesData);
            end
            stateNames = fieldnames(states1);
            clr_states = eval([app.UI.settings.colormap,'(',num2str(numel(stateNames)),')']);
            addLegend(['States: ' app.UI.settings.statesData])
            for jj = 1:numel(stateNames)
                if size(states1.(stateNames{jj}),2) == 2 && size(states1.(stateNames{jj}),1) > 0
                    idx = (states1.(stateNames{jj})(:,1)<t2 & states1.(stateNames{jj})(:,2)>t1);
                    if any(idx)
                        statesData = states1.(stateNames{jj})(idx,:)-t1;
                        statesData(statesData<0) = 0; statesData(statesData>t2-t1) = t2-t1;
                        p1 = patch(double([statesData,flip(statesData,2)])',[app.UI.dataRange.states(1);app.UI.dataRange.states(1);app.UI.dataRange.states(2);app.UI.dataRange.states(2)]*ones(1,size(statesData,1)),clr_states(jj,:),'EdgeColor',clr_states(jj,:),'HitTest','off');
                        alpha(p1,0.3);
                        addLegend(stateNames{jj},clr_states(jj,:)*0.8);
                    else
                        addLegend(stateNames{jj},[0.5, 0.5, 0.5]);
                    end
                end
            end
        end
    end

    function viewSessionMetaData(~,~)
        % Opens the gui_session for the current session to editing metadata
        [session1,~,statusExit] = ce.ui.session.editSession(app.data.session);
        if statusExit
            app.data.session = session1;
            initData(app.basepath,app.basename);
            initTraces;
            uiresume(app.UI.fig);
        end
    end

    function openSessionDirectory(~,~)
        % opens the basepath in the file browser
        if ispc
            winopen(app.basepath);
        elseif ismac
            syscmd = ['open ', app.basepath, ' &'];
            system(syscmd);
        else
            filebrowser;
        end
    end

    function defineGroupData(~,~)
        if isfield(app.data,'cell_metrics')
            [app.data.cell_metrics,app.UI] = ce.ui.dialogs.editMetricGroups(app.data.cell_metrics,app.UI);
            % Group data
            % Filters tagged cells ('tags','groups','groundTruthClassification')
            if ~isempty(app.UI.groupData1)
                dataTypes = {'tags','groups','groundTruthClassification'};
                filter_pos = [];
                filter_neg = [];
                for jjj = 1:numel(dataTypes)
                    if isfield(app.UI.groupData1,dataTypes{jjj}) && isfield(app.UI.groupData1.(dataTypes{jjj}),'plus_filter') && any(struct2array(app.UI.groupData1.(dataTypes{jjj}).plus_filter))
                        if isfield(app.UI.groupData1,dataTypes{jjj}) && isfield(app.UI.groupData1.(dataTypes{jjj}),'plus_filter')
                            fields1 = fieldnames(app.UI.groupData1.(dataTypes{jjj}).plus_filter);
                            for jj = 1:numel(fields1)
                                if app.UI.groupData1.(dataTypes{jjj}).plus_filter.(fields1{jj}) == 1 && isfield(app.data.cell_metrics.(dataTypes{jjj}),fields1{jj})  && ~isempty(app.data.cell_metrics.(dataTypes{jjj}).(fields1{jj}))
                                    filter_pos = [filter_pos,app.data.cell_metrics.(dataTypes{jjj}).(fields1{jj})];
                                end
                            end
                        end
                    end
                    if isfield(app.UI.groupData1,dataTypes{jjj}) && isfield(app.UI.groupData1.(dataTypes{jjj}),'minus_filter') && any(struct2array(app.UI.groupData1.(dataTypes{jjj}).minus_filter))
                        if isfield(app.UI.groupData1,dataTypes{jjj}) && isfield(app.UI.groupData1.(dataTypes{jjj}),'minus_filter')
                            fields1 = fieldnames(app.UI.groupData1.(dataTypes{jjj}).minus_filter);
                            for jj = 1:numel(fields1)
                                if app.UI.groupData1.(dataTypes{jjj}).minus_filter.(fields1{jj}) == 1 && isfield(app.data.cell_metrics.(dataTypes{jjj}),fields1{jj}) && ~isempty(app.data.cell_metrics.(dataTypes{jjj}).(fields1{jj}))
                                    filter_neg = [filter_neg,app.data.cell_metrics.(dataTypes{jjj}).(fields1{jj})];
                                end
                            end
                        end
                    end
                end
                if ~isempty(filter_neg)
                    app.UI.params.subsetGroups = setdiff(app.UI.params.subsetGroups,app.UI.metricToSpike(filter_neg));
                end
                if ~isempty(filter_pos)
                    app.UI.params.subsetGroups = intersect(app.UI.params.subsetGroups,app.UI.metricToSpike(filter_pos));
                end
            else
                app.UI.params.subsetGroups = 1:app.data.spikes.numcells;
            end
        end
    end

    function AboutDialog(~,~)
        if ismac
            fig_size = [50, 50, 300, 130];
            pos_image = [20 72 268 46];
            pos_text = 110;
        else
            fig_size = [50, 50, 320, 150];
            pos_image = [20 88 268 46];
            pos_text = 110;
        end

        AboutWindow.dialog = figure('Position', fig_size,'Name','About NeuroScope2', 'MenuBar', 'None','NumberTitle','off','visible','off', 'resize', 'off'); movegui(AboutWindow.dialog,'center'), set(AboutWindow.dialog,'visible','on')
        if isdeployed
            logog_path = '';
        else
            [logog_path,~,~] = fileparts(which('CellExplorer.m'));
        end
        [img, ~, alphachannel] = imread(fullfile(logog_path,'logo_NeuroScope2.png'));
        image(img, 'AlphaData', alphachannel,'ButtonDownFcn',@openWebsite);
        AboutWindow.image = gca;
        set(AboutWindow.image,'Color','none','Units','Pixels') , hold on, axis off
        AboutWindow.image.Position = pos_image;
        text(0,pos_text,{'\bfNeuroScope2\rm - part of CellExplorer','By Peter Petersen.', 'Developed in the Buzsaki laboratory at NYU, USA.','\bf\color[rgb]{0. 0.2 0.5}https://CellExplorer.org/\rm'},'HorizontalAlignment','left','VerticalAlignment','top','ButtonDownFcn',@openWebsite, 'interpreter','tex')
    end

    function exitNeuroScope2(~,~)
    	close(app.UI.fig);
    end

    function adoptBrainstemSession(candidate,message)
        % Same route as metadata applied from the session editor: the draft changes
        % and Session > Save metadata writes it with the revision guard.
        app.data.session = candidate;
        initData(app.basepath,app.basename);
        initTraces;
        uiresume(app.UI.fig);
        MsgLog([message,' Use Session > Save metadata to write the session file.'],1); % no message box; see ce.ui.brainstem.addMenu
    end

    function toggleDatasetRow(table,names,selected)
        % Keyboard toggles use the same state transitions as table edits.
        if isempty(names), return; end
        row=find(strcmp(names,selected),1);
        if isempty(row), row=1; end
        value=~logical(table.Data{row,3});
        table.Data{row,3}=value;
        table.CellEditCallback(table,struct('Indices',[row 3],'EditData',value));
    end

    function keyPress(~, event)
        % Handles keyboard shortcuts
        app.UI.settings.stream = false;

        if isempty(event.Modifier)

            switch event.Key
                case 'rightarrow'
                    advance(0.25)
                case 'leftarrow'
                    back(0.25)
                case 'm'
                    % Hide/show menubar
                    ShowHideMenu
                case 'q'
                    increaseWindowsSize
                case 'a'
                    decreaseWindowsSize
                case 'g'
                    goToTimestamp
                case 's'
                    toggleSpikes
                case 'e'
                    if isfield(app.UI.data.detectecFiles,'events')
                        toggleDatasetRow(app.UI.table.events_data,app.UI.data.detectecFiles.events,app.UI.settings.eventData);
                    end
                case 't'
                    if isfield(app.UI.data.detectecFiles,'timeseries')
                        selected=app.UI.settings.timeseriesData;
                        if isfield(app.UI.settings,'timeserieData'), selected=app.UI.settings.timeserieData; end
                        toggleDatasetRow(app.UI.table.timeseries_data,app.UI.data.detectecFiles.timeseries,selected);
                    end
                case 'numpad0'
                    app.UI.t0 = 0;
                    uiresume(app.UI.fig);
                case 'decimal'
                    app.UI.t0 = app.UI.t_total-app.UI.settings.windowDuration;
                    uiresume(app.UI.fig);
                case 'backspace'
                    if numel(app.UI.t0_track)>1
                        app.UI.t0_track(end) = [];
                    end
                    app.UI.track = false;
                    app.UI.t0 = app.UI.t0_track(end);
                    uiresume(app.UI.fig);
                case 'uparrow'
                    increaseAmplitude
                case 'downarrow'
                    decreaseAmplitude
                case 'c'
                    answer = inputdlg('Provide channels to highlight','Highlighting');
                    if ~isempty(answer) & isnumeric(str2num(answer{1})) & all(str2num(answer{1})>0)
                        highlightTraces(str2num(answer{1}),[]);
                    end
                case 'h'
                    HelpDialog
                case 'period'
                    nextEvent
                case 'comma'
                    previousEvent
                case 'f'
                    flagEvent
                case 'l'
                    addEvent
                case 'slash'
                    randomEvent
                case 'control'
                    app.UI.settings.normalClick = false;
            end

        elseif strcmp(event.Modifier,'shift')

            switch event.Key
                case 'space'
                    streamData
                case 'rightarrow'
                    advance(1)
                case 'leftarrow'
                    back(1)
                case 'period'
                    nextPowerEvent
                case 'comma'
                    previousPowerEvent
                case 'slash'
                    maxPowerEvent
                case 'l'
                    minPowerEvent
                case 'f'
                    flagEvent
            end

        elseif strcmp(event.Modifier,'control')

            app.UI.settings.normalClick = false;
            switch event.Key
                case 'space'
                    streamData_end_of_file
            end

        elseif strcmp(event.Modifier,'alt')

            switch event.Key
                case 'rightarrow'
                    advance(0.1)
                case 'leftarrow'
                    back(0.1)
            end

        end
    end

    function keyRelease(~, event)
        if strcmp(event.Key,'control')
            app.UI.settings.normalClick = true;
        end
    end

    function setChannelOrder(src,~)
        app.UI.menu.display.channelOrder.option(app.UI.settings.channelOrder).Checked = 'off';
        app.UI.settings.channelOrder = src.Position;
        app.UI.menu.display.channelOrder.option(app.UI.settings.channelOrder).Checked = 'on';
        initTraces
        uiresume(app.UI.fig);
    end

    function ShowChannelNumbers(~,~)
        app.UI.settings.showChannelNumbers = ~app.UI.settings.showChannelNumbers;
        if app.UI.settings.showChannelNumbers
            app.UI.menu.display.showChannelNumbers.Checked = 'on';
        else
            app.UI.menu.display.showChannelNumbers.Checked = 'off';
        end
        initTraces
        resetZoom
        uiresume(app.UI.fig);
    end

    function setStickySelection(~,~)
        app.UI.settings.stickySelection = ~app.UI.settings.stickySelection;
        if app.UI.settings.stickySelection
            app.UI.menu.display.stickySelection.Checked = 'on';
        else
            app.UI.menu.display.stickySelection.Checked = 'off';
        end
    end

    function resetZoomOnNavigation(~,~)
        app.UI.settings.resetZoomOnNavigation = ~app.UI.settings.resetZoomOnNavigation;
        if app.UI.settings.resetZoomOnNavigation
            app.UI.menu.display.resetZoomOnNavigation.Checked = 'on';
        else
            app.UI.menu.display.resetZoomOnNavigation.Checked = 'off';
        end
    end

    function showScalebar(~,~)
        app.UI.settings.showScalebar = ~app.UI.settings.showScalebar;
        if app.UI.settings.showScalebar
            app.UI.menu.display.showScalebar.Checked = 'on';
        else
            app.UI.menu.display.showScalebar.Checked = 'off';
        end
        uiresume(app.UI.fig);
    end

    function showTimeScalebar(~,~)
        app.UI.settings.showTimeScalebar = ~app.UI.settings.showTimeScalebar;
        if app.UI.settings.showTimeScalebar
            app.UI.menu.display.showTimeScalebar.Checked = 'on';
        else
            app.UI.menu.display.showTimeScalebar.Checked = 'off';
        end
        uiresume(app.UI.fig);
    end

    function narrowPadding(~,~)
        app.UI.settings.narrowPadding = ~app.UI.settings.narrowPadding;
        if app.UI.settings.narrowPadding
            app.UI.settings.ephys_padding = 0.015;
            app.UI.menu.display.narrowPadding.Checked = 'on';
        else
            app.UI.settings.ephys_padding = 0.05;
            app.UI.menu.display.narrowPadding.Checked = 'off';
        end
        initTraces
        uiresume(app.UI.fig);
    end

    function plotStyleDynamicRange(~,~)
        app.UI.settings.plotStyleDynamicRange = ~app.UI.settings.plotStyleDynamicRange;
        if app.UI.settings.plotStyleDynamicRange
            app.UI.menu.display.plotStyleDynamicRange.Checked = 'on';
        else
            app.UI.menu.display.plotStyleDynamicRange.Checked = 'off';
        end
        uiresume(app.UI.fig);
    end

    function detectedEventsBelowTrace(~,~)
        app.UI.settings.detectedEventsBelowTrace = ~app.UI.settings.detectedEventsBelowTrace;
        if app.UI.settings.detectedEventsBelowTrace
            app.UI.menu.display.detectedEventsBelowTrace.Checked = 'on';
        else
            app.UI.menu.display.detectedEventsBelowTrace.Checked = 'off';
        end
        initTraces
        uiresume(app.UI.fig);
    end

    function detectedSpikesBelowTrace(~,~)
        app.UI.settings.detectedSpikesBelowTrace = ~app.UI.settings.detectedSpikesBelowTrace;
        if app.UI.settings.detectedSpikesBelowTrace
            app.UI.menu.display.detectedSpikesBelowTrace.Checked = 'on';
        else
            app.UI.menu.display.detectedSpikesBelowTrace.Checked = 'off';
        end
        initTraces
        uiresume(app.UI.fig);
    end

    function detectedSpikesPolarity(~,~)
        app.UI.settings.spikesDetectionPolarity = ~app.UI.settings.spikesDetectionPolarity;
        if app.UI.settings.spikesDetectionPolarity
            app.UI.menu.display.spikesDetectionPolarity.Checked = 'on';
        else
            app.UI.menu.display.spikesDetectionPolarity.Checked = 'off';
        end
        initTraces
        uiresume(app.UI.fig);
    end

    function showDetectedSpikeWaveforms(~,~)
        app.UI.settings.showDetectedSpikeWaveforms = ~app.UI.settings.showDetectedSpikeWaveforms;
        if app.UI.settings.showDetectedSpikeWaveforms && isfield(app.data.session.extracellular,'chanCoords')
            app.UI.menu.display.showDetectedSpikeWaveforms.Checked = 'on';
        elseif app.UI.settings.showDetectedSpikeWaveforms
            app.UI.menu.display.showDetectedSpikeWaveforms.Checked = 'off';
            app.UI.settings.showDetectedSpikeWaveforms = false;
            MsgLog('ChanCoords have not been defined for this session',4)
        else
            app.UI.menu.display.showDetectedSpikeWaveforms.Checked = 'off';
        end

        initTraces
        uiresume(app.UI.fig);
    end

    function toggleColorDetectedSpikesByWidth(~,~)
        app.UI.settings.colorDetectedSpikesByWidth = ~app.UI.settings.colorDetectedSpikesByWidth;

        if app.UI.settings.colorDetectedSpikesByWidth
            answer = inputdlg('Max trough-to-peak of interneurons (ms)','Waveform width boundary', [1 50],{num2str(app.UI.settings.interneuronMaxWidth)});
            if ~isempty(answer) && isnumeric(str2num(answer{1})) && str2num(answer{1}) > 0
                app.UI.settings.interneuronMaxWidth = str2num(answer{1});
                app.UI.menu.display.colorDetectedSpikesByWidth.Checked = 'on';
                app.UI.settings.showDetectedSpikeWaveforms = true;
                app.UI.menu.display.showDetectedSpikeWaveforms.Checked = 'on';
            else
                app.UI.settings.colorDetectedSpikesByWidth = false;
                app.UI.menu.display.colorDetectedSpikesByWidth.Checked = 'off';
            end
        else
            app.UI.menu.display.colorDetectedSpikesByWidth.Checked = 'off';
        end
        initTraces
        uiresume(app.UI.fig);
    end

    function showDetectedSpikesPCAspace(~,~)
        app.UI.settings.showDetectedSpikesPCAspace = ~app.UI.settings.showDetectedSpikesPCAspace;
        if app.UI.settings.showDetectedSpikesPCAspace
            app.UI.menu.display.showDetectedSpikesPCAspace.Checked = 'on';
        else
            app.UI.menu.display.showDetectedSpikesPCAspace.Checked = 'off';
        end
        initTraces
        uiresume(app.UI.fig);
    end

    function showDetectedSpikesAmplitudeDistribution(~,~)
        app.UI.settings.showDetectedSpikesAmplitudeDistribution = ~app.UI.settings.showDetectedSpikesAmplitudeDistribution;
        if app.UI.settings.showDetectedSpikesAmplitudeDistribution
            app.UI.menu.display.showDetectedSpikesAmplitudeDistribution.Checked = 'on';
        else
            app.UI.menu.display.showDetectedSpikesAmplitudeDistribution.Checked = 'off';
        end
        initTraces
        uiresume(app.UI.fig);
    end

    function showDetectedSpikesCountAcrossChannels(~,~)
        app.UI.settings.showDetectedSpikesCountAcrossChannels = ~app.UI.settings.showDetectedSpikesCountAcrossChannels;
        if app.UI.settings.showDetectedSpikesCountAcrossChannels
            app.UI.menu.display.showDetectedSpikesCountAcrossChannels.Checked = 'on';
        else
            app.UI.menu.display.showDetectedSpikesCountAcrossChannels.Checked = 'off';
        end
        initTraces
        uiresume(app.UI.fig);
    end




    function showDetectedSpikesPopulationRate(~,~)
        app.UI.settings.showDetectedSpikesPopulationRate = ~app.UI.settings.showDetectedSpikesPopulationRate;
        if app.UI.settings.showDetectedSpikesPopulationRate
            app.UI.menu.display.showDetectedSpikesPopulationRate.Checked = 'on';
        else
            app.UI.menu.display.showDetectedSpikesPopulationRate.Checked = 'off';
        end
        initTraces
        uiresume(app.UI.fig);
    end

    function toggleRMSnoiseInset(~,~)
        if app.UI.panel.RMSnoiseInset.showRMSnoiseInset.Value == 1
            app.UI.settings.plotRMSnoiseInset = true;
            app.UI.qualityControls.showInset.Value=0;
            if ~isempty(app.UI.activityInset) && isvalid(app.UI.activityInset), app.UI.activityInset.hide(); end
        else
            app.UI.settings.plotRMSnoiseInset = false;
            if ~isempty(app.UI.rmsInset) && isvalid(app.UI.rmsInset), app.UI.rmsInset.hide(); end
        end
        app.UI.settings.plotRMSnoise_apply_filter = app.UI.panel.RMSnoiseInset.filter.Value;
        if app.UI.panel.RMSnoiseInset.filter.Value == 3
            app.UI.settings.plotRMSnoise_lowerBand = str2num(app.UI.panel.RMSnoiseInset.lowerBand.String);
            app.UI.settings.plotRMSnoise_higherBand = str2num(app.UI.panel.RMSnoiseInset.higherBand.String);
        end

        uiresume(app.UI.fig);
    end

    function toggleInstantaneousMetrics(~,~)
        numeric_gt_0 = @(n) ~isempty(n) && isnumeric(n) && (n > 0); % numeric and greater than 0
        numeric_gt_oe_0 = @(n) ~isempty(n) && isnumeric(n) && (n >= 0); % Numeric and greater than or equal to 0

        if app.UI.panel.instantaneousMetrics.showPower.Value == 1
            app.UI.settings.instantaneousMetrics.showPower = true;
        else
            app.UI.settings.instantaneousMetrics.showPower = false;
        end

        if app.UI.panel.instantaneousMetrics.showSignal.Value == 1
            app.UI.settings.instantaneousMetrics.showSignal = true;
        else
            app.UI.settings.instantaneousMetrics.showSignal = false;
        end

        if app.UI.panel.instantaneousMetrics.showPhase.Value == 1
            app.UI.settings.instantaneousMetrics.showPhase = true;
        else
            app.UI.settings.instantaneousMetrics.showPhase = false;
        end

        % Channel to use
        channelnumber = str2num(app.UI.panel.instantaneousMetrics.channel.String);
        if isnumeric(channelnumber) && channelnumber>0 && channelnumber<=app.data.session.extracellular.nChannels
            app.UI.settings.instantaneousMetrics.channel = channelnumber;
            app.UI.settings.instantaneousMetrics.show = true;
        else
            app.UI.settings.instantaneousMetrics.show = false;
            MsgLog('The channel is not valid',4);
        end

        if app.UI.settings.instantaneousMetrics.showPower || app.UI.settings.instantaneousMetrics.showSignal || app.UI.settings.instantaneousMetrics.showPhase
            app.UI.settings.instantaneousMetrics.show = true;
        else
            app.UI.settings.instantaneousMetrics.show = false;
        end

        % Frequency range and step size
        app.UI.settings.instantaneousMetrics.lowerBand = str2num(app.UI.panel.instantaneousMetrics.lowerBand.String);
        app.UI.settings.instantaneousMetrics.higherBand = str2num(app.UI.panel.instantaneousMetrics.higherBand.String);

        initTraces
        uiresume(app.UI.fig);
    end

    function togglePlayAudio(~,~)
        app.UI.settings.stream = false;
        gain_values = [1,2,5,10,20];
        app.UI.settings.audioGain = gain_values(app.UI.panel.audio.gain.Value);

        [channel_out_left,channel_valid_left] = validate_channel(app.UI.panel.audio.leftChannel.String);
        if ~channel_valid_left
            app.UI.panel.audio.leftChannel.String = num2str(channel_out_left);
        end

        [channel_out_right,channel_valid_right] = validate_channel(app.UI.panel.audio.rightChannel.String);
        if ~channel_valid_right
            app.UI.panel.audio.leftChannel.String = num2str(channel_out_right);
        end

        app.UI.settings.audioChannels = [channel_out_left,channel_out_right];

        if app.UI.panel.audio.playAudio.Value == 1
            if ~isempty(app.UI.settings.audioChannels)
                initAudioDeviceWriter
                app.UI.settings.audioPlay = true;
            else
                app.UI.panel.audio.playAudio.Value = 0;
                app.UI.settings.audioPlay = false;
                MsgLog('Please set audio channels first',4);
            end
        else
            app.UI.settings.audioPlay = false;
        end
    end

    function show_CSD(~,~)
        if app.UI.panel.csd.showCSD.Value == 1
            app.UI.settings.CSD.show = true;
        else
            app.UI.settings.CSD.show = false;
        end
        uiresume(app.UI.fig);
    end

    function removeDC(~,~)
        app.UI.settings.removeDC = ~app.UI.settings.removeDC;
        if app.UI.settings.removeDC
            app.UI.menu.display.removeDC.Checked = 'on';
        else
            app.UI.menu.display.removeDC.Checked = 'off';
        end
        uiresume(app.UI.fig);
    end

    function medianFilter(~,~)
        app.UI.settings.medianFilter = ~app.UI.settings.medianFilter;
        if app.UI.settings.medianFilter
            app.UI.menu.display.medianFilter.Checked = 'on';
        else
            app.UI.menu.display.medianFilter.Checked = 'off';
        end
        uiresume(app.UI.fig);
    end

    function ShowHideMenu(~,~)
        % Hide/show menubar
        if app.UI.settings.displayMenu == 0
            set(app.UI.fig, 'MenuBar', 'figure')
            app.UI.settings.displayMenu = 1;
            app.UI.menu.display.showHideMenu.Checked = 'On';
            fieldmenus = fieldnames(app.UI.menu);
            fieldmenus(strcmpi(fieldmenus,'NeuroScope2')) = [];
            for i = 1:numel(fieldmenus)
                app.UI.menu.(fieldmenus{i}).topMenu.Visible = 'off';
            end
            MsgLog('Regular MATLAB menubar shown. Press M to regain the NeuroScope2 menubar',2);
        else
            set(app.UI.fig, 'MenuBar', 'None')
            app.UI.settings.displayMenu = 0;
            app.UI.menu.display.showHideMenu.Checked = 'Off';
            fieldmenus = fieldnames(app.UI.menu);
            for i = 1:numel(fieldmenus)
                app.UI.menu.(fieldmenus{i}).topMenu.Visible = 'on';
            end
        end
    end

    function HelpDialog(~,~)
        if ismac; scs  = 'Cmd + '; else; scs  = 'Ctrl + '; end
        shortcutList = {
            '','<html><b>Mouse actions</b></html>';
            'Left mouse button','Pan traces';
            'Right mouse button','Rubber band tool for zooming and measurements';
            'Middle button','Highlight ephys trace';
            'Middle button+shift','Highlight unit spike raster';
            'Double click','Reset zoom';
            'Scroll in','Zoom in';
            'Scroll out','Zoom out';

            '   ','';
            '','<html><b>Navigation</b></html>';
            '> (right arrow)','Forward in time (quarter window length)';
            '< (left arrow)','Backward in time (quarter window length)';
            'shift + > (right arrow)','Forward in time (full window length)';
            'shift + < (left arrow)','Backward in time (full window length)';
            'alt + > (right arrow)','Forward in time (a tenth window length)';
            'alt + < (left arrow)','Backward in time (a tenth window length)';
            'G','Go to timestamp';
            'Numpad0','Go to t = 0s';
            'Backspace','Go to previous time point';

            '   ','';
            '','<html><b>Display settings</b></html>';
            [char(94) ' (up arrow)'],'increase ephys amplitude';
            'v (down arrow)','Decrease ephys amplitude';
            'Q','Increase window duration';
            'A','Decrease window duration';
            'C','Highlight ephys channel(s)';

            '   ','';
            '','<html><b>Data streaming</b></html>';
            'shift + space','Stream data from current time';
            'ctrl + space','Stream data from end of file';

            '   ','';
            '','<html><b>Mat files</b></html>';
            'S','Toggle spikes';
            'E','Toggle events';
            'T','Toggle timeseries';
            '. (dot)','Go to next event';
            ', (comma)','Go to previous event';
            '/ (slash/period)','Go to random event';
            'F','Flag event';
            'L','Add/delete events';

            '   ','';
            '','<html><b>Other shortcuts</b></html>';
            'H','View mouse and keyboard shortcuts (this page)';
            [scs,'O'],'Open session from file';
            [scs,'C'],'Open the file directory of the current session';
            [scs,'D'],'Opens session from the Buzsaki lab database';
            [scs,'V'],'Visit the CellExplorer website in your browser';
            '',''; '','<html><b>Visit the CellExplorer website for further help and documentation</html></b>'; };
        if ismac
            dimensions = [450,(size(shortcutList,1)+1)*17.5];
        else
            dimensions = [450,(size(shortcutList,1)+1)*18.5];
        end
        HelpWindow.dialog = figure('Position', [300, 300, dimensions(1), dimensions(2)],'Name','Mouse and keyboard shortcuts', 'MenuBar', 'None','NumberTitle','off','visible','off'); movegui(HelpWindow.dialog,'center'), set(HelpWindow.dialog,'visible','on')
        HelpWindow.sessionList = uitable(HelpWindow.dialog,'Data',shortcutList,'Position',[1, 1, dimensions(1)-1, dimensions(2)-1],'ColumnWidth',{100 345},'columnname',{'Shortcut','Action'},'RowName',[],'ColumnEditable',[false false],'Units','normalized');
    end


    function streamDataButtons
        if ~app.UI.settings.stream
            streamData
        else
            app.UI.settings.stream = false;
        end
    end

    function streamDataButtons2
        if ~app.UI.settings.stream
            streamData_end_of_file
        else
            app.UI.settings.stream = false;
        end
    end

    function streamData
        % Streams  data from t0, updating traces twice per window duration (UI.settings.replayRefreshInterval)
        if ~app.UI.settings.stream
            app.UI.settings.stream = true;
            app.UI.settings.fileRead = 'bof';
            app.UI.buttons.play1.String = [char(9646) char(9646)];
            app.UI.elements.lower.performance.String = '  Streaming...';
            n_streaming = 0;
            if app.UI.settings.audioPlay
            	app.UI.settings.playAudioFirst = true;
            else
                app.UI.settings.playAudioFirst = false;
            end
            streamToc = 0;
            streamToc_extra = 0;

            while app.UI.settings.stream
                streamTic = tic;
                if streamToc > app.UI.settings.windowDuration*app.UI.settings.replayRefreshInterval || streamToc == 0
                    replayRefreshInterval = 1;
                else
                    replayRefreshInterval = app.UI.settings.replayRefreshInterval;
                end

                app.UI.t0 = app.UI.t0+replayRefreshInterval*app.UI.settings.windowDuration;
                app.UI.t0 = max([0,min([app.UI.t0,app.UI.t_total-app.UI.settings.windowDuration])]);
                if ~ishandle(app.UI.fig) ||  (app.UI.fid.ephys == -1 && app.UI.settings.plotStyle ~= 4)
                    return
                end

                % playAudioWithTrace
                if app.UI.settings.audioPlay && n_streaming == 0
                    samples = 1:round(app.UI.settings.replayRefreshInterval*app.ephys.nSamples);
                    if all(ismember(app.UI.settings.audioChannels,app.UI.channelOrder))
                        app.deviceWriter(app.UI.settings.audioGain*app.ephys.traces(samples,app.UI.settings.audioChannels));
                    elseif sum(ismember(app.UI.settings.audioChannels,app.UI.channelOrder))>0 && length(app.UI.settings.audioChannels)==2
                        audioChannels = app.UI.settings.audioChannels(ismember(app.UI.settings.audioChannels,app.UI.channelOrder));
                        app.deviceWriter(app.UI.settings.audioGain*app.ephys.traces(samples,[audioChannels,audioChannels]));
                    end
                end

                if app.UI.settings.playAudioFirst
                    load_ephys_data
                end

                % playAudioWithTrace
                if app.UI.settings.audioPlay
                    samples = 1:round(replayRefreshInterval*app.ephys.nSamples);
                    if all(ismember(app.UI.settings.audioChannels,app.UI.channelOrder))
                        app.deviceWriter(app.UI.settings.audioGain*app.ephys.traces(samples,app.UI.settings.audioChannels));
                    elseif sum(ismember(app.UI.settings.audioChannels,app.UI.channelOrder))>0 && length(app.UI.settings.audioChannels)==2
                        audioChannels = app.UI.settings.audioChannels(ismember(app.UI.settings.audioChannels,app.UI.channelOrder));
                        app.deviceWriter(app.UI.settings.audioGain*app.ephys.traces(samples,[audioChannels,audioChannels]));
                    end
                    app.UI.settings.deviceWriterActive = true;
                    n_streaming = n_streaming+1;
                end

                plotData

                if app.UI.settings.audioPlay
                    audioChannels = app.UI.settings.audioChannels(ismember(app.UI.settings.audioChannels,app.UI.channelOrder));
                    highlightTraces(audioChannels,app.UI.settings.primaryColor);
                end

                % Updating UI text and slider
                app.UI.elements.lower.time.String = num2str(app.UI.t0);
                setTimeText(app.UI.t0)
                app.UI.streamingText = text(app.UI.plot_axis1,app.UI.settings.windowDuration/2,1,['Streaming: ', num2str(app.UI.settings.windowDuration*replayRefreshInterval),' sec intervals'],'FontWeight', 'Bold','VerticalAlignment', 'top','HorizontalAlignment','center','color',app.UI.settings.primaryColor,'HitTest','off');


                drawnow
                streamToc = toc(streamTic)-min([0,streamToc_extra]);

                if app.UI.settings.windowDuration*replayRefreshInterval-streamToc > 0
                    pauseBins = ones(1,10) * 0.1 * (app.UI.settings.windowDuration*replayRefreshInterval-streamToc);
                else
                    pauseBins = [];
                end

                if ~isempty(pauseBins)
                    for i = 1:numel(pauseBins)
                        if app.UI.settings.stream
                            pause(pauseBins(i))
                        end
                    end
                end

                if app.UI.t0 == app.UI.t_total-app.UI.settings.windowDuration
                    app.UI.settings.stream = false;
                end

                streamToc_extra = app.UI.settings.windowDuration*replayRefreshInterval-toc(streamTic);
            end
            app.UI.elements.lower.performance.String = '';
        end
        app.UI.settings.fileRead = 'bof';
        if ishandle(app.UI.streamingText)
            delete(app.UI.streamingText)
        end

        if app.UI.t0 == app.UI.t_total-app.UI.settings.windowDuration
            app.UI.streamingText = text(app.UI.plot_axis1,app.UI.settings.windowDuration/2,1,'Streaming stopped: End of file','FontWeight', 'Bold','VerticalAlignment', 'top','HorizontalAlignment','center','color',app.UI.settings.primaryColor,'HitTest','off');
        end

        app.UI.buttons.play1.String = char(9654);
        app.UI.buttons.play2.String = [char(9655) char(9654)];
        if app.UI.settings.audioPlay
            release(app.deviceWriter)
            app.UI.settings.deviceWriterActive = false;
            app.UI.settings.playAudioFirst = false;
        end
    end

    function streamData_end_of_file
        % Stream from the end of the file, updating twice per window duration
        if ~app.UI.settings.stream
            app.UI.settings.stream = true;
            app.UI.settings.fileRead = 'eof';
            app.sliderMovedManually = false;
            app.UI.elements.lower.slider.Value = 100;
            while app.UI.settings.stream
                app.UI.t0 = app.UI.t_total-app.UI.settings.windowDuration;
                if ~ishandle(app.UI.fig)
                    return
                end
                plotData
                app.UI.streamingText = text(app.UI.plot_axis1,app.UI.settings.windowDuration/2,1,'Streaming: end of file','FontWeight', 'Bold','VerticalAlignment', 'top','HorizontalAlignment','center','color',app.UI.settings.primaryColor,'HitTest','off');
                app.UI.buttons.play2.String = [char(9646) char(9646)];
                for i = 1:10
                    if app.UI.settings.stream
                        pause(0.05*app.UI.settings.windowDuration)
                    end
                end
            end
        end
        app.UI.settings.fileRead = 'bof';
        if ishandle(app.UI.streamingText)
            delete(app.UI.streamingText)
        end
        app.UI.buttons.play1.String = char(9654);
        app.UI.buttons.play2.String = [char(9655) char(9654)];
    end

    function streamData_to_video(parameters)
        % parameters
        %  .profile
        %  .framerate
        %  .duration
        %  .playback_speed
        %  .full_file_name

        n_frames = parameters.duration*parameters.framerate;

        writerObj = VideoWriter(parameters.full_file_name, parameters.profile);
        %writerObj.Quality = 100;
        switch parameters.playback_speed
            case 'x/10'
                playback_speed = 0.1;
            case 'x/5'
                playback_speed = 0.2;
            case 'x/4'
                playback_speed = 0.25;
            case 'x/2'
                playback_speed = 0.5;
            case '1x'
                playback_speed = 1;
            case '2x'
                playback_speed = 2;
            case '4x'
                playback_speed = 4;
        end

        writerObj.FrameRate = round(parameters.framerate*playback_speed);

        open(writerObj);

        % Stream to video
        if ~app.UI.settings.stream
            app.UI.plot_axis1.XColor = app.UI.settings.background;
            app.UI.settings.stream = true;
            app.UI.settings.fileRead = 'bof';
            for i = 1:n_frames
                app.UI.t0 = app.UI.t0+app.UI.settings.windowDuration/parameters.framerate;
                app.UI.t0 = max([0,min([app.UI.t0,app.UI.t_total-app.UI.settings.windowDuration])]);
                if ~ishandle(app.UI.fig) ||  (app.UI.fid.ephys == -1 && app.UI.settings.plotStyle ~= 4) || ~app.UI.settings.stream
                    app.UI.settings.stream = false;
                    return
                end

                plotData
                app.UI.elements.lower.performance.String = ['Generating videoframes: ', num2str(i), '/', num2str(n_frames)];
                drawnow
                frame = getframe(app.UI.plot_axis1);
                writeVideo(writerObj,frame);
            end
        end
        close(writerObj);
        app.UI.plot_axis1.XColor = app.UI.settings.primaryColor;
    end

    function initAudioDeviceWriter(~,~)
        if ce.pipeline.isToolboxInstalled('DSP System Toolbox') || ce.pipeline.isToolboxInstalled('Audio Toolbox')
            if app.UI.settings.plotStyle == 4
                sr = app.data.session.extracellular.srLfp;
            else
                sr = app.data.session.extracellular.sr;
            end
            app.deviceWriter = audioDeviceWriter('SampleRate',sr,'SupportVariableSizeInput',true);
            SamplesPerFrame = round(app.UI.settings.replayRefreshInterval*sr);
            NumChannels = numel(app.UI.settings.audioChannels);
            setup(app.deviceWriter,zeros(SamplesPerFrame,NumChannels))
            app.UI.settings.audioPlay = true;

        else
            MsgLog('Audio streaming requires the DSP System Toolbox or the Audio Toolbox. Please install one of the toolboxes.',2);
            app.UI.settings.audioPlay = false;
            app.UI.panel.audio.playAudio.Value = 0;
            return
        end
    end


    function goToTimestamp(~,~)
        % Go to a specific timestamp via dialog
        app.UI.settings.stream = false;
        answer = inputdlg('Go go a specific timepoint (sec)','Navigate to timepoint', [1 50]);
        if ~isempty(answer)
            app.UI.t0 = valid_t0(str2num(answer{1}));
            resetZoom
            uiresume(app.UI.fig);
        end
    end

    function advance(step_size)
        if nargin==0
            step_size = 0.25;
        end
        % Advance the traces with step_size * window size
        app.UI.settings.stream = false;
        app.UI.t0 = app.UI.t0+step_size*app.UI.settings.windowDuration;
        uiresume(app.UI.fig);
    end

    function back(step_size)
        if nargin==0
            step_size = 0.25;
        end
        % Go back step_size * window size
        app.UI.t0 = max([app.UI.t0-step_size*app.UI.settings.windowDuration,0]);
        app.UI.settings.stream = false;
        uiresume(app.UI.fig);
    end

    function setTime(~,~)
        % Go to a specific timestamp
        app.UI.settings.stream = false;
        string1 = str2num(app.UI.elements.lower.time.String);
        if isnumeric(string1) & string1>=0
            app.UI.t0 = valid_t0(string1);
            resetZoom
            uiresume(app.UI.fig);
        end
    end

    function setWindowsSize(~,~)
        % Set the window size
        string1 = str2num(app.UI.elements.lower.windowsSize.String);
        string1 = string1(1);
        if isnumeric(string1)
            if string1 < 0.001
                string1 = 1;
            elseif string1 > 100
                string1 = 100;
            elseif isnan(string1)
                string1 = 1;
            end
            app.UI.settings.windowDuration = round(string1*1000)/1000;
            app.UI.elements.lower.windowsSize.String = num2str(app.UI.settings.windowDuration);
            initTraces
            app.UI.forceNewData = true;
            resetZoom
            uiresume(app.UI.fig);
        end
    end

    function increaseWindowsSize(~,~)
        % Increase the window size
        windowSize_old = app.UI.settings.windowDuration;
        app.UI.settings.windowDuration = min([app.UI.settings.windowDuration*2,100]);
        app.UI.elements.lower.windowsSize.String = num2str(app.UI.settings.windowDuration);
        initTraces
        app.UI.forceNewData = true;
        uiresume(app.UI.fig);
    end

    function decreaseWindowsSize(~,~)
        % Decrease the window size
        windowSize_old = app.UI.settings.windowDuration;
        app.UI.settings.windowDuration = max([app.UI.settings.windowDuration/2,0.125]);
        app.UI.elements.lower.windowsSize.String = num2str(app.UI.settings.windowDuration);
        initTraces
        app.UI.forceNewData = true;
        uiresume(app.UI.fig);
    end

    function increaseAmplitude(~,~)
        % Decrease amplitude of the traces
        app.UI.settings.scalingFactor = min([app.UI.settings.scalingFactor*(sqrt(2)),100000]);
        setScalingText
        initTraces
        uiresume(app.UI.fig);
    end

    function decreaseAmplitude(~,~)
        % Increase amplitude of the ephys traces
        app.UI.settings.scalingFactor = max([app.UI.settings.scalingFactor/sqrt(2),1]);
        setScalingText
        initTraces
        uiresume(app.UI.fig);
    end

    function setScaling(~,~)
        string1 = str2num(app.UI.elements.lower.scaling.String);
        if ~isempty(string1) && isnumeric(string1) && string1>=1  && string1<100000
            app.UI.settings.scalingFactor = string1;
            setScalingText
            initTraces
            uiresume(app.UI.fig);
        end
    end

    function setScalingText
        app.UI.elements.lower.scalingText.String = ['Scaling (range: ',num2str(round(10000./app.UI.settings.scalingFactor)/10),char(181),'V) '];
    end

    function buttonsElectrodeGroups(src,~)
        % handles the three buttons under the electrode groups table
        switch src.String
            case 'None'
                if app.UI.uitabgroup_channels.Selection==1
                    app.UI.table.electrodeGroups.Data(:,1) = {false};
                    editElectrodeGroups
                elseif app.UI.uitabgroup_channels.Selection == 2
                    app.UI.listbox.channelList.Value = [];
                    buttonChannelList
                elseif app.UI.uitabgroup_channels.Selection == 3
                    app.UI.table.brainRegions.Data(:,1) = {false};
                    brainRegions = fieldnames(app.data.session.brainRegions);
                    app.UI.settings.brainRegionsToHide = brainRegions(~app.UI.table.brainRegions.Data{:,1});
                    initTraces;
                    uiresume(app.UI.fig);
                end
            case 'All'
                if app.UI.uitabgroup_channels.Selection==1
                    app.UI.table.electrodeGroups.Data(:,1) = {true};
                    editElectrodeGroups
                elseif app.UI.uitabgroup_channels.Selection == 2
                    app.UI.listbox.channelList.Value = 1:numel(app.UI.listbox.channelList.String);
                    buttonChannelList
                elseif app.UI.uitabgroup_channels.Selection == 3
                    app.UI.table.brainRegions.Data(:,1) = {true};
                    brainRegions = fieldnames(app.data.session.brainRegions);
                    app.UI.settings.brainRegionsToHide = brainRegions(~app.UI.table.brainRegions.Data{:,1});
                    initTraces;
                    uiresume(app.UI.fig);
                elseif app.UI.uitabgroup_channels.Selection == 4 && isfield(app.data.session.extracellular,'chanCoords') && ~isempty(app.data.session.extracellular.chanCoords.x) && ~isempty(app.data.session.extracellular.chanCoords.y)
                    image_toolbox_installed = ce.pipeline.isToolboxInstalled('Image Processing Toolbox');
                    if ~verLessThan('matlab', '9.5') & image_toolbox_installed
                        x_lim_data = [min(app.data.session.extracellular.chanCoords.x),max(app.data.session.extracellular.chanCoords.x)];
                        y_lim_data = [min(app.data.session.extracellular.chanCoords.y),max(app.data.session.extracellular.chanCoords.y)];
                        x_padding = 0.03*diff(x_lim_data);
                        y_padding = 0.03*diff(y_lim_data);
                        app.UI.plotpoints.roi_ChanCoords.Position = [x_lim_data(1)-x_padding,y_lim_data(1)-y_padding,1.06*diff(x_lim_data),1.06*diff(y_lim_data)];
                    end
                end
            otherwise
                app.data.session = ce.ui.session.editSession(app.data.session,[],'extracellular');
                initData(app.basepath,app.basename);
                initTraces;
                uiresume(app.UI.fig);
        end
    end

    function getNotes(~,~)
        app.data.session.general.notes = app.UI.panel.notes.text.String;
    end

    function buttonsChannelTags(src,~)
        % handles the three buttons under the channel tags table
        switch src.String
            case 'New tag'
                if isempty(app.UI.selectedChannels)
                    selectedChannels = '';
                else
                    selectedChannels = num2str(app.UI.selectedChannels);
                end
                answer = inputdlg({'Tag name (e.g. Bad, Ripple, Theta)','Channels','Groups'},'Add channel tag', [1 50; 1 50; 1 50],{'',selectedChannels,''});
                if ~isempty(answer) && ~strcmp(answer{1},'') && isvarname(answer{1}) && (~isfield(app.data.session,'channelTags') || ~ismember(answer{1},fieldnames(app.data.session.channelTags)))
                    if ~isempty(answer{2}) && isnumeric(str2num(answer{2})) && all(str2num(answer{2})>0)
                        app.data.session.channelTags.(answer{1}).channels = str2num(answer{2});
                    end
                    if ~isempty(answer{3}) && isnumeric(str2num(answer{3})) && all(str2num(answer{3})>0)
                        app.data.session.channelTags.(answer{1}).electrodeGroups = str2num(answer{3});
                    end
                    updateChannelTags
                    uiresume(app.UI.fig);
                end
            case 'Delete tag(s)'
                if isfield(app.data.session,'channelTags') && ~isempty(fieldnames(app.data.session.channelTags))
                    list = fieldnames(app.data.session.channelTags);
                    [indx,tf] = listdlg('ListString',list,'name','Delete tag(s)','PromptString','Select tag(s) to delete');
                    if ~isempty(indx)
                        app.data.session.channelTags = rmfield(app.data.session.channelTags,list(indx));
                        updateChannelTags
                        app.UI.settings.channelTags.hide = [];
                        app.UI.settings.channelTags.filter = [];
                        app.UI.settings.channelTags.highlight = [];
                        initTraces
                        uiresume(app.UI.fig);
                    end
                end
            otherwise % 'Save'
                saveSessionMetadata
        end
    end

    function saveSessionDraft
        session=app.data.session;
        result=ce.curation.saveSessionSnapshot(session,app.UI.sessionFile,app.UI.sessionRevision);
        app.UI.sessionRevision=result.hash; app.data.session=session; app.UI.savedDraft.session=session;
        retireDraft(app.UI.sessionFile);
    end

    function saveSessionMetadata(~,~)
        try
            saveSessionDraft;
            MsgLog('Session metadata saved',2);
        catch exception
            MsgLog(['Session metadata was not saved: ',exception.message],2);
            warning('NeuroScope2:MetadataSave','%s',exception.message);
        end
    end

    function toggleSpikes(~,~)
        % Toggle spikes data
        if ~isfield(app.data,'spikes') && exist(fullfile(app.basepath,[app.basename,'.spikes.cellinfo.mat']),'file')
            app.data.spikes = ce.pipeline.loadSpikes('session',app.data.session);
            app.data.spikes.spindices = ce.processing.buildSpikeIndices(app.data.spikes.times);
            if ~isfield(app.data.spikes,'maxWaveformCh1') && isfield(app.data.spikes,'maxWaveformCh')
                app.data.spikes.maxWaveformCh1 = app.data.spikes.maxWaveformCh+1;
            elseif ~isfield(app.data.spikes,'maxWaveformCh1')
                for i = 1:app.data.spikes.numcells
                    app.data.spikes.maxWaveformCh1(i) = app.data.session.extracellular.electrodeGroups.channels{app.data.spikes.shankID(i)}(1);
                end
            end
        elseif ~exist(fullfile(app.basepath,[app.basename,'.spikes.cellinfo.mat']),'file')
            app.UI.panel.spikes.showSpikes.Value = 0;
            MsgLog('Spikes does not exist',4);
            return
        end
        if app.UI.t_total>0 && isempty(app.UI.activitySummary)
            try
                app.UI.activitySummary=ce.processing.spikeActivitySummary(app.data.spikes.times,app.UI.t_total);
                updateSummaryPlot
            catch exception
                app.UI.summaryControls.status.String='Spike summary unavailable: see tooltip.';
                app.UI.summaryControls.status.TooltipString=exception.message;
            end
        end
        if ~isfield(app.data,'cell_metrics')
            app.UI.metricToSpike=1:app.data.spikes.numcells; app.UI.spikeToMetric=app.UI.metricToSpike;
        end
        app.UI.settings.showSpikes = ~app.UI.settings.showSpikes;
        if app.UI.settings.showSpikes
            app.UI.panel.spikes.showSpikes.Value = 1;

            spikes_fields = fieldnames(app.data.spikes);
            subfieldstypes = struct2cell(structfun(@class,app.data.spikes,'UniformOutput',false));
            subfieldssizes = struct2cell(structfun(@size,app.data.spikes,'UniformOutput',false));
            subfieldssizes = cell2mat(subfieldssizes);
            idx = ismember(subfieldstypes,{'double','cell'}) & all(subfieldssizes == [1,app.data.spikes.numcells],2);
            spikes_fields = spikes_fields(idx);
            app.UI.settings.spikesYDataType = subfieldstypes(idx);
            excluded_fields = {'times','ts','ts_eeg','maxWaveform_all','channels_all','peakVoltage_sorted','timeWaveform','amplitudes','ids'};
            [spikes_fields,ia] = setdiff(spikes_fields,excluded_fields);
            app.UI.settings.spikesYDataType = app.UI.settings.spikesYDataType(ia);

            idx_toKeep = [];
            for i = 1:numel(spikes_fields)
                if strcmp(app.UI.settings.spikesYDataType{i},'cell')
                    if all(all([cellfun(@(X) size(X,1), app.data.spikes.(spikes_fields{i}));cellfun(@(X) size(X,2), app.data.spikes.(spikes_fields{i}))] == [app.data.spikes.total;ones(1,app.data.spikes.numcells)])) || all(all([cellfun(@(X) size(X,1), app.data.spikes.(spikes_fields{i}));cellfun(@(X) size(X,2), app.data.spikes.(spikes_fields{i}))] == [ones(1,app.data.spikes.numcells);app.data.spikes.total]))
                        idx_toKeep = [idx_toKeep,i];
                    end
                elseif strcmp(app.UI.settings.spikesYDataType{i},'double')
                    idx_toKeep = [idx_toKeep,i];
                end
            end
            app.UI.settings.spikesYDataType = app.UI.settings.spikesYDataType(idx_toKeep);
            YDataList = spikes_fields(idx_toKeep);
            YDataList(strcmp(YDataList,'UID')) = [];
            if app.UI.settings.useMetrics
                YDataList = ['Cell metrics';YDataList];
            else
                YDataList = ['UID';YDataList];
            end
            app.UI.panel.spikes.setSpikesYData.String = YDataList;

            if isempty(app.UI.panel.spikes.setSpikesYData.Value)
                app.UI.panel.spikes.setSpikesYData.Value = 1;
            end
            app.UI.params.subsetTable = 1:app.data.spikes.numcells;
            app.UI.params.subsetFilter = 1:app.data.spikes.numcells;
            app.UI.params.subsetGroups = 1:app.data.spikes.numcells;
            app.UI.params.subsetCellType = 1:app.data.spikes.numcells;

            app.UI.panel.spikes.setSpikesGroupColors.Enable = 'on';
            if app.UI.panel.spikes.showSpikesBelowTrace.Value == 1
                app.UI.panel.spikes.setSpikesYData.Enable = 'on';
            else
                app.UI.panel.spikes.setSpikesYData.Enable = 'off';
            end
        else
            app.UI.panel.spikes.showSpikes.Value = 0;
            app.UI.panel.spikes.setSpikesYData.Enable = 'off';
            app.UI.panel.spikes.setSpikesGroupColors.Enable = 'off';
            spikes_fields = {''};
        end
        initTraces
        uiresume(app.UI.fig);
    end

    function toggleMetrics(~,~)
        % Toggle cell metrics data
        if ~isfield(app.data,'cell_metrics') && exist(fullfile(app.basepath,[app.basename,'.cell_metrics.cellinfo.mat']),'file')
            metricsFile=fullfile(app.basepath,[app.basename,'.cell_metrics.cellinfo.mat']);
            metricsRevision=ce.pipeline.fileFingerprint(metricsFile);
            try
                candidate = loadCellMetrics('basepath',app.basepath,'basename',app.basename);
                ce.curation.verifyFileRevision(metricsFile,metricsRevision);
                [app.UI.metricToSpike,app.UI.spikeToMetric]=ce.data.spikeMetricOrder(app.data.spikes,candidate);
            catch exception
                app.UI.panel.cell_metrics.useMetrics.Value=0;
                MsgLog(['Metrics unavailable: ',exception.message],4); return
            end
            app.data.cell_metrics=candidate;

            % Initialize labels
            if ~isfield(app.data.cell_metrics, 'labels')
                app.data.cell_metrics.labels = repmat({''},1,app.data.cell_metrics.general.cellCount);
            end
            % Initialize labels
            if ~isfield(app.data.cell_metrics, 'synapticEffect')
                app.data.cell_metrics.synapticEffect = repmat({'Unknown'},1,app.data.cell_metrics.general.cellCount);
            end

            % Initialize groups
            if ~isfield(app.data.cell_metrics, 'groups')
                app.data.cell_metrics.groups = struct();
            end
            app.UI.metricRevision=metricsRevision; app.UI.savedDraft.cell_metrics=app.data.cell_metrics;
            candidate=recoverDraft(metricsFile,app.data.cell_metrics);
            [app.UI.metricToSpike,app.UI.spikeToMetric]=ce.data.spikeMetricOrder(app.data.spikes,candidate);
            app.data.cell_metrics=candidate;

        elseif ~exist(fullfile(app.basepath,[app.basename,'.cell_metrics.cellinfo.mat']),'file')
            app.UI.panel.cell_metrics.useMetrics.Value = 0;
            MsgLog('Cell_metrics does not exist',4);
            return
        end
        app.UI.settings.useMetrics = ~app.UI.settings.useMetrics;
        if app.UI.settings.useMetrics
            app.UI.panel.cell_metrics.useMetrics.Value = 1;
            spikes_fields = fieldnames(app.data.cell_metrics);
            subfieldstypes = struct2cell(structfun(@class,app.data.cell_metrics,'UniformOutput',false));
            subfieldssizes = struct2cell(structfun(@size,app.data.cell_metrics,'UniformOutput',false));
            subfieldssizes = cell2mat(subfieldssizes);

            % Sorting
            idx = ismember(subfieldstypes,{'double','cell'}) & all(subfieldssizes == [1,app.data.cell_metrics.general.cellCount],2);
            spikes_fields1 = spikes_fields(idx);
            app.UI.panel.cell_metrics.sortingMetric.String = spikes_fields1;
            app.UI.panel.cell_metrics.sortingMetric.Value = find(strcmp(spikes_fields1,app.UI.params.sortingMetric));
            if isempty(app.UI.panel.cell_metrics.sortingMetric.Value)
                app.UI.panel.cell_metrics.sortingMetric.Value = 1;
            end
            if app.UI.settings.spikesBelowTrace
                app.UI.panel.cell_metrics.sortingMetric.Enable = 'on';
            end
            app.UI.panel.spikes.setSpikesYData.String{1} = 'Cell metrics';

            % Grouping
            idx = ismember(subfieldstypes,{'cell'}) & all(subfieldssizes == [1,app.data.cell_metrics.general.cellCount],2);
            spikes_fields2 = spikes_fields(idx);
            app.UI.panel.cell_metrics.groupMetric.String = spikes_fields2;
            app.UI.panel.cell_metrics.groupMetric.Value = find(strcmp(spikes_fields2,app.UI.params.groupMetric));
            if isempty(app.UI.panel.cell_metrics.groupMetric.Value)
                app.UI.panel.cell_metrics.groupMetric.Value = 1;
            end
            app.UI.panel.cell_metrics.groupMetric.Enable = 'on';
            app.UI.panel.cell_metrics.textFilter.Enable = 'on';
            app.UI.panel.cell_metrics.defineGroupData.Enable = 'on';
            app.UI.params.subsetTable = 1:app.data.cell_metrics.general.cellCount;
            initCellsTable

            % Cell type list
            app.UI.listbox.cellTypes.Enable = 'on';
            [app.UI.params.cellTypes,~,clusClas] = unique(app.data.cell_metrics.putativeCellType);
            app.UI.params.cell_class_count = histc(clusClas,1:length(app.UI.params.cellTypes));
            app.UI.params.cell_class_count = cellstr(num2str(app.UI.params.cell_class_count))';
            app.UI.listbox.cellTypes.String = strcat(app.UI.params.cellTypes,' (',app.UI.params.cell_class_count,')');
            app.UI.listbox.cellTypes.Value = 1:length(app.UI.params.cellTypes);
            app.UI.params.subsetCellType = 1:app.data.cell_metrics.general.cellCount;

            app.UI.panel.spikes.setSpikesGroupColors.String = {'UID','Single color','Electrode groups','Cell metrics'};
            app.UI.panel.spikes.setSpikesGroupColors.Value = 4;
            app.UI.settings.spikesGroupColors = 4;
        else
            app.UI.panel.cell_metrics.useMetrics.Value = 0;
            app.UI.panel.cell_metrics.sortingMetric.Enable = 'off';
            app.UI.panel.cell_metrics.groupMetric.Enable = 'off';
            app.UI.panel.cell_metrics.textFilter.Enable = 'off';
            app.UI.panel.cell_metrics.defineGroupData.Enable = 'off';
            app.UI.listbox.cellTypes.Enable = 'off';
            spikes_fields = {''};
            app.UI.table.cells.Data = {''};
            app.UI.table.cells.Enable = 'off';
            if app.UI.panel.spikes.setSpikesGroupColors.Value == 4
                app.UI.panel.spikes.setSpikesGroupColors.Value = 1;
                app.UI.settings.spikesGroupColors = 1;
            end
            app.UI.panel.spikes.setSpikesGroupColors.String = {'UID','Single color','Electrode groups'};
            app.UI.panel.spikes.setSpikesYData.String{1} = 'UID';
        end
        uiresume(app.UI.fig);
    end

    function toggleSpectrogram(~,~)
        numeric_gt_0 = @(n) ~isempty(n) && isnumeric(n) && (n > 0); % numeric and greater than 0
        numeric_gt_oe_0 = @(n) ~isempty(n) && isnumeric(n) && (n >= 0); % Numeric and greater than or equal to 0

        if app.UI.panel.spectrogram.showSpectrogram.Value == 1
            % Channel to use
            channelnumber = str2num(app.UI.panel.spectrogram.spectrogramChannel.String);
            if isnumeric(channelnumber) && channelnumber>0 && channelnumber<=app.data.session.extracellular.nChannels
                app.UI.settings.spectrogram.channel = channelnumber;
                app.UI.settings.spectrogram.show = true;
            else
                app.UI.settings.spectrogram.show = false;
                MsgLog('The spectrogram channel is not valid',4);
                return
            end

            % Window width
            window1 = str2num(app.UI.panel.spectrogram.spectrogramWindow.String);
            if numeric_gt_0(window1) && window1<app.UI.settings.windowDuration
                app.UI.settings.spectrogram.window = window1;
                app.UI.settings.spectrogram.show = true;
            else
                app.UI.settings.spectrogram.show = false;
                MsgLog('The spectrogram window width is not valid',4);
                return
            end

            % Frequency range and step size
            freq_low = str2num(app.UI.panel.spectrogram.freq_low.String);
            freq_step_size = str2num(app.UI.panel.spectrogram.freq_step_size.String);
            freq_high = str2num(app.UI.panel.spectrogram.freq_high.String);
            freq_range = [freq_low : freq_step_size : freq_high];

            if numeric_gt_oe_0(freq_low) && numeric_gt_0(freq_step_size) && numeric_gt_0(freq_high) && freq_high > freq_low && numel(freq_range)>1
                app.UI.settings.spectrogram.freq_low = freq_low;
                app.UI.settings.spectrogram.freq_step_size = freq_step_size;
                app.UI.settings.spectrogram.freq_high = freq_high;
                app.UI.settings.spectrogram.freq_range = freq_range;
                app.UI.settings.spectrogram.show = true;

                % Determining the optioal y-ticks
                n_min_ticks = 10;
                y_tick_step_options = [0.1,1,2,5,10,20,50,100,200,500];

                axis_ticks_optimal = (freq_range(end)-freq_range(1))/n_min_ticks;
                y_tick_step = interp1(y_tick_step_options,y_tick_step_options,axis_ticks_optimal,'nearest');

                y_ticks = [y_tick_step*ceil(freq_range(1)/y_tick_step):y_tick_step:y_tick_step*floor(freq_range(end)/y_tick_step)];
                app.UI.settings.spectrogram.y_ticks = y_ticks;
            else
                app.UI.settings.spectrogram.show = false;
                app.UI.panel.spectrogram.showSpectrogram.Value = 0;
                MsgLog('The spectrogram frequency range is not valid',4);
            end
        else
            app.UI.settings.spectrogram.show = false;
        end
        initTraces
        uiresume(app.UI.fig);
    end

    function setSortingMetric(~,~)
        app.UI.params.sortingMetric = app.UI.panel.cell_metrics.sortingMetric.String{app.UI.panel.cell_metrics.sortingMetric.Value};
        uiresume(app.UI.fig);
    end

    function setCellTypeSelectSubset(~,~)
        app.UI.params.subsetCellType = app.UI.metricToSpike(ismember(app.data.cell_metrics.putativeCellType,app.UI.params.cellTypes(app.UI.listbox.cellTypes.Value)));
        uiresume(app.UI.fig);
    end

    function setGroupMetric(~,~)
        app.UI.params.groupMetric = app.UI.panel.cell_metrics.groupMetric.String{app.UI.panel.cell_metrics.groupMetric.Value};
        uiresume(app.UI.fig);
    end

    function initCellsTable(~,~)
        dataTable = {};
        column1 = app.data.cell_metrics.(app.UI.tableData.Column1)';
        column2 = app.data.cell_metrics.(app.UI.tableData.Column2)';
        if isnumeric(column1)
            column1 = num2cell(column1);
        end
        if isnumeric(column2)
            column2 = num2cell(column2);
        end
        dataTable(:,2) = cellstr(num2str(app.data.cell_metrics.UID(:)));
        dataTable(:,3) = column1;
        dataTable(:,4) = column2;
        dataTable(:,1) = {false};
        dataTable(app.UI.spikeToMetric(app.UI.params.subsetTable),1) = {true};
        app.UI.table.cells.Data = dataTable;
        app.UI.table.cells.Enable = 'on';
    end

    function editCellTable(~,~)
        app.UI.params.subsetTable = app.UI.metricToSpike([app.UI.table.cells.Data{:,1}]);
    end

    function metricsButtons(src,~)
        switch src.String
            case 'None'
                app.UI.table.cells.Data(:,1) = {false};
                app.UI.params.subsetTable = app.UI.metricToSpike([app.UI.table.cells.Data{:,1}]);
                uiresume(app.UI.fig);
            case 'All'
                app.UI.table.cells.Data(:,1) = {true};
                app.UI.params.subsetTable = app.UI.metricToSpike([app.UI.table.cells.Data{:,1}]);
                uiresume(app.UI.fig);
            case 'Metrics'
                if isfield(app.data,'cell_metrics')
                    if ~isempty(app.UI.selectedUnits)
                        ce.ui.showMetricTable(app.data.cell_metrics, app.UI.spikeToMetric(app.UI.selectedUnits));
                    else
                        ce.ui.showMetricTable(app.data.cell_metrics);
                    end
                end
        end
    end

    function filterCellsByText(~,~)
        try
            [selection,searchText]=ce.data.filterCellMetrics(app.data.cell_metrics,app.UI.panel.cell_metrics.textFilter.String,app.UI.freeText,@resolveFilterRegion);
        catch exception
            MsgLog(['Filter unchanged: ',exception.message],2); return
        end
        app.UI.freeText=searchText;
        app.UI.params.alteredCellMetrics=0;
        app.UI.params.subsetFilter=app.UI.metricToSpike(selection);
        if isempty(app.UI.params.subsetFilter), app.UI.params.subsetFilter=-1; end
        MsgLog([num2str(numel(selection)),'/',num2str(app.data.cell_metrics.general.cellCount),' cells selected']);
        uiresume(app.UI.fig);
    end

    function names=resolveFilterRegion(name)
        loaded=load(ce.data.atlas.resourceFile('brainRegions_relational_tree.mat'),'relational_tree');
        names=[ce.data.atlas.getRegionChildren(name,loaded.relational_tree),{name}];
    end

    function reverseSpikeSorting(~,~)
        if app.UI.panel.spikes.reverseSpikeSorting.Value == 1
            app.UI.settings.reverseSpikeSorting = 'descend';
        else
            app.UI.settings.reverseSpikeSorting = 'ascend';
        end
        setSpikesYData
        uiresume(app.UI.fig);
    end

    function showSpikesBelowTrace(~,~)
        if app.UI.panel.spikes.showSpikesBelowTrace.Value == 1
            app.UI.settings.spikesBelowTrace = true;
            if app.UI.settings.showSpikes
                app.UI.panel.spikes.setSpikesYData.Enable = 'on';
            end
            if app.UI.settings.useMetrics
                app.UI.panel.cell_metrics.sortingMetric.Enable = 'on';
            end
        else
            app.UI.settings.spikesBelowTrace = false;
            app.UI.panel.spikes.setSpikesYData.Enable = 'off';
            app.UI.panel.cell_metrics.sortingMetric.Enable = 'off';
        end
        initTraces
        uiresume(app.UI.fig);
    end

    function setSpikesGroupColors(~,~)
        app.UI.settings.spikesGroupColors = app.UI.panel.spikes.setSpikesGroupColors.Value;
        uiresume(app.UI.fig);
    end

    function setSpikesYData(~,~)
        app.UI.settings.spikesYData = app.UI.panel.spikes.setSpikesYData.String{app.UI.panel.spikes.setSpikesYData.Value};
        groups = [];
        [~,sortidx] = sort(cat(1,app.data.spikes.times{:})); % Sorting spikes
        if app.UI.panel.spikes.setSpikesYData.Value > 1
            if numel(app.data.spikes.times)>0
                switch app.UI.settings.spikesYDataType{app.UI.panel.spikes.setSpikesYData.Value}
                    case 'double'
                        if length(app.data.spikes.(app.UI.settings.spikesYData)) == app.data.spikes.numcells
                            [~,order1] = sort(app.data.spikes.(app.UI.settings.spikesYData),app.UI.settings.reverseSpikeSorting);
                            [~,order2] = sort(order1);
                            for i = 1:numel(app.data.spikes.(app.UI.settings.spikesYData))
                                groups = [groups,order2(i)*ones(1,app.data.spikes.total(i))]; % from cell to array
                            end
                            app.data.spikes.spindices(:,3) = groups(sortidx); % Combining spikes and sorted group ids
                            app.UI.settings.useSpikesYData = true;
                        else
                            app.UI.settings.useSpikesYData = false;
                            app.UI.panel.spikes.setSpikesYData.Value = 1;
                        end
                    case 'cell'
                        try
                            if size(app.data.spikes.(app.UI.settings.spikesYData){1},2)==1
                                for i = 1:numel(app.data.spikes.(app.UI.settings.spikesYData))
                                    groups = [groups,app.data.spikes.(app.UI.settings.spikesYData){i}']; % from cell to array
                                end
                            elseif size(app.data.spikes.(app.UI.settings.spikesYData){1},1)==1
                                for i = 1:numel(app.data.spikes.(app.UI.settings.spikesYData))
                                    groups = [groups,app.data.spikes.(app.UI.settings.spikesYData){i}]; % from cell to array
                                end
                            end
                        catch
                            app.UI.settings.useSpikesYData = false;
                            app.UI.panel.spikes.setSpikesYData.Value = 1;
                            warning('Failed to set sorting')
                        end
                        app.data.spikes.spindices(:,3) = groups(sortidx); % Combining spikes and sorted group ids
                        if contains(app.UI.settings.spikesYData,'phase')
                            idx = (app.data.spikes.spindices(:,3) < 0);
                            app.data.spikes.spindices(idx,3) = app.data.spikes.spindices(idx,3)+2*pi;
                        end
                end
            end
            % Getting limits
            app.UI.settings.spikes_ylim = [min(app.data.spikes.spindices(:,3)),max(app.data.spikes.spindices(:,3))];
        else
            app.UI.settings.useSpikesYData = false;
        end
        % initTraces
        uiresume(app.UI.fig);
    end

    function showSpikeWaveforms(~,~)
        numeric_gt_0 = @(n) ~isempty(n) && isnumeric(n) && (n > 0) && (n <= 1); % numeric and greater than 0 and less or equal than 1
        if app.UI.panel.spikes.showSpikeWaveforms.Value == 1 && isfield(app.data.session.extracellular,'chanCoords')
            app.UI.settings.showSpikeWaveforms = true;
        elseif app.UI.panel.spikes.showSpikeWaveforms.Value == 1
            app.UI.settings.showSpikeWaveforms = false;
            app.UI.panel.spikes.showSpikeWaveforms.Value = 0;
            MsgLog('ChanCoords have not been defined for this session','4')
        else
            app.UI.settings.showSpikeWaveforms = false;
        end
        if numeric_gt_0(str2num(app.UI.panel.spikes.waveformsRelativeWidth.String))
            app.UI.settings.waveformsRelativeWidth = str2num(app.UI.panel.spikes.waveformsRelativeWidth.String);
        end
        initTraces
        uiresume(app.UI.fig);
    end

    function showSpikesPCAspace(~,~)
        app.UI.settings.showSpikesPCAspace=logical(app.UI.panel.spikes.showSpikesPCAspace.Value);
        try
            group=ce.data.parseScalarInput(app.UI.panel.spikes.PCA_electrodeGroup.String, ...
                'PCA electrode group',1,numel(app.UI.channels),true);
            app.UI.settings.PCAspace_electrodeGroup=group;
            app.UI.panel.spikes.PCA_electrodeGroup.String=num2str(group);
        catch exception
            app.UI.settings.showSpikesPCAspace=false;
            app.UI.panel.spikes.showSpikesPCAspace.Value=0;
            app.UI.panel.spikes.PCA_electrodeGroup.String=num2str(app.UI.settings.PCAspace_electrodeGroup);
            MsgLog(exception.message,4);
        end
        initTraces
        uiresume(app.UI.fig);
    end

    function showSpikeMatrix(~,~)
        if app.UI.panel.spikes.showSpikeMatrix.Value == 1
            app.UI.settings.showSpikeMatrix = true;
        else
            app.UI.settings.showSpikeMatrix = false;
        end
        uiresume(app.UI.fig);
    end

    function precision = lfpPrecision
        precision = 'int16';
        if isfield(app.data.session.extracellular,'precisionLfp') && ~isempty(app.data.session.extracellular.precisionLfp)
            precision = app.data.session.extracellular.precisionLfp;
        end
    end

    function precision = tracePrecision
        precision = app.UI.settings.precision;
        if app.UI.settings.plotStyle == 4, precision = lfpPrecision; end
    end

    function initTraces
        % Bound the requested window to complete samples in the active stream.
        if app.UI.settings.plotStyle == 4
            fid = app.UI.fid.lfp; sr = app.data.session.extracellular.srLfp;
        else
            fid = app.UI.fid.ephys; sr = app.data.session.extracellular.sr;
        end
        if fid >= 0
            count = ce.io.binarySampleCount(fid,app.data.session.extracellular.nChannels,tracePrecision);
            app.UI.t_total = count/sr;
            if count > 0
                app.UI.settings.windowDuration = max(1,min(round(app.UI.settings.windowDuration*sr),count))/sr;
            end
        end
        set(app.UI.fig,'Renderer','opengl');
        % Determining data offsets
        app.UI.offsets.intan    = 0.10 * (app.UI.settings.showTimeseriesBelowTrace & (app.UI.settings.intan_showAnalog | app.UI.settings.intan_showAux | app.UI.settings.intan_showDigital));
        app.UI.offsets.trials   = 0.02 * (app.UI.settings.showTrials);
        app.UI.offsets.behavior = 0.08 * (app.UI.settings.showBehaviorBelowTrace && app.UI.settings.plotBehaviorLinearized && app.UI.settings.showBehavior);
        app.UI.offsets.states   = 0.04 * (app.UI.settings.showStates);
        app.UI.offsets.spectrogram = 0.25 * (app.UI.settings.spectrogram.show);
        app.UI.offsets.instantaneousMetrics = 0.20 * (app.UI.settings.instantaneousMetrics.show);
        app.UI.offsets.processing = 0.04 * (app.UI.settings.processing_steps && any(app.UI.settings.showEvents));
        app.UI.offsets.events   = 0.04 * any(app.UI.settings.showEventsBelowTrace & app.UI.settings.showEvents);
        app.UI.offsets.kilosort = 0.08 * (app.UI.settings.showKilosort && app.UI.settings.kilosortBelowTrace);
        app.UI.offsets.klusta = 0.08 * (app.UI.settings.showKlusta && app.UI.settings.klustaBelowTrace);
        app.UI.offsets.spykingcircus = 0.08 * (app.UI.settings.showSpykingcircus && app.UI.settings.spykingcircusBelowTrace);
        app.UI.offsets.spikes   = 0.08 * (app.UI.settings.spikesBelowTrace && app.UI.settings.showSpikes);
        app.UI.offsets.populationRate = 0.08 * ((app.UI.settings.detectSpikes && app.UI.settings.showDetectedSpikesPopulationRate) || (app.UI.settings.showSpikes && app.UI.settings.showPopulationRate));
        app.UI.offsets.detectedSpikes = 0.08 * (app.UI.settings.detectSpikes && app.UI.settings.detectedSpikesBelowTrace);
        app.UI.offsets.detectedEvents = 0.08 * (app.UI.settings.detectEvents && app.UI.settings.detectedEventsBelowTrace);
        app.UI.offsets.spikeWaveforms = 0.25 * (app.UI.settings.showWaveformsBelowTrace && ( (app.UI.settings.showSpikeWaveforms && app.UI.settings.showSpikes) || (app.UI.settings.showDetectedSpikeWaveforms && app.UI.settings.detectSpikes) ) );

        offset_all = 0;
        padding = 0.005;

        list = fieldnames(app.UI.offsets);
        for i = 1:numel(list)
            if app.UI.offsets.(list{i}) > 0
                offset_all = offset_all + app.UI.offsets.(list{i}) + padding;
            end
        end
        if app.UI.settings.plotStyle == 6 && offset_all>0
            ui_scaling = 1/(offset_all + padding);
        else
            ui_scaling = 1;
        end

        offset = 0;

        for i = 1:numel(list)
            if app.UI.offsets.(list{i}) == 0
                app.UI.dataRange.(list{i}) = [0,1];
            else
                app.UI.dataRange.(list{i}) = [0,app.UI.offsets.(list{i}) * ui_scaling] + offset;
                offset = offset + app.UI.offsets.(list{i}) * ui_scaling + padding;
            end
        end
        app.UI.dataRange.ephys = [offset+app.UI.settings.ephys_padding,1-app.UI.settings.ephys_padding+offset*app.UI.settings.ephys_padding];
        % Initialize the trace data with current metadata and configuration
        app.UI.channels = app.data.session.extracellular.electrodeGroups.channels;
        if isfield(app.data.session,'channelTags')
            app.UI.channelTags = fieldnames(app.data.session.channelTags);
        end
        if ~isempty(app.UI.settings.channelTags.hide) && isfield(app.data.session,'channelTags')
            for j = 1:numel(app.UI.channels)
                for i = 1:numel(app.UI.settings.channelTags.hide)
                    if isfield(app.data.session.channelTags.(app.UI.channelTags{app.UI.settings.channelTags.hide(i)}),'channels') && ~isempty(app.data.session.channelTags.(app.UI.channelTags{app.UI.settings.channelTags.hide(i)}).channels)
                        app.UI.channels{j}(ismember(app.UI.channels{j},app.data.session.channelTags.(app.UI.channelTags{app.UI.settings.channelTags.hide(i)}).channels)) = [];
                    end
                end
            end
        end
        if ~isempty(app.UI.settings.channelTags.filter) && isfield(app.data.session,'channelTags')
            for j = 1:numel(app.UI.channels)
                for i = 1:numel(app.UI.settings.channelTags.filter)
                    if isfield(app.data.session.channelTags.(app.UI.channelTags{app.UI.settings.channelTags.filter(i)}),'channels') && ~isempty(app.data.session.channelTags.(app.UI.channelTags{app.UI.settings.channelTags.filter(i)}).channels)
                        [~,idx] = setdiff(app.UI.channels{j},app.data.session.channelTags.(app.UI.channelTags{app.UI.settings.channelTags.filter(i)}).channels);
                        app.UI.channels{j}(idx) = [];
                    end
                end
            end
        end

        % Filtering channel by channel list
        for j = 1:numel(app.UI.channels)
            [~,idx] = setdiff(app.UI.channels{j},app.UI.settings.channelList);
            app.UI.channels{j}(idx) = [];
        end

        % Filtering channels by brain region list
        for j = 1:numel(app.UI.channels)
            for k = 1:numel(app.UI.settings.brainRegionsToHide)
                channels = app.data.session.brainRegions.(app.UI.settings.brainRegionsToHide{k}).channels;
                app.UI.channels{j}(ismember(app.UI.channels{j},channels)) = [];
            end
        end

        % Filtering channels by channel coordinates
        for j = 1:numel(app.UI.channels)
            [~,idx] = setdiff(app.UI.channels{j},app.UI.settings.chanCoordsToPlot);
            app.UI.channels{j}(idx) = [];
        end

        channels = [app.UI.channels{app.UI.settings.electrodeGroupsToPlot}];

        if app.UI.settings.channelOrder == 1
            app.UI.channelOrder = [app.UI.channels{app.UI.settings.electrodeGroupsToPlot}];
        elseif app.UI.settings.channelOrder == 2
            app.UI.channelOrder = flip([app.UI.channels{app.UI.settings.electrodeGroupsToPlot}]);
        elseif app.UI.settings.channelOrder == 3
            app.UI.channelOrder = sort([app.UI.channels{app.UI.settings.electrodeGroupsToPlot}],'ascend');
        elseif app.UI.settings.channelOrder == 4
            app.UI.channelOrder = sort([app.UI.channels{app.UI.settings.electrodeGroupsToPlot}],'descend');
        end

        nChannelsToPlot = numel(app.UI.channelOrder);
        app.UI.channelMap = zeros(1,app.data.session.extracellular.nChannels);
        [idx, idx2]= ismember([app.data.session.extracellular.electrodeGroups.channels{:}],channels);
        [~,temp] = sort([app.data.session.extracellular.electrodeGroups.channels{:}]);
        channels_1 = [app.data.session.extracellular.electrodeGroups.channels{:}];
        app.UI.channelMap(channels_1(find(idx))) = channels(idx2(idx2~=0));
        padding = app.UI.settings.ephys_padding + 0.5./numel(app.UI.channelOrder);

        app.UI.settings.channels_relative_offset = zeros(1,app.data.session.extracellular.nChannels);

        if app.UI.settings.plotTracesInColumns
            if app.UI.settings.showChannelNumbers
                electrodegroup_spacing = 0.13;
            else
               	electrodegroup_spacing = 0.03;
            end
            app.UI.settings.columns = numel(app.UI.settings.electrodeGroupsToPlot)+numel(app.UI.settings.electrodeGroupsToPlot)*electrodegroup_spacing;
            for i = 1:length(app.UI.settings.electrodeGroupsToPlot)
                app.UI.settings.channels_relative_offset(app.UI.channels{app.UI.settings.electrodeGroupsToPlot(i)})=((i-1)/numel(app.UI.settings.electrodeGroupsToPlot))*app.UI.settings.windowDuration+app.UI.settings.windowDuration*electrodegroup_spacing/2/numel(app.UI.settings.electrodeGroupsToPlot);
            end
        else
            app.UI.settings.columns = 1;
        end

        if nChannelsToPlot == 1
        	channelOffset = 0.5;
        elseif nChannelsToPlot == 0
            channelOffset = [];
        elseif app.UI.settings.plotTracesInColumns
            nChannelsInGroups = cellfun(@numel,app.UI.channels(app.UI.settings.electrodeGroupsToPlot));
            nChannelsInGroups_cumsum = [0,cumsum(nChannelsInGroups)];
            vertical_Offset = [0:max(nChannelsInGroups)-1]/(max(nChannelsInGroups)-1)*(1-2*padding)*(1-offset)+padding*(1-offset);
            channelOffset = zeros(1,nChannelsToPlot);
            for i = 1:numel(app.UI.settings.electrodeGroupsToPlot)
                channels = (1:nChannelsInGroups(i))+nChannelsInGroups_cumsum(i);
                channelOffset(channels) = vertical_Offset(1:nChannelsInGroups(i));
            end
            app.UI.settings.columns_height = (vertical_Offset(2)-vertical_Offset(1))*0.8;
        elseif app.UI.settings.extraSpacing && ~isempty(app.UI.settings.electrodeGroupsToPlot) && app.UI.settings.plotStyle < 5
            nChannelsInGroups = cellfun(@numel,app.UI.channels(app.UI.settings.electrodeGroupsToPlot));
            channelList = [];
            for i = 1:numel(app.UI.settings.electrodeGroupsToPlot)
                if ~isempty(nChannelsInGroups(i))
                    channelList = [channelList,(0:nChannelsInGroups(i)-1)+numel(channelList)+sum(nChannelsInGroups(1:i)>0)*1.5];
                end
            end
            channelOffset = (channelList-1)/(channelList(end)-1)*(1-2*padding)*(1-offset)+padding*(1-offset);
        else
            channelOffset = [0:nChannelsToPlot-1]/(nChannelsToPlot-1)*(1-2*padding)*(1-offset)+padding*(1-offset);
        end
        app.UI.channelOffset = zeros(1,app.data.session.extracellular.nChannels);
        app.UI.channelOffset(app.UI.channelOrder) = channelOffset-1;
        app.UI.ephys_offset = offset;
        if app.UI.settings.plotStyle == 4
            app.UI.channelScaling = ones(round(app.UI.settings.windowDuration*app.data.session.extracellular.srLfp),1)*app.UI.channelOffset;
            app.UI.samplesToDisplay = round(app.UI.settings.windowDuration*app.data.session.extracellular.srLfp);
        else
            app.UI.channelScaling = ones(round(app.UI.settings.windowDuration*app.data.session.extracellular.sr),1)*app.UI.channelOffset;
            app.UI.samplesToDisplay = round(app.UI.settings.windowDuration*app.data.session.extracellular.sr);
        end

        app.UI.dispSamples = floor(linspace(1,app.UI.samplesToDisplay,app.UI.Pix_SS));
        app.UI.nDispSamples = numel(app.UI.dispSamples);
        app.UI.elements.lower.windowsSize.String = num2str(app.UI.settings.windowDuration);
        app.UI.elements.lower.scaling.String = num2str(app.UI.settings.scalingFactor);
        app.UI.plot_axis1.XAxis.TickValues = [0:0.5:app.UI.settings.windowDuration];
        app.UI.plot_axis1.XAxis.MinorTickValues = [0:0.01:app.UI.settings.windowDuration];
        app.UI.fig.UserData.scalingFactor = app.UI.settings.scalingFactor;
        app.UI.fig.UserData.scalingTemporalFactor = app.UI.settings.columns;
        if app.UI.settings.plotStyle == 3
            app.UI.fig.UserData.rangeData = true;
        else
            app.UI.fig.UserData.rangeData = false;
        end
    end

    function initInputs
        % Handling channeltags
        if ~isempty(app.parameters) && ~isempty(app.parameters.channeltag)
            idx = find(strcmp(app.parameters.channeltag,{app.UI.table.channeltags.Data{:,2}}));
            if ~isempty(idx)
                app.UI.table.channeltags.Data(idx,3) = {true};
                app.UI.settings.channelTags.highlight = find([app.UI.table.channeltags.Data{:,3}]);
                initTraces
            end
        end

        if ~isempty(app.parameters) &&~isempty(app.parameters.events)
            idx = find(strcmp(app.parameters.events,app.UI.data.detectecFiles.events));
            if ~isempty(idx)
                app.UI.settings.eventData = app.UI.data.detectecFiles.events{idx};
                app.UI.settings.showEvents(idx) = true;
                showEvents(idx)
            end
        end
    end

    function initData(basepath,basename)
        for name={'spikePcaInset','spikeAmplitudeInset','spikeCountInset','spikeMatrixInset'}
            view=app.UI.(name{1});
            if ~isempty(view) && isvalid(view), delete(view); end
            app.UI.(name{1})=[];
        end
        app.UI.pcaCoefficients={[],[]}; app.UI.channelSelection=[];
        if ~isempty(app.UI.activityInset) && isvalid(app.UI.activityInset), app.UI.activityInset.clear(); end
        if ~isempty(app.UI.rmsInset) && isvalid(app.UI.rmsInset), app.UI.rmsInset.clear(); end
        app.UI.qualityControls.selected.String='Click a site to select a channel';
        set([app.UI.qualityControls.theta app.UI.qualityControls.spectrogram],'Enable','off');
        if ~isempty(app.UI.qualityView) && isvalid(app.UI.qualityView), app.UI.qualityView.clear('Session refreshed; waiting for signal.'); end
        stopSummaryJob
        app.UI.signalSummary=[]; app.UI.activitySummary=[]; app.UI.summaryIdentity=[];
        app.readers.close();
        app.binaryCache = [];

        % Init data and UI settings
        app.UI.settings.stream = false;

        app.UI.track = true;
        app.UI.t_total = 0; % Length of the recording in seconds

        % Restting UI and imported data
        app.UI.settings.showKilosort = false;
        app.UI.settings.showKlusta = false;
        app.UI.settings.showSpykingcircus = false;
        app.UI.settings.normalClick = true;
        app.UI.settings.channelTags.hide = [];
        app.UI.settings.channelTags.filter = [];
        app.UI.settings.channelTags.highlight = [];
        app.UI.settings.showSpikes = false;
        app.UI.panel.spikes.showSpikes.Value = 0;
        app.UI.panel.spikes.populationRate.Value = 0;
        app.UI.panel.spikesorting.showKilosort.Value = 0;
        app.UI.panel.spikesorting.showKlusta.Value = 0;
        app.UI.panel.spikesorting.showSpykingcircus.Value = 0;

        app.UI.settings.useMetrics = false;
        app.UI.panel.cell_metrics.useMetrics.Value = 0;
        app.UI.settings.showEvents = false;
        app.UI.settings.showTimeseries = false;
        app.UI.panel.timeseries.show.Value = 0;

        app.UI.settings.showStates = false;
        app.UI.panel.states.showStates.Value = 0;
        app.UI.settings.showBehavior = false;
        app.UI.panel.behavior.showBehavior.Value = 0;

        app.UI.settings.intan_showAnalog = false;
        app.UI.settings.intan_showAux = false;
        app.UI.settings.intan_showDigital = false;
        app.UI.settings.spectrogram.show = false;

        % Resetting Ephys data analysis
        app.UI.settings.audioPlay = false;
        app.UI.panel.audio.playAudio.Value = 0;

        app.UI.settings.instantaneousMetrics.show = false;
        app.UI.settings.instantaneousMetrics.showPower = false;
        app.UI.settings.instantaneousMetrics.showSignal = false;
        app.UI.settings.instantaneousMetrics.showPhase = false;

        app.UI.panel.instantaneousMetrics.showPower.Value = 0;
        app.UI.panel.instantaneousMetrics.showSignal.Value = 0;
        app.UI.panel.instantaneousMetrics.showPhase.Value = 0;

        app.UI.settings.plotRMSnoiseInset = false;
        app.UI.panel.RMSnoiseInset.showRMSnoiseInset.Value = 0;

        app.UI.settings.spectrogram.show = false;
        app.UI.panel.spectrogram.showSpectrogram.Value = 0;

        app.UI.settings.CSD.show = false;
        app.UI.panel.csd.showCSD.Value = 0;

        app.UI.table.cells.Data = {};
        app.UI.listbox.cellTypes.String = {''};

        % Initialize the data
        app.UI.data.basepath = basepath;
        app.UI.data.basename = basename;
        cd(app.UI.data.basepath)

        sessionFile=ce.io.canonicalPath(fullfile(basepath,[basename,'.session.mat']));
        sessionRevision='';
        if isfile(sessionFile), sessionRevision=ce.pipeline.fileFingerprint(sessionFile); end
        newSession=~isfield(app.data,'session') || ~isfield(app.UI,'sessionFile') || ~strcmp(app.UI.sessionFile,sessionFile);
        if ~isfield(app.data,'session') && exist(fullfile(basepath,[basename,'.session.mat']),'file')
            app.data.session = ce.pipeline.loadSession(app.UI.data.basepath,app.UI.data.basename);
        elseif ~isfield(app.data,'session') && exist(fullfile(basepath,[basename,'.xml']),'file')
            app.data.session = ce.pipeline.prepareSession(app.UI.data.basepath,'showGUI',false,'basename',basename);
        elseif ~isfield(app.data,'session')
            [app.data.session,showEditor] = ce.pipeline.prepareSession(app.UI.data.basepath,'showGUI',true,'basename',basename);
            if showEditor, app.data.session = ce.ui.session.editSession(app.data.session); end
        end

        if newSession && isempty(sessionRevision) && isfile(sessionFile)
            createdRevision=ce.pipeline.fileFingerprint(sessionFile);
            createdSession=load(sessionFile,'session');
            ce.curation.verifyFileRevision(sessionFile,createdRevision);
            if isfield(createdSession,'session') && isequaln(createdSession.session,app.data.session)
                sessionRevision=createdRevision;
            end
        end
        ce.curation.verifyFileRevision(sessionFile,sessionRevision);
        if newSession
            app.UI.sessionFile=sessionFile; app.UI.sessionRevision=sessionRevision; app.UI.bookmarkStore=[];
        elseif ~strcmp(app.UI.sessionRevision,sessionRevision) && isfile(sessionFile)
            % The metadata editor may have saved this exact draft. Only adopt
            % that revision when its contents match; Apply alone keeps the guard.
            storedSession=load(sessionFile,'session');
            ce.curation.verifyFileRevision(sessionFile,sessionRevision);
            if isfield(storedSession,'session') && isequaln(storedSession.session,app.data.session)
                app.UI.sessionRevision=sessionRevision;
                app.UI.savedDraft.session=app.data.session;
            end
        end

        if newSession
            app.UI.viewerPreferencesFile=fullfile(fileparts(app.layoutPreferencesFile),'NeuroScope2-viewers', ...
                [ce.pipeline.fingerprint(ce.io.canonicalPath(sessionFile)),'.mat']);
        end
        defaults=app.UI.settings; defaults.t0=0;
        defaults.colors=feval(app.UI.settings.colormap,app.data.session.extracellular.nElectrodeGroups);
        legacy=struct; if isfield(app.data.session,'neuroScope2'), legacy=app.data.session.neuroScope2; end
        try
            [viewerPreferences,app.UI.viewerPreferencesHash]=ce.ui.neuroscope.readViewerPreferences( ...
                app.UI.viewerPreferencesFile,legacy,defaults,[app.UI.settings.to_save,{'t0','colors'}]);
        catch exception
            viewerPreferences=defaults; app.UI.viewerPreferencesHash='';
            warning('NeuroScope2:Preferences','Personal preferences could not be read: %s',exception.message);
        end
        % Legacy session settings are read-only fallback hints for personal preferences.
        try
            app.UI.t0 = viewerPreferences.t0;
            if app.UI.t0<0
                app.UI.t0=0;
            end
        end
        app.UI.t1 = app.UI.t0;
        app.UI.t0_track = app.UI.t0;

        % UI.settings.colormap
        try
            if app.data.session.extracellular.nElectrodeGroups == size(viewerPreferences.colors,1)
                app.UI.colors = viewerPreferences.colors;
            end
        catch
            app.UI.colors = eval([app.UI.settings.colormap,'(',num2str(app.data.session.extracellular.nElectrodeGroups),')']);
        end
        try
            for i_setting = 1:length(app.UI.settings.to_save)
                if strcmp(app.UI.settings.to_save{i_setting},'windowDuration')
                    value=viewerPreferences.windowDuration;
                    if isnumeric(value) && isreal(value) && isscalar(value) && isfinite(value) && value>=0.001 && value<=100
                        app.UI.settings.windowDuration = viewerPreferences.windowDuration;
                        app.UI.elements.lower.windowsSize.String = num2str(viewerPreferences.windowDuration);
                        resetZoom
                    end
                else
                    app.UI.settings.(app.UI.settings.to_save{i_setting}) =  viewerPreferences.(app.UI.settings.to_save{i_setting});
                    if islogical(app.UI.settings.(app.UI.settings.to_save{i_setting})) && app.UI.settings.(app.UI.settings.to_save{i_setting}) && isfield(app.UI.menu.display,app.UI.settings.to_save{i_setting})
                        app.UI.menu.display.(app.UI.settings.to_save{i_setting}).Checked = 'on';
                    end
                end
            end
            app.UI.panel.general.plotStyle.Value = app.UI.settings.plotStyle;
            app.UI.panel.general.colorScale.Value = app.UI.settings.greyScaleTraces;
            app.UI.settings.scalingFactor = viewerPreferences.scalingFactor;
            setScalingText
            app.UI.plot_axis1.Color = app.UI.settings.background;
            app.UI.plot_axis1.XColor = app.UI.settings.primaryColor;

            if app.UI.settings.showChannelNumbers
                set(app.UI.plot_axis1,'XLim',[-0.015*app.UI.settings.windowDuration,app.UI.settings.windowDuration])
            end
            if app.UI.settings.narrowPadding
                app.UI.settings.ephys_padding = 0.015;
            else
                app.UI.settings.ephys_padding = 0.05;
            end
        end

        app.UI.settings.leastSignificantBit = app.data.session.extracellular.leastSignificantBit;
        app.UI.fig.UserData.leastSignificantBit = app.UI.settings.leastSignificantBit;

        app.UI.settings.precision = app.data.session.extracellular.precision;

        % Getting notes
        if isfield(app.data.session.general,'notes')
            app.UI.panel.notes.text.String = app.data.session.general.notes;
        end

        updateElectrodeGroupsList
        updateChannelTags
        updateChannelList
        updateBrainRegionList

        if app.data.session.extracellular.nElectrodeGroups<2
            app.UI.settings.extraSpacing = false;
            app.UI.panel.general.extraSpacing.Value = 0;
        end

        app.UI.fig.Name = ['NeuroScope2   -   session: ', app.UI.data.basename, ', basepath: ', app.UI.data.basepath];

        if isfield(app.data.session.extracellular,'fileName') && ~isempty(app.data.session.extracellular.fileName)
            app.UI.data.fileName = fullfile(basepath,app.data.session.extracellular.fileName);
        else
            app.UI.data.fileName = fullfile(basepath,[app.UI.data.basename '.dat']);
        end
        app.UI.fid.ephys = app.readers.open('ephys',app.UI.data.fileName);
        s1 = dir(app.UI.data.fileName);

        if isfield(app.data.session.extracellular,'fileNameLFP') && ~isempty(app.data.session.extracellular.fileNameLFP)
            app.UI.data.fileNameLFP = fullfile(basepath,app.data.session.extracellular.fileNameLFP);
        elseif exist(fullfile(basepath,[app.UI.data.basename '.lfp']),'file')
            app.UI.data.fileNameLFP = fullfile(basepath,[app.UI.data.basename '.lfp']);
        elseif exist(fullfile(basepath,[app.UI.data.basename '.eeg']),'file')
            app.UI.data.fileNameLFP = fullfile(basepath,[app.UI.data.basename '.eeg']);
        else
            app.UI.data.fileNameLFP = fullfile(basepath,[app.UI.data.basename '.lfp']);
        end
        app.UI.fid.lfp = app.readers.open('lfp',app.UI.data.fileNameLFP);
        s2 = dir(app.UI.data.fileNameLFP);

        if ~isfield(app.UI,'priority')
            app.UI.priority = 'dat';
        elseif strcmpi(app.UI.priority,'dat')
            app.UI.settings.plotStyle = 2;
            app.UI.panel.general.plotStyle.Value = app.UI.settings.plotStyle;
        elseif strcmpi(app.UI.priority,'lfp')
            app.UI.settings.plotStyle = 4;
            app.UI.panel.general.plotStyle.Value = app.UI.settings.plotStyle;
        end

        if ~isempty(s1) && ~strcmp(app.UI.priority,'lfp')
            app.UI.t_total = ce.io.binarySampleCount(app.UI.fid.ephys,app.data.session.extracellular.nChannels,app.UI.settings.precision)/app.data.session.extracellular.sr;
        elseif ~isempty(s2)
            app.UI.t_total = ce.io.binarySampleCount(app.UI.fid.lfp,app.data.session.extracellular.nChannels,lfpPrecision)/app.data.session.extracellular.srLfp;
            app.UI.settings.plotStyle = 4;
            app.UI.panel.general.plotStyle.Value = app.UI.settings.plotStyle;
        else
            warning('NeuroScope2: Binary data does not exist')
        end
        app.UI.forceNewData = true;

        % Detecting CellExplorer/Buzcode files
        app.UI.data.detectecFiles = ce.io.listSessionFiles(app.UI.data.basepath,app.UI.data.basename);

        % Events: basename.*.events.mat
        updateEventsDataList

        % Timeseries: basename.*.timeseries.mat
        updateTimeSeriesDataList2

        if isfield(app.UI.data.detectecFiles,'states') && ~isempty(app.UI.data.detectecFiles.states)
            app.UI.panel.states.files.String = app.UI.data.detectecFiles.states;
            app.UI.settings.statesData = app.UI.data.detectecFiles.states{1};
        else
            app.UI.panel.states.files.String = {''};
        end
        if isfield(app.UI.data.detectecFiles,'behavior') && ~isempty(app.UI.data.detectecFiles.behavior)
            app.UI.panel.behavior.files.String = app.UI.data.detectecFiles.behavior;
            app.UI.settings.behaviorData = app.UI.data.detectecFiles.behavior{1};
        else
            app.UI.panel.behavior.files.String = {''};
        end

        % Timeseries files
        updateTimeSeriesDataList

        % Defining flexible panel heights for lists of electrode groups, channel tags and analog and digital timeseries
        tableHeights_ElectrodeGroups = max([app.data.session.extracellular.nElectrodeGroups*18+50,200]);
        if isfield(app.UI,'channelTags') && ~isempty(app.UI.channelTags)
            nTags = numel(app.UI.channelTags);
        else
            nTags = 1;
        end
        tableHeights_ChannelTags = nTags*18+30;

        if isfield(app.data.session,'timeSeries') && ~isempty(app.data.session.timeSeries)
            nfiles = numel(fieldnames(app.data.session.timeSeries));
        else
            nfiles = 0;
        end
        tableHeights_Timeseries3 = nfiles*18+30;

        ce.ui.layout.fitScrollingStack(app.UI.panel.general.main,app.UI.panel.general.main1);

        % Defining flexible panel heights for events and timeseries files
        if isfield(app.UI.data.detectecFiles,'events')
            nfiles = numel(app.UI.data.detectecFiles.events);
        else
            nfiles = 0;
        end
        % Keep the event browser usable when measured controls fill the sidebar.
        tableHeights_Events = max(180,nfiles*18+50);

        if isfield(app.UI.data.detectecFiles,'timeseries')
            nfiles = numel(app.UI.data.detectecFiles.timeseries);
        else
            nfiles = 0;
        end
        tableHeights_TimeSeries = nfiles*18+30;

        ce.ui.layout.fitScrollingStack(app.UI.panel.other.main,app.UI.panel.other.main1);

        % Data-derived defaults apply only until the user chooses a height.
        app.UI.tableSections.channels.setAutomaticHeight(tableHeights_ElectrodeGroups);
        app.UI.tableSections.channelTags.setAutomaticHeight(tableHeights_ChannelTags);
        app.UI.tableSections.rawTimeSeries.setAutomaticHeight(max(80,tableHeights_Timeseries3));
        app.UI.tableSections.events.setAutomaticHeight(tableHeights_Events);
        app.UI.tableSections.timeSeries.setAutomaticHeight(max(80,tableHeights_TimeSeries));
        app.UI.sidebarRegistry.flush();


        % Generating epoch interval-visualization
        delete(app.UI.epochAxes.Children)
        if isfield(app.data.session,'epochs')
            ce.plotting.plotEpochs(app.data.session.epochs,app.UI.epochAxes,0,1);
            if app.UI.t_total>0
                set(app.UI.epochAxes,'XLim',[0,app.UI.t_total])
            end
        end

        refreshOverviewLanes
        app.UI.recordingOverview.setWindow(app.UI.t0,app.UI.settings.windowDuration,app.UI.t_total);
        reloadBookmarks
        app.UI.summaryControls.source.Value=1;
        if ~isfile(app.UI.data.fileNameLFP), app.UI.summaryControls.source.Value=2; end
        loadSummaryCache

        % Generating Probe layout visualization (Channel coordinates)
        app.UI.settings.chanCoordsToPlot = 1:app.data.session.extracellular.nChannels;
        delete(app.UI.chanCoordsAxes.Children)
        if isfield(app.data.session.extracellular,'chanCoords') && isfield(app.data.session.extracellular.chanCoords,'x') &&~isempty(app.data.session.extracellular.chanCoords.x) && ~isempty(app.data.session.extracellular.chanCoords.y)
            ce.plotting.plotChannelCoordinates(app.data.session.extracellular.chanCoords,app.UI.chanCoordsAxes);
            updateChanCoordsColorHighlight

            image_toolbox_installed = ce.pipeline.isToolboxInstalled('Image Processing Toolbox');
            if ~verLessThan('matlab', '9.5') && image_toolbox_installed
                x_lim_data = [min(app.data.session.extracellular.chanCoords.x),max(app.data.session.extracellular.chanCoords.x)];
                y_lim_data = [min(app.data.session.extracellular.chanCoords.y),max(app.data.session.extracellular.chanCoords.y)];
                x_padding = 0.03*diff(x_lim_data);
                y_padding = 0.03*diff(y_lim_data);
                app.UI.plotpoints.roi_ChanCoords = drawrectangle(app.UI.chanCoordsAxes,'Position',[x_lim_data(1)-x_padding,y_lim_data(1)-y_padding,1.06*diff(x_lim_data),1.06*diff(y_lim_data)],'LineWidth',2,'FaceAlpha',0.1,'Deletable',false,'FixedAspectRatio',false);
                addlistener(app.UI.plotpoints.roi_ChanCoords,'ROIMoved',@updateChanCoordsPlot);
            end
        end

        if newSession
            app.UI.savedDraft=struct('session',app.data.session,'events',struct);
            app.UI.eventRevisions=struct; app.UI.metricRevision='';
        end
        setRecentSessions
    end

    function setRecentSessions
        if isdeployed
            previousHistoryFile = fullfile(pwd,'data_NeuroScope2.mat');
        else
            [CellExplorer_path,~,~] = fileparts(which('CellExplorer.m'));
            previousHistoryFile = ce.io.resolveCompatibilityFile('data_NeuroScope2.mat',CellExplorer_path);
        end
        try
            recentSessions=ce.ui.neuroscope.recordRecentSession( ...
                fullfile(fileparts(app.layoutPreferencesFile),'NeuroScope2-recent.mat'),app.basepath,app.basename, ...
                previousHistoryFile);
        catch exception
            recentSessions=struct('basepaths',{{app.basepath}},'basenames',{{app.basename}});
            warning('NeuroScope2:RecentSessions','Recent history was not saved: %s',exception.message);
        end
        if ~verLessThan('matlab', '9.3')
            menuLabel = 'Text';
            menuSelectedFcn = 'MenuSelectedFcn';
        else
            menuLabel = 'Label';
            menuSelectedFcn = 'Callback';
        end
        if isfield(app.UI.menu.file.recentSessions,'ops')
            delete(app.UI.menu.file.recentSessions.ops);
            app.UI.menu.file.recentSessions.ops = [];
        end
        for i = 1:min([numel(recentSessions.basepaths),15])
            app.UI.menu.file.recentSessions.ops(i) = uimenu(app.UI.menu.file.recentSessions.main,menuLabel,fullfile(recentSessions.basepaths{end-i+1}, recentSessions.basenames{end-i+1}),menuSelectedFcn,@loadFromRecentFiles);
        end
    end

    function moveSlider(src,evnt)
        app.sliderMovedManually = true;
        app.UI.settings.stream = false;
        s1 = dir(app.UI.data.fileName);
        s2 = dir(app.UI.data.fileNameLFP);
        if ~isempty(s1) && app.UI.settings.plotStyle ~= 4
            app.UI.t_total = ce.io.binarySampleCount(app.UI.fid.ephys,app.data.session.extracellular.nChannels,app.UI.settings.precision)/app.data.session.extracellular.sr;
        elseif ~isempty(s2)
            app.UI.t_total = ce.io.binarySampleCount(app.UI.fid.lfp,app.data.session.extracellular.nChannels,lfpPrecision)/app.data.session.extracellular.srLfp;
        end
    end

    function movingSlider(src,evnt)
        if app.sliderMovedManually
            app.UI.t0 = valid_t0((app.UI.t_total-app.UI.settings.windowDuration)*evnt.AffectedObject.Value/100);
            app.UI.elements.lower.time.String = num2str(app.UI.t0);
            setTimeText(app.UI.t0)

            if ~app.UI.settings.stickySelection
                app.UI.selectedChannels = [];
                app.UI.selectedUnits = [];
                app.UI.selectedUnits = [];
                app.UI.selectedUnitsColors = [];
            end

            % Plotting data
            plotData;

            % Updating epoch axes
            app.UI.recordingOverview.setWindow(app.UI.t0,app.UI.settings.windowDuration,app.UI.t_total);
            app.UI.settings.stream = false;
        end
        app.sliderMovedManually = true;
    end

    function p1 = plotStates(statesData,clr)
        statesData = statesData - app.UI.t0;
        ydata = [0 1];
        p1 = patch(app.UI.plot_axis1,double([statesData,flip(statesData,2)])',[ydata(1);ydata(1);ydata(2);ydata(2)]*ones(1,size(statesData,1)),clr,'EdgeColor',clr,'HitTest','off');
        alpha(p1,0.3);
    end

    function finishIntervalSelection(actionType)
        if app.polygon1.cleanExit
            n_points = numel(app.polygon1.coords);
            n_even_points = floor(n_points/2)*2;
            selectedIntervals = reshape(app.polygon1.coords(1:n_even_points),2,[])';
            states = sort(selectedIntervals,2);
            if size(states,1)>1
                states = ce.processing.intervals.consolidate(states);
            end
            if ~isfield(app.data.events.(app.UI.settings.eventData),'added_intervals')
                app.data.events.(app.UI.settings.eventData).added_intervals = [];
            end
            if actionType == 2
                if size([app.data.events.(app.UI.settings.eventData).added_intervals;states],1)>1
                    app.data.events.(app.UI.settings.eventData).added_intervals = ce.processing.intervals.consolidate([app.data.events.(app.UI.settings.eventData).added_intervals;states]);
                else
                    app.data.events.(app.UI.settings.eventData).added_intervals = [app.data.events.(app.UI.settings.eventData).added_intervals;states];
                end
                app.UI.elements.lower.performance.String = 'Intervals added';
                app.UI.settings.addEventonClick = 0;
            elseif actionType == 3
                if ~isempty(app.data.events.(app.UI.settings.eventData).added_intervals)
                    app.data.events.(app.UI.settings.eventData).added_intervals = ce.processing.intervals.subtract(app.data.events.(app.UI.settings.eventData).added_intervals,states);
                end
                app.UI.elements.lower.performance.String = 'Intervals removed';
                app.UI.settings.addEventonClick = 0;
            end
%             plotStates(states);
            refreshOverviewLanes
        end
        uiresume(app.UI.fig);
    end

    function ClickPlot(~,~)
        app.UI.settings.stream = false;
        % handles clicks on the main axes
        um_axes = get(app.UI.plot_axis1,'CurrentPoint');
        t_click = um_axes(1,1);
        if app.UI.settings.plotTracesInColumns
            t_click = (t_click-max(app.UI.settings.channels_relative_offset(app.UI.channelOrder((t_click-app.UI.settings.channels_relative_offset(app.UI.channelOrder))>0))))*app.UI.settings.columns;
        end
        t_click = t_click+app.UI.t0;
        selectiontype = get(app.UI.fig, 'selectiontype');

        switch selectiontype

            case 'normal' % left mouse button

                if app.UI.settings.addEventonClick == 1 % Adding new event
                    app.data.events.(app.UI.settings.eventData).added = unique([app.data.events.(app.UI.settings.eventData).added;t_click]);
                    refreshOverviewLanes
                    app.UI.elements.lower.performance.String = ['Event added: ',num2str(t_click),' sec'];
                    app.UI.settings.addEventonClick = 0;
                    uiresume(app.UI.fig);

                elseif app.UI.settings.addEventonClick > 1 % Adding new interval
                    app.polygon1.coords = [app.polygon1.coords;t_click];
                    app.polygon1.counter = app.polygon1.counter +1;

                    n_points = numel(app.polygon1.coords);
                    app.polygon1.handle2(app.polygon1.counter) = line(app.UI.plot_axis1,app.polygon1.coords(end)*[1,1]- app.UI.t0,[0,1],'color',[0.5 0.5 0.5], 'HitTest','off');
                    if n_points>1
                        n_even_points = floor(n_points/2)*2;
                        statesData = app.polygon1.coords(1:n_even_points);
                        statesData = reshape(statesData,2,[])';
                        if app.UI.settings.addEventonClick == 2
                            clr = 'b';
                        else
                            clr = 'r';
                        end
                        app.polygon1.handle(app.polygon1.counter) = plotStates(statesData(end,:),clr);
                    else
                        % polygon1.handle(polygon1.counter) = [];
                    end

                    if app.polygon1.counter > 1
                        set(app.polygon1.handle2(app.polygon1.counter-1),'Visible','off');
                    end
                else % Otherwise show cursor time
                    app.UI.elements.lower.performance.String = ['Cursor: ',num2str(t_click),' sec'];
                end

            case 'alt' % right mouse button

                % Removing/flagging events
                if app.UI.settings.addEventonClick == 1 && ~isempty(app.data.events.(app.UI.settings.eventData).added)
                    idx3 = find(app.data.events.(app.UI.settings.eventData).added >= app.UI.t0 & app.data.events.(app.UI.settings.eventData).added <= app.UI.t0+app.UI.settings.windowDuration);
                    if any(idx3)
                        eventsInWindow = app.data.events.(app.UI.settings.eventData).added(idx3);
                        [~,idx] = min(abs(eventsInWindow-t_click));
                        t_click = app.data.events.(app.UI.settings.eventData).added(idx3(idx));
                        app.data.events.(app.UI.settings.eventData).added(idx3(idx)) = [];
                        refreshOverviewLanes
                        app.UI.elements.lower.performance.String = ['Event deleted: ',num2str(t_click),' sec'];
                        app.UI.settings.addEventonClick = 0;
                        uiresume(app.UI.fig);
                    else
                        app.UI.settings.addEventonClick = 0;
                        uiresume(app.UI.fig);
                    end

                elseif app.UI.settings.addEventonClick > 1 % Adding or delete interval
                    if app.polygon1.counter >= 2
                        app.polygon1.cleanExit = 1;
                    end
                    set(app.UI.fig,'Pointer','arrow')
                    finishIntervalSelection(app.UI.settings.addEventonClick)
                    app.UI.settings.addEventonClick = 0;
                end

            case 'extend' % middle mouse button

                if app.UI.settings.addEventonClick > 1 % Adding new interval

                    if app.polygon1.counter > 1
                        app.polygon1.coords = app.polygon1.coords(1:end-1);
                        set(app.polygon1.handle(app.polygon1.counter),'Visible','off');
                        set(app.polygon1.handle2(app.polygon1.counter),'Visible','off');
                        app.polygon1.counter = app.polygon1.counter-1;
                        app.polygon1.handle2(app.polygon1.counter) = line(app.UI.plot_axis1,app.polygon1.coords(end)*[1,1],[0,1],'color',[0.5 0.5 0.5], 'HitTest','off');
                    elseif app.polygon1.counter < 2
                        app.UI.settings.addEventonClick = 0;
                        set(app.UI.fig,'Pointer','arrow')
                        uiresume(app.UI.fig);
                    end

                elseif app.UI.settings.showSpikes && ~app.UI.settings.normalClick

                    [~,In] = min(hypot((app.spikes_raster.x(:)-um_axes(1,1)),(app.spikes_raster.y(:)-um_axes(1,2))));
                    UID = app.spikes_raster.UID(In);
                    if ~isempty(UID)
                        highlightUnits(UID,[]);
                        [app.UI.selectedUnits,idxColors] = unique([UID,app.UI.selectedUnits],'stable');
                        app.UI.selectedUnitsColors = [app.UI.colorLine(app.UI.iLine,:); app.UI.selectedUnitsColors];
                        app.UI.selectedUnitsColors = app.UI.selectedUnitsColors(idxColors,:);
                        app.UI.elements.lower.performance.String = ['Unit(s) selected: ',num2str(app.UI.selectedUnits)];
                    end

                else

                    channels = sort([app.UI.channels{app.UI.settings.electrodeGroupsToPlot}]);
                    x1 = (ones(size(app.ephys.traces(:,channels),2),1)*[1:size(app.ephys.traces(:,channels),1)]/size(app.ephys.traces(:,channels),1)*app.UI.settings.windowDuration/app.UI.settings.columns)'+app.UI.settings.channels_relative_offset(channels);
                    y1 = (app.ephys.traces(:,channels)-app.UI.channelOffset(channels));
                    [~,In] = min(hypot((x1(:)-um_axes(1,1)),(y1(:)-um_axes(1,2))));
                    In = unique(floor(In/size(x1,1)))+1;
                    In = channels(In);

                    if ismember(In,app.UI.selectedChannels)
                        idxColors = In==app.UI.selectedChannels;
                        app.UI.selectedChannels(idxColors) = [];
                        app.UI.selectedChannelsColors(idxColors,:) = [];
                        trace_color = [0.5 0.5 0.5];
                        highlightTraces(In,trace_color)
                        if isempty(app.UI.selectedChannels)
                            app.UI.elements.lower.performance.String = ['Removed channel ',num2str(In)];
                        elseif length(app.UI.selectedChannels) == 1
                            app.UI.elements.lower.performance.String = ['Removed channel ',num2str(In),'. Remaining selected channel: ',num2str(app.UI.selectedChannels)];
                        else
                            app.UI.elements.lower.performance.String = ['Removed channel ',num2str(In),'. Remaining selected channels: ',num2str(app.UI.selectedChannels)];
                        end

                    else
                        highlightTraces(In,[])
                        [app.UI.selectedChannels,idxColors] = unique([In,app.UI.selectedChannels],'stable');
                        app.UI.selectedChannelsColors = [app.UI.colorLine(app.UI.iLine,:); app.UI.selectedChannelsColors];
                        app.UI.selectedChannelsColors = app.UI.selectedChannelsColors(idxColors,:);
                        if length(app.UI.selectedChannels) == 1
                            app.UI.elements.lower.performance.String = ['Selected channel: ',num2str(app.UI.selectedChannels)];
                        else
                            app.UI.elements.lower.performance.String = ['Selected channels: ',num2str(app.UI.selectedChannels)];
                        end
                    end
                end
            case 'open'
                resetZoom

            otherwise
                app.UI.elements.lower.performance.String = ['Cursor: ',num2str(t_click),' sec'];
        end
    end

    function ClickEpochs(~,~)
        app.UI.settings.stream = false;
        um_axes = get(app.UI.epochAxes,'CurrentPoint');
        t0_CurrentPoint = um_axes(1,1);

        switch get(app.UI.fig, 'selectiontype')
            case 'normal' % left mouse button

                % t0
                app.UI.t0 = t0_CurrentPoint;
                uiresume(app.UI.fig);

            case 'alt' % right mouse button

                % Onset of selected epoch
                t_startTimes = [];
                for i = 1:numel(app.data.session.epochs)
                    if isfield(app.data.session.epochs{i},'startTime')
                        t_startTimes(i) = app.data.session.epochs{i}.startTime;
                    else
                        t_startTimes(i) = 0;
                    end
                end
                t_startTimes = t_startTimes(t_startTimes < t0_CurrentPoint);
                if ~isempty(t_startTimes)
                    app.UI.t0 = max(t_startTimes);
                    uiresume(app.UI.fig);
                end

            case 'extend' % middle mouse button

                % Goes to closest event
                try
                    t_events = app.data.events.(app.UI.settings.eventData).time;
                    [~,idx] = min(abs(t_events-t0_CurrentPoint));
                    app.UI.t0 = t_events(idx)-app.UI.settings.windowDuration/2;
                    uiresume(app.UI.fig);
                end
            case 'open' % double click

            otherwise

        end
    end

    function resetZoom
        if app.UI.settings.showChannelNumbers
            set(app.UI.plot_axis1,'XLim',[-0.015*app.UI.settings.windowDuration,app.UI.settings.windowDuration],'YLim',[0,1])
        else
            set(app.UI.plot_axis1,'XLim',[0,app.UI.settings.windowDuration],'YLim',[0,1])
        end
    end

    function updateChanCoordsPlot(~,~)
        app.UI.settings.stream = false;
        pos = app.UI.plotpoints.roi_ChanCoords.Position;
        x1 = [pos(1),pos(1)+pos(3),pos(1)+pos(3),pos(1)];
        y1 = [pos(2),pos(2),pos(2)+pos(4),pos(2)+pos(4)];
        app.UI.settings.chanCoordsToPlot = find(inpolygon(app.data.session.extracellular.chanCoords.x,app.data.session.extracellular.chanCoords.y, x1 ,y1));

        updateChanCoordsColorHighlight
        initTraces
        uiresume(app.UI.fig);
    end

    function updateChanCoordsColorHighlight
        if isfield(app.data.session.extracellular,'chanCoords')
            try
                delete(app.UI.plotpoints.chanCoords)
            end
            for fn = 1:app.data.session.extracellular.nElectrodeGroups
                channels = intersect(app.data.session.extracellular.electrodeGroups.channels{fn},app.UI.settings.chanCoordsToPlot,'stable');
                if ~isempty(channels)
                    app.UI.plotpoints.chanCoords(fn) = line(app.UI.chanCoordsAxes,app.data.session.extracellular.chanCoords.x(channels),app.data.session.extracellular.chanCoords.y(channels),'color',0.8*app.UI.colors(fn,:),'Marker','.','linestyle','none','HitTest','off','markersize',10);
                end
            end
        end
    end

    function t0 = valid_t0(t0)
        t0 = min([max([0,floor(t0*app.data.session.extracellular.sr)/app.data.session.extracellular.sr]),app.UI.t_total-app.UI.settings.windowDuration]);
        if isnan(t0)
            t0 = 0;
        end
    end

    function [channel_out,channel_valid] = validate_channel(channel_field)
        channel_valid = true;
        channelnumber = str2num(channel_field);
        if isempty(channelnumber)
            channel_out = [];
        elseif isnumeric(channelnumber) && channelnumber > 0 && channelnumber <= app.data.session.extracellular.nChannels
            channel_out = ceil(channelnumber);
        else
            channel_out = 1;
            MsgLog('The channel is not valid',4);
            channel_valid = false;
        end
    end

    function editElectrodeGroups(~,~)
        app.UI.settings.electrodeGroupsToPlot = find([app.UI.table.electrodeGroups.Data{:,1}]);
        initTraces
        uiresume(app.UI.fig);
    end

    function editBrainregionList(~,~)
        brainRegions = fieldnames(app.data.session.brainRegions);
        app.UI.settings.brainRegionsToHide = brainRegions(~[app.UI.table.brainRegions.Data{:,1}]);
        initTraces
        uiresume(app.UI.fig);
    end

    function buttonChannelList(~,~)
        channelOrder = [app.data.session.extracellular.electrodeGroups.channels{:}];
        app.UI.settings.channelList = channelOrder(app.UI.listbox.channelList.Value);
        initTraces
        uiresume(app.UI.fig);
    end

    function editChannelTags(~,evnt)
        if evnt.Indices(1,2) == 6 & isnumeric(str2num(evnt.NewData))
            app.data.session.channelTags.(app.UI.table.channeltags.Data{evnt.Indices(1,1),2}).channels = str2num(evnt.NewData);
            initTraces
            uiresume(app.UI.fig);
        else
            app.UI.settings.channelTags.highlight = find([app.UI.table.channeltags.Data{:,3}]);
            app.UI.settings.channelTags.filter = find([app.UI.table.channeltags.Data{:,4}]);
            app.UI.settings.channelTags.hide = find([app.UI.table.channeltags.Data{:,5}]);
            initTraces
            uiresume(app.UI.fig);
        end
    end

    function ClicktoSelectFromTable(~,evnt)
        % Change colors of electrode groups
        if ~isempty(evnt.Indices) && size(evnt.Indices,1) == 1 && evnt.Indices(2) == 2
            colorpick = app.UI.colors(evnt.Indices(1),:);
            colorpick = userSetColor(colorpick,'Electrode group color');
            app.UI.colors(evnt.Indices(1),:) = colorpick;
            classColorsHex = rgb2hex(app.UI.colors);
            classColorsHex = cellstr(classColorsHex(:,2:end));
            colored_string = strcat('<html><BODY bgcolor="',classColorsHex','">&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;</BODY></html>');
            app.UI.table.electrodeGroups.Data{evnt.Indices(1),2} = colored_string{evnt.Indices(1)};
            initTraces
            updateChannelList
            updateChanCoordsColorHighlight
            uiresume(app.UI.fig);
        end
    end

    function ClicktoSelectFromTable2(~,evnt)
        if ~isempty(evnt.Indices) && size(evnt.Indices,1) == 1 && evnt.Indices(2) == 1 && isfield(app.UI,'colors_tags')
            colorpick = app.UI.colors_tags(evnt.Indices(1),:);
            colorpick = userSetColor(colorpick,'Channel tag color');
            app.UI.colors_tags(evnt.Indices(1),:) = colorpick;
            classColorsHex = rgb2hex(app.UI.colors_tags);
            classColorsHex = cellstr(classColorsHex(:,2:end));
            colored_string = strcat('<html><BODY bgcolor="',classColorsHex','">&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;</BODY></html>');
            app.UI.table.channeltags.Data{evnt.Indices(1),1} = colored_string{evnt.Indices(1)};
            uiresume(app.UI.fig);
        end
    end

    function table_events_click(~,evnt)
        if ~isempty(evnt.Indices) && size(evnt.Indices,1) == 1 && evnt.Indices(2) == 1 && isfield(app.UI,'colors_events')
            colorpick = app.UI.colors_events(evnt.Indices(1),:);
            colorpick = userSetColor(colorpick,'Channel tag color');
            app.UI.colors_events(evnt.Indices(1),:) = colorpick;
            classColorsHex = rgb2hex(app.UI.colors_events);
            classColorsHex = cellstr(classColorsHex(:,2:end));
            colored_string = strcat('<html><BODY bgcolor="',classColorsHex','">&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;</BODY></html>');
            app.UI.table.events_data.Data{evnt.Indices(1),1} = colored_string{evnt.Indices(1)};
            uiresume(app.UI.fig);
        end
    end

    function table_timeseries_click(~,evnt)
        if isfield(app.UI.data.detectecFiles,'timeseries') && ~isempty(evnt.Indices) && size(evnt.Indices,1) == 1 && evnt.Indices(2) == 1
            colorpick = app.UI.colors_timeseries(evnt.Indices(1),:);
            colorpick = userSetColor(colorpick,'Channel tag color');
            app.UI.colors_timeseries(evnt.Indices(1),:) = colorpick;
            classColorsHex = rgb2hex(app.UI.colors_timeseries);
            classColorsHex = cellstr(classColorsHex(:,2:end));
            colored_string = strcat('<html><BODY bgcolor="',classColorsHex','">&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;</BODY></html>');
            app.UI.table.timeseries_data.Data{evnt.Indices(1),1} = colored_string{evnt.Indices(1)};
            uiresume(app.UI.fig);
        end
    end

    function changePlotStyle(~,~)
        app.UI.settings.plotStyle = app.UI.panel.general.plotStyle.Value;
        initTraces
        app.UI.forceNewData = true;
        uiresume(app.UI.fig);
    end

    function changeColorScale(~,~)
        app.UI.settings.greyScaleTraces = app.UI.panel.general.colorScale.Value;
        uiresume(app.UI.fig);
    end

    function plotEnergy(~,~)
        if  app.UI.panel.general.plotEnergy.Value==1
            app.UI.settings.plotEnergy = true;
        else
            app.UI.settings.plotEnergy = false;
        end
        answer = app.UI.panel.general.energyWindow.String;
        if  ~isempty(answer) & isnumeric(str2num(answer))
            app.UI.settings.energyWindow = str2num(answer);
        end
        uiresume(app.UI.fig);
    end

    function extraSpacing(~,~)
        if app.UI.panel.general.extraSpacing.Value == 1
            app.UI.settings.extraSpacing = true;
        else
            app.UI.settings.extraSpacing = false;
        end
        initTraces
        uiresume(app.UI.fig);
    end

    function changeTraceFilter(src,~)
        enabled=app.UI.panel.general.filterToggle.Value || strcmp(src.Style,'edit');
        if ~enabled, app.UI.settings.filterTraces=false; uiresume(app.UI.fig); return; end
        try
            low=ce.data.parseNumericText(app.UI.panel.general.lowerBand.String,'Lower filter frequency',true);
            high=ce.data.parseNumericText(app.UI.panel.general.higherBand.String,'Higher filter frequency',true);
            sampleRate=app.ephys.sr;
            for value={low,high}
                if ~isempty(value{1}) && (~isscalar(value{1}) || value{1}<0 || value{1}>=sampleRate/2)
                    error('ce:ui:InvalidFilter','Filter cutoffs must be scalar frequencies below the displayed signal Nyquist frequency (%g Hz).',sampleRate/2);
                end
            end
            if isequal(low,0), low=[]; end
            if isequal(high,0), high=[]; end
            candidate=struct; if isfield(app.UI.settings,'filter'), candidate=app.UI.settings.filter; end
            candidate.lowerBand=low; candidate.higherBand=high;
            if isempty(low) && isempty(high), enabled=false;
            elseif isempty(low), [candidate.b1,candidate.a1]=butter(3,high/(sampleRate/2),'low');
            elseif isempty(high), [candidate.b1,candidate.a1]=butter(3,low/(sampleRate/2),'high');
            elseif low>=high, error('ce:ui:InvalidFilter','Lower filter cutoff must be below the higher cutoff.');
            else, [candidate.b1,candidate.a1]=butter(3,[low high]/(sampleRate/2),'bandpass'); end
        catch exception
            app.UI.panel.general.filterToggle.Value=app.UI.settings.filterTraces;
            MsgLog(exception.message,2); return
        end
        app.UI.settings.filter=candidate; app.UI.settings.filterTraces=logical(enabled);
        app.UI.panel.general.filterToggle.Value=enabled;
        uiresume(app.UI.fig);
    end

    function updateElectrodeGroupsList
        % Updates the list of electrode groups

        if isfield(app.data.session.extracellular,'electrodeGroups')
            tableData = {};
            if isfield(app.data.session.extracellular,'electrodeGroups') && isfield(app.data.session.extracellular.electrodeGroups,'channels') && isnumeric(app.data.session.extracellular.electrodeGroups.channels)
                app.data.session.extracellular.electrodeGroups.channels = num2cell(app.data.session.extracellular.electrodeGroups.channels,2)';
            end

            if ~isempty(app.data.session.extracellular.electrodeGroups.channels) && ~isempty(app.data.session.extracellular.electrodeGroups.channels{1})
                nTotal = numel(app.data.session.extracellular.electrodeGroups.channels);
            else
                nTotal = 0;
            end
            classColorsHex = rgb2hex(app.UI.colors);
            classColorsHex = cellstr(classColorsHex(:,2:end));
            colored_string = strcat('<html><BODY bgcolor="',classColorsHex','">&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;</BODY></html>');

            for fn = 1:nTotal
                tableData{fn,1} = true;
                tableData{fn,2} = colored_string{fn};
                tableData{fn,3} = [num2str(fn),' (',num2str(length(app.data.session.extracellular.electrodeGroups.channels{fn})),')'];
                tableData{fn,4} = ['<HTML>' num2str(app.data.session.extracellular.electrodeGroups.channels{fn})];
                if isfield(app.data.session.extracellular.electrodeGroups,'label') && numel(app.data.session.extracellular.electrodeGroups.label)>=fn && ~isempty(app.data.session.extracellular.electrodeGroups.label{fn})
                    tableData{fn,5} = app.data.session.extracellular.electrodeGroups.label{fn};
                else
                    tableData{fn,5} = '';
                end

            end
            app.UI.table.electrodeGroups.Data = tableData;
        else
            app.UI.table.electrodeGroups.Data = {false,'','','',''};
        end
        app.UI.settings.electrodeGroupsToPlot = 1:app.data.session.extracellular.nElectrodeGroups;
    end

    function updateChannelList
        if isfield(app.data.session.extracellular,'electrodeGroups')

            app.UI.settings.channelList = [app.data.session.extracellular.electrodeGroups.channels{:}];
            colored_string = DefineChannelListColors;
            app.UI.listbox.channelList.String = colored_string(app.UI.settings.channelList);
            app.UI.listbox.channelList.Max = numel(app.UI.settings.channelList);
            app.UI.listbox.channelList.Value = 1:numel(app.UI.settings.channelList);
        else
            app.UI.settings.channelList = [];
            app.UI.listbox.channelList.String = {''};
            app.UI.listbox.channelList.Max = 1;
            app.UI.listbox.channelList.Value = 1;
        end

        function colored_string = DefineChannelListColors
            groupColorsHex = rgb2hex(app.UI.colors*0.7);
            groupColorsHex = cellstr(groupColorsHex(:,2:end));
            channelColorsHex = repmat({''},numel(app.UI.settings.channelList),1);
            for fn = 1:size(groupColorsHex,1)
                channelColorsHex(app.data.session.extracellular.electrodeGroups.channels{fn}) = groupColorsHex(fn);
            end

            classNumbers = cellstr(num2str([1:length(app.UI.settings.channelList)]'));
            classNumbers = regexprep(classNumbers, ' ', '&nbsp;&nbsp;');
            colored_string = strcat('<html><BODY bgcolor="',channelColorsHex,'">&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<font color="white">Channel&nbsp;&nbsp;', classNumbers, '&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;</font></BODY>',classNumbers, '.&nbsp;</html>');
        end
    end

    function updateBrainRegionList
        if isfield(app.data.session,'brainRegions') & ~isempty(app.data.session.brainRegions)
            brainRegions = fieldnames(app.data.session.brainRegions);
            tableData = {};
            for fn = 1:numel(brainRegions)
                tableData{fn,1} = true;
                tableData{fn,2} = brainRegions{fn};
                tableData{fn,3} = [num2str(app.data.session.brainRegions.(brainRegions{fn}).channels)];
                tableData{fn,4} = [num2str(app.data.session.brainRegions.(brainRegions{fn}).electrodeGroups)];
            end
            app.UI.settings.brainRegionsToHide = [];
        else
            tableData = {false,'','',''};
        end
        app.UI.table.brainRegions.Data =  tableData;
    end

    function updateEventsDataList
        % Updates the list of events
        tableData = {};
        if isfield(app.UI.data.detectecFiles,'events') && ~isempty(app.UI.data.detectecFiles.events)
            app.UI.colors_events = lines(numel(app.UI.data.detectecFiles.events))*0.8;
            classColorsHex = rgb2hex(app.UI.colors_events);
            classColorsHex = cellstr(classColorsHex(:,2:end));
            colored_string = strcat('<html><BODY bgcolor="',classColorsHex','">&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;</BODY></html>');
            eventFiles = app.UI.data.detectecFiles.events;
            nTags = numel(eventFiles);
            for i = 1:nTags
                tableData{i,1} = colored_string{i};
                tableData{i,2} = eventFiles{i};
                tableData{i,3} = false;
                tableData{i,4} = false;
                tableData{i,5} = false;
            end
            app.UI.table.events_data.Data = tableData;
            app.UI.settings.showEventsBelowTrace = false(1,numel(app.UI.data.detectecFiles.events));
            app.UI.settings.showEvents = false(1,numel(app.UI.data.detectecFiles.events));
        else
            app.UI.table.events_data.Data =  {''};
        end
    end

    function updateTimeSeriesDataList2
        if isfield(app.UI.data.detectecFiles,'timeseries') && ~isempty(app.UI.data.detectecFiles.timeseries)
            app.UI.panel.timeseries.files.String = app.UI.data.detectecFiles.timeseries;
            app.UI.settings.timeseriesData = app.UI.data.detectecFiles.timeseries{1};
        else
            app.UI.panel.timeseries.files.String = {''};
        end

        % Updates the list of timeseries
        tableData = {'','',false,'Full trace','',''};
        if isfield(app.UI.data.detectecFiles,'timeseries') && ~isempty(app.UI.data.detectecFiles.timeseries)
            app.UI.colors_timeseries = lines(numel(app.UI.data.detectecFiles.timeseries))*0.8;
            classColorsHex = rgb2hex(app.UI.colors_timeseries);
            classColorsHex = cellstr(classColorsHex(:,2:end));
            colored_string = strcat('<html><BODY bgcolor="',classColorsHex','">&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;</BODY></html>');
            timeseriesFiles = app.UI.data.detectecFiles.timeseries;
            nTags = numel(timeseriesFiles);
            for i = 1:nTags
                tableData{i,1} = colored_string{i}; % Color
                tableData{i,2} = timeseriesFiles{i}; % Name
                tableData{i,3} = false; % Show
                tableData{i,4} = 'Full trace'; % Range selection {'Full trace','Window','Custom'}
                tableData{i,5} = '0 1'; % Custom range
                tableData{i,6} = ''; % Channels
                app.UI.settings.timeseries.(timeseriesFiles{i}).show = false;
                app.UI.settings.timeseries.(timeseriesFiles{i}).custom = [0 1];
            end
            app.UI.table.timeseries_data.Data = tableData;
            app.UI.settings.showTimeseries = false(1,numel(app.UI.data.detectecFiles.timeseries));
        else
            app.UI.table.timeseries_data.Data =  tableData;
        end
    end

    function updateTimeSeriesDataList % binary files
        if isfield(app.data.session,'timeSeries') & ~isempty(app.data.session.timeSeries)
            timeSeries = fieldnames(app.data.session.timeSeries);
            tableData = {};
            for fn = 1:numel(timeSeries)
                tableData{fn,1} = false;
                tableData{fn,2} = timeSeries{fn};
                tableData{fn,3} = (app.data.session.timeSeries.(timeSeries{fn}).fileName);
                tableData{fn,4} = [num2str(app.data.session.timeSeries.(timeSeries{fn}).nChannels)];

                % Defining channel labels
                app.UI.settings.traceLabels.(timeSeries{fn}) = strcat(repmat({timeSeries{fn}},app.data.session.timeSeries.(timeSeries{fn}).nChannels,1),num2str([1:app.data.session.timeSeries.(timeSeries{fn}).nChannels]'));
                if isfield(app.data.session,'inputs')
                    inputs = fieldnames(app.data.session.inputs);
                    for i = 1:numel(inputs)
                        try
                            app.UI.settings.traceLabels.(timeSeries{fn})(app.data.session.inputs.(inputs{i}).channels) = {[app.UI.settings.traceLabels.(timeSeries{fn}){app.data.session.inputs.(inputs{i}).channels},': ',inputs{i}]};
                        end
                    end
                end
            end
        else
            tableData = {false,'','',''};
        end
        app.UI.table.timeseriesdata.Data =  tableData;
    end

    function updateChannelTags
        % Updates the list of channelTags
        tableData = {};
        if isfield(app.data.session,'channelTags') && ~isempty(fieldnames(app.data.session.channelTags))
            app.UI.colors_tags = jet(numel(fieldnames(app.data.session.channelTags)))*0.8;
            classColorsHex = rgb2hex(app.UI.colors_tags);
            classColorsHex = cellstr(classColorsHex(:,2:end));
            colored_string = strcat('<html><BODY bgcolor="',classColorsHex','">&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;</BODY></html>');
            app.UI.channelTags = fieldnames(app.data.session.channelTags);
            nTags = numel(app.UI.channelTags);
            for i = 1:nTags
                tableData{i,1} = colored_string{i};
                tableData{i,2} = app.UI.channelTags{i};
                tableData{i,3} = false;
                tableData{i,4} = false;
                tableData{i,5} = false;
                if isfield(app.data.session.channelTags.(app.UI.channelTags{i}),'channels')
                    tableData{i,6} = num2str(app.data.session.channelTags.(app.UI.channelTags{i}).channels);
                else
                    tableData{i,6} = '';
                end
                if isfield(app.data.session.channelTags.(app.UI.channelTags{i}),'groups')
                    tableData{i,7} = num2str(app.data.session.channelTags.(app.UI.channelTags{i}).groups);
                else
                    tableData{i,7} = '';
                end

            end
            app.UI.table.channeltags.Data = tableData;
        else
            app.UI.table.channeltags.Data =  {''};
        end
    end

% % Spikes functions
    function toogleDetectSpikes(~,~)
        try
            threshold=ce.data.parseScalarInput(app.UI.panel.general.detectThreshold.String,'Spike threshold (uV)',-inf,inf,false);
        catch exception
            app.UI.panel.general.detectThreshold.String=num2str(app.UI.settings.spikesDetectionThreshold);
            app.UI.panel.general.detectSpikes.Value=app.UI.settings.detectSpikes;
            MsgLog(exception.message,2); return
        end
        % The threshold is shared with the activity map, even when trace
        % detection is unchecked. Signed threshold and both-polarity mode
        % have the same meaning in both views; their filter bands differ.
        app.UI.settings.spikesDetectionThreshold=threshold;
        app.UI.settings.detectSpikes=logical(app.UI.panel.general.detectSpikes.Value);
        updateChannelInset;
        initTraces
        uiresume(app.UI.fig);
    end

    function toogleDetectEvents(~,~)
        if app.UI.panel.general.detectEvents.Value == 1
            app.UI.settings.detectEvents = true;
            if isnumeric(str2num(app.UI.panel.general.eventThreshold.String))
                app.UI.settings.eventThreshold = str2num(app.UI.panel.general.eventThreshold.String);
            end
        else
            app.UI.settings.detectEvents = false;
        end
        initTraces
        uiresume(app.UI.fig);
    end

% % Event functions
    function setEventData(src,evnt)
        table_call_column = evnt.Indices(2);
        table_call_row = evnt.Indices(1);
        value1 = evnt.EditData;
        eventName = app.UI.data.detectecFiles.events{table_call_row};
        if table_call_column==3 % Show
            if value1
                app.UI.settings.eventData = eventName;
                app.UI.settings.showEvents(table_call_row) = true;
                showEvents(table_call_row)
                app.UI.table.events_data.Data(:,4) = {false};
                app.UI.table.events_data.Data{table_call_row,4} = true;
                setActiveEvents(value1)
            else
                app.UI.settings.showEvents(table_call_row) = false;
                app.UI.table.events_data.Data{table_call_row,4} = false;
                if strcmp(app.UI.settings.eventData,eventName) && any(app.UI.settings.showEvents)
                    idx = find(app.UI.settings.showEvents);
                    eventName = app.UI.data.detectecFiles.events{idx(1)};
                    app.UI.table.events_data.Data{idx(1),4} = true;
                    app.UI.settings.eventData = eventName;
                    setActiveEvents(true)
                else
                    setActiveEvents(false)
                end
                initTraces
                uiresume(app.UI.fig);
            end
        elseif table_call_column==4 % Active
            if value1
                if src.Data{table_call_row,3}
                    app.UI.settings.eventData = eventName;
                    app.UI.table.events_data.Data(:,4) = {false};
                    app.UI.table.events_data.Data{table_call_row,4} = true;
                    setActiveEvents(value1)
                else
                    app.UI.table.events_data.Data{table_call_row,4} = false;
                end
                uiresume(app.UI.fig);
            else
                app.UI.table.events_data.Data{table_call_row,4} = true;
            end
        elseif table_call_column==5 % Below
            if value1
                app.UI.settings.showEventsBelowTrace(table_call_row) = true;
            else
                app.UI.settings.showEventsBelowTrace(table_call_row) = false;
            end
            initTraces
            uiresume(app.UI.fig);
        end
    end

    function showEvents(table_call_row)
        % Loading event data
        if exist(fullfile(app.basepath,[app.basename,'.',app.UI.settings.eventData,'.events.mat']),'file')
            if ~isfield(app.data,'events') || ~isfield(app.data.events,app.UI.settings.eventData)
                eventFile=fullfile(app.basepath,[app.basename,'.',app.UI.settings.eventData,'.events.mat']);
                eventRevision=ce.pipeline.fileFingerprint(eventFile);
                app.data.events.(app.UI.settings.eventData) = ce.io.loadStruct(app.UI.settings.eventData,'events','basepath',app.basepath,'basename',app.basename);
                ce.curation.verifyFileRevision(eventFile,eventRevision);
                if ~isfield(app.data.events.(app.UI.settings.eventData),'time')
                    if isfield(app.data.events.(app.UI.settings.eventData),'peaks')
                        app.data.events.(app.UI.settings.eventData).time = app.data.events.(app.UI.settings.eventData).peaks;
                    elseif isfield(app.data.events.(app.UI.settings.eventData),'timestamps')
                        app.data.events.(app.UI.settings.eventData).time = app.data.events.(app.UI.settings.eventData).timestamps(:,1);
                    end
                end
                app.UI.eventRevisions.(app.UI.settings.eventData)=eventRevision;
                app.UI.savedDraft.events.(app.UI.settings.eventData)=app.data.events.(app.UI.settings.eventData);
                app.data.events.(app.UI.settings.eventData)=recoverDraft(eventFile,app.data.events.(app.UI.settings.eventData));
            end
            app.UI.settings.showEvents(table_call_row) = true;
        else
            app.UI.settings.showEvents(table_call_row) = false;
            app.UI.table.events_data.Data{table_call_row,3} = false;
        end
        refreshOverviewLanes
        initTraces
        uiresume(app.UI.fig);
    end

    function setActiveEvents(state_value1)
        if ishandle(app.epoch_plotElements.events)
            delete(app.epoch_plotElements.events)
        end

        if state_value1
            app.UI.panel.events.eventNumber.String = num2str(app.UI.settings.iEvent);
            app.UI.panel.events.eventCount.String = ['nEvents: ' num2str(numel(app.data.events.(app.UI.settings.eventData).time))];
            if ~isfield(app.data.events.(app.UI.settings.eventData),'flagged')
                app.data.events.(app.UI.settings.eventData).flagged = [];
            end
            app.UI.panel.events.flagCount.String = ['nFlags: ', num2str(numel(app.data.events.(app.UI.settings.eventData).flagged))];
        else
            app.UI.panel.events.eventNumber.String = '';
            app.UI.panel.events.flagCount.String = '';
            app.UI.panel.events.eventCount.String =  '';
        end
        refreshOverviewLanes
    end

    function processing_steps(~,~)
        % Determines if processing steps should be plotted
        if app.UI.panel.events.processing_steps.Value == 1
            app.UI.settings.processing_steps = true;
        else
            app.UI.settings.processing_steps = false;
        end
        initTraces
        uiresume(app.UI.fig);
    end

    function showBehaviorBelowTrace(~,~)
        if app.UI.panel.behavior.showBehaviorBelowTrace.Value == 1
            app.UI.settings.showBehaviorBelowTrace = true;
        else
            app.UI.settings.showBehaviorBelowTrace = false;
        end
        initTraces
        uiresume(app.UI.fig);
    end

    function plotBehaviorLinearized(~,~)
        if app.UI.panel.behavior.plotBehaviorLinearized.Value == 1
            app.UI.settings.plotBehaviorLinearized = true;
        else
            app.UI.settings.plotBehaviorLinearized = false;
            app.UI.panel.behavior.plotBehaviorLinearized.Value = 0;
        end
        initTraces
        uiresume(app.UI.fig);
    end

    function showEventsIntervals(~,~)
        if app.UI.panel.events.showEventsIntervals.Value == 1
            app.UI.settings.showEventsIntervals = true;
        else
            app.UI.settings.showEventsIntervals = false;
        end
        initTraces
        uiresume(app.UI.fig);
    end

    function nextEvent(~,~)
        app.UI.settings.stream = false;
        if any(app.UI.settings.showEvents)
            idx = 1:numel(app.data.events.(app.UI.settings.eventData).time);
            app.UI.settings.iEvent1 = find(app.data.events.(app.UI.settings.eventData).time(idx)>app.UI.t0+app.UI.settings.windowDuration/2,1);
            app.UI.settings.iEvent = idx(app.UI.settings.iEvent1);
            if ~isempty(app.UI.settings.iEvent)
                app.UI.panel.events.eventNumber.String = num2str(app.UI.settings.iEvent);
                app.UI.t0 = app.data.events.(app.UI.settings.eventData).time(app.UI.settings.iEvent)-app.UI.settings.windowDuration/2;
                uiresume(app.UI.fig);
            end
        end
    end

    function gotoEvents(~,~)
        app.UI.settings.stream=false;
        if any(app.UI.settings.showEvents)
            try, index=ce.data.parseScalarInput(app.UI.panel.events.eventNumber.String,'Event index',1,numel(app.data.events.(app.UI.settings.eventData).time),true);
            catch exception, MsgLog(exception.message,2); return; end
            app.UI.settings.iEvent=index; app.UI.panel.events.eventNumber.String=num2str(index);
            app.UI.t0=app.data.events.(app.UI.settings.eventData).time(index)-app.UI.settings.windowDuration/2;
            uiresume(app.UI.fig);
        end
    end
    function previousEvent(~,~)
        app.UI.settings.stream = false;
        if any(app.UI.settings.showEvents)
            idx = 1:numel(app.data.events.(app.UI.settings.eventData).time);
            app.UI.settings.iEvent1 = find(app.data.events.(app.UI.settings.eventData).time(idx)<app.UI.t0+app.UI.settings.windowDuration/2,1,'last');
            app.UI.settings.iEvent = idx(app.UI.settings.iEvent1);
            if ~isempty(app.UI.settings.iEvent)
                app.UI.panel.events.eventNumber.String = num2str(app.UI.settings.iEvent);
                app.UI.t0 = app.data.events.(app.UI.settings.eventData).time(app.UI.settings.iEvent)-app.UI.settings.windowDuration/2;
                uiresume(app.UI.fig);
            end
        end
    end

    function randomEvent(~,~)
        app.UI.settings.stream = false;
        if any(app.UI.settings.showEvents)
            app.UI.settings.iEvent = ceil(numel(app.data.events.(app.UI.settings.eventData).time)*rand(1));
            app.UI.panel.events.eventNumber.String = num2str(app.UI.settings.iEvent);
            app.UI.t0 = app.data.events.(app.UI.settings.eventData).time(app.UI.settings.iEvent)-app.UI.settings.windowDuration/2;
            uiresume(app.UI.fig);
        end
    end

    function nextPowerEvent(~,~)
        app.UI.settings.stream = false;
        if any(app.UI.settings.showEvents) && isfield(app.data.events.(app.UI.settings.eventData),'peakNormedPower')
            [~,idx] = sort(app.data.events.(app.UI.settings.eventData).peakNormedPower,'descend');
            test = find(idx==app.UI.settings.iEvent);
            if ~isempty(test) && test < numel(idx) && test >= 1
                app.UI.settings.iEvent = idx(test+1);
                app.UI.panel.events.eventNumber.String = num2str(app.UI.settings.iEvent);
                app.UI.t0 = app.data.events.(app.UI.settings.eventData).time(app.UI.settings.iEvent)-app.UI.settings.windowDuration/2;
                uiresume(app.UI.fig);
            end
        end
    end

    function previousPowerEvent(~,~)
        app.UI.settings.stream = false;
        if any(app.UI.settings.showEvents) && isfield(app.data.events.(app.UI.settings.eventData),'peakNormedPower')
            [~,idx] = sort(app.data.events.(app.UI.settings.eventData).peakNormedPower,'descend');
            test = find(idx==app.UI.settings.iEvent);
            if ~isempty(test) &&  test <= numel(idx) && test > 1
                app.UI.settings.iEvent = idx(test-1);
                app.UI.panel.events.eventNumber.String = num2str(app.UI.settings.iEvent);
                app.UI.t0 = app.data.events.(app.UI.settings.eventData).time(app.UI.settings.iEvent)-app.UI.settings.windowDuration/2;
                uiresume(app.UI.fig);
            end
        end
    end

    function maxPowerEvent(~,~)
        app.UI.settings.stream = false;
        if any(app.UI.settings.showEvents) && isfield(app.data.events.(app.UI.settings.eventData),'peakNormedPower')
            [~,app.UI.settings.iEvent] = max(app.data.events.(app.UI.settings.eventData).peakNormedPower);
            app.UI.panel.events.eventNumber.String = num2str(app.UI.settings.iEvent);
            app.UI.t0 = app.data.events.(app.UI.settings.eventData).time(app.UI.settings.iEvent)-app.UI.settings.windowDuration/2;
            uiresume(app.UI.fig);
        end
    end

    function minPowerEvent(~,~)
        app.UI.settings.stream = false;
        if any(app.UI.settings.showEvents) && isfield(app.data.events.(app.UI.settings.eventData),'peakNormedPower')
            [~,app.UI.settings.iEvent] = min(app.data.events.(app.UI.settings.eventData).peakNormedPower);
            app.UI.panel.events.eventNumber.String = num2str(app.UI.settings.iEvent);
            app.UI.t0 = app.data.events.(app.UI.settings.eventData).time(app.UI.settings.iEvent)-app.UI.settings.windowDuration/2;
            uiresume(app.UI.fig);
        end
    end

    function flagEvent(~,~)
        app.UI.settings.stream = false;
        if any(app.UI.settings.showEvents)
            if ~isfield(app.data.events.(app.UI.settings.eventData),'flagged')
                app.data.events.(app.UI.settings.eventData).flagged = [];
            end
            idx = find(app.data.events.(app.UI.settings.eventData).time==app.UI.t0+app.UI.settings.windowDuration/2);
            if ~isempty(idx)
                if any(app.data.events.(app.UI.settings.eventData).flagged == idx)
                    idx2 = find(app.data.events.(app.UI.settings.eventData).flagged == idx);
                    app.data.events.(app.UI.settings.eventData).flagged(idx2) = [];
                else
                    app.data.events.(app.UI.settings.eventData).flagged = unique([app.data.events.(app.UI.settings.eventData).flagged;idx]);
                end
            end
            app.UI.panel.events.flagCount.String = ['nFlags: ', num2str(numel(app.data.events.(app.UI.settings.eventData).flagged))];
            refreshOverviewLanes
            uiresume(app.UI.fig);
        end
    end

    function addEvent(~,~)
        app.UI.settings.stream = false;
        if any(app.UI.settings.showEvents)
            if ~isfield(app.data.events.(app.UI.settings.eventData),'added')
                app.data.events.(app.UI.settings.eventData).added = [];
            end
            app.UI.settings.addEventonClick = 1;
            app.UI.streamingText = text(app.UI.plot_axis1,app.UI.settings.windowDuration/2,1,'Adding events (single timestamps) to active events: Left click axes to add event - right click event to delete nearest added event','FontWeight', 'Bold','VerticalAlignment', 'top','HorizontalAlignment','center','color',app.UI.settings.primaryColor);
        else
            MsgLog('Before adding events you must open an event file',2);
        end
    end

    function addInterval(~,~)
        app.UI.settings.stream = false;
        if any(app.UI.settings.showEvents)
            if ~isfield(app.data.events.(app.UI.settings.eventData),'added_intervals')
                app.data.events.(app.UI.settings.eventData).added = [];
            end
            app.UI.settings.addEventonClick = 2;
            app.UI.streamingText = text(app.UI.plot_axis1,app.UI.settings.windowDuration/2,1,'Adding event intervals to active events: Left mouse click to define boundaries of intervals -  complete with right mouse click, cancel last point with middle mouse click','FontWeight', 'Bold','VerticalAlignment', 'top','HorizontalAlignment','center','color',app.UI.settings.primaryColor);

            hold(app.UI.plot_axis1, 'on');
            app.polygon1.handle = gobjects(0);
            app.polygon1.counter = 0;
            app.polygon1.cleanExit = 0;
            app.polygon1.coords = [];
            app.polygon1.handle2 = [];
            set(app.UI.fig,'Pointer','left')
        else
            MsgLog('Before adding events you must open an event file',2);
        end
    end

    function removeInterval(~,~)
        app.UI.settings.stream = false;
        if any(app.UI.settings.showEvents)
            if ~isfield(app.data.events.(app.UI.settings.eventData),'added_intervals')
                app.data.events.(app.UI.settings.eventData).added = [];
            end
            app.UI.settings.addEventonClick = 3;
            app.UI.streamingText = text(app.UI.plot_axis1,app.UI.settings.windowDuration/2,1,'Removing event intervals from active events: Left click axes to define interval - complete with right click, cancel last point with middle click','FontWeight', 'Bold','VerticalAlignment', 'top','HorizontalAlignment','center','color',app.UI.settings.primaryColor);

            hold(app.UI.plot_axis1, 'on');
            app.polygon1.handle = gobjects(0);
            app.polygon1.counter = 0;
            app.polygon1.cleanExit = 0;
            app.polygon1.coords = [];
            app.polygon1.handle2 = [];
            set(app.UI.fig,'Pointer','left')
        else
            MsgLog('Before adding events you must open an event file',2);
        end
    end

    function saveEventDraft(name)
        assert(isfield(app.UI.eventRevisions,name),'ce:curation:MissingRevision','Reload events before saving.');
        file=fullfile(app.basepath,[app.basename,'.',name,'.events.mat']);
        result=ce.curation.saveEventSnapshot(app.data.events.(name),file,name,app.UI.eventRevisions.(name));
        app.UI.eventRevisions.(name)=result.hash; app.UI.savedDraft.events.(name)=app.data.events.(name);
        retireDraft(file);
    end

    function saveEvent(~,~)
        if isfield(app.data,'events') && isfield(app.data.events,app.UI.settings.eventData)
            try
                saveEventDraft(app.UI.settings.eventData);
                MsgLog(['Events saved: ',app.UI.settings.eventData],2);
            catch exception
                MsgLog(['Events were not saved: ',exception.message],4);
            end
        end
    end

    function saveMetricsDraft
        file=fullfile(app.basepath,[app.basename,'.cell_metrics.cellinfo.mat']);
        result=ce.curation.saveMetricSnapshot(app.data.cell_metrics,file,app.UI.metricRevision);
        app.UI.metricRevision=result.hash; app.UI.savedDraft.cell_metrics=app.data.cell_metrics;
        retireDraft(file);
    end

    function saveCellMetrics(~,~)
        if isfield(app.data,'cell_metrics')
            try
                saveMetricsDraft;
                MsgLog('Cell metrics saved',2);
            catch exception
                MsgLog(['Cell metrics were not saved: ',exception.message],4);
            end
        end
    end

    function openCellExplorer(~,~)
        if isfield(app.data,'cell_metrics')
            candidate = CellExplorer('metrics',app.data.cell_metrics);
            try
                [metricToSpike,spikeToMetric]=ce.data.spikeMetricOrder(app.data.spikes,candidate);
            catch exception
                MsgLog(['Returned metrics not applied: ',exception.message],4); return
            end
            app.data.cell_metrics=candidate;
            app.UI.metricToSpike=metricToSpike; app.UI.spikeToMetric=spikeToMetric;
            initCellsTable; uiresume(app.UI.fig);
        end
    end

    % Time series
    function setTimeseriesData(src,evnt)
        if isfield(app.UI.data.detectecFiles,'timeseries')
            table_call_column = evnt.Indices(2);
            table_call_row = evnt.Indices(1);
            value1 = evnt.EditData;
            timeserieData = app.UI.data.detectecFiles.timeseries{table_call_row};
            if table_call_column==3 % Show
                if value1
                    app.UI.settings.timeserieData = timeserieData;
                    initTimeseries(timeserieData,table_call_row)
                else
                    app.UI.settings.timeseries.(timeserieData).show = false;
                    uiresume(app.UI.fig);
                end
            elseif table_call_column==4 % Range selection
                app.UI.settings.timeseries.(timeserieData).range = value1;
                uiresume(app.UI.fig);
            elseif table_call_column==5 % Custom range
                boundaries = eval(['[',value1,']']);
                if isnumeric(boundaries) && length(boundaries) == 2
                    app.UI.settings.timeseries.(timeserieData).custom = boundaries(1:2);
                end
                app.UI.table.timeseries_data.Data{table_call_row,5} = num2str(app.UI.settings.timeseries.(timeserieData).custom);
                uiresume(app.UI.fig);
            elseif table_call_column==6 % Channels
                try
                    channelist = eval(['[',value1,']']);
                catch
                    return
                end
                if app.UI.settings.timeseries.(timeserieData).show && isnumeric(channelist) && all(ismember(channelist,1:size(app.data.timeseries.(timeserieData).data,2)))
                    app.UI.settings.timeseries.(timeserieData).channels = channelist;
                    app.UI.table.timeseries_data.Data{table_call_row,6} = num2str(app.UI.settings.timeseries.(timeserieData).channels);
                end
                uiresume(app.UI.fig);
            end
        end
    end

    function initTimeseries(timeserieData,table_call_row)
        % Loading timeserie data
        if exist(fullfile(app.basepath,[app.basename,'.',timeserieData,'.timeseries.mat']),'file')
            if ~isfield(app.data,'timeseries') || ~isfield(app.data.timeseries,timeserieData)
                app.data.timeseries.(timeserieData) = ce.io.loadStruct(timeserieData,'timeseries','session',app.data.session);
                if size(app.data.timeseries.(timeserieData).timestamps,2)>1
                    app.data.timeseries.(timeserieData).timestamps = app.data.timeseries.(timeserieData).timestamps';
                end
                if size(app.data.timeseries.(timeserieData).data,1) ~= size(app.data.timeseries.(timeserieData).timestamps,1)
                    app.data.timeseries.(timeserieData).data = app.data.timeseries.(timeserieData).data';
                end
            end
            app.UI.settings.timeseries.(timeserieData).show = true;
            app.UI.settings.timeseries.(timeserieData).range = 'Full trace';
            app.UI.table.timeseries_data.Data{table_call_row,4} = 'Full trace'; % Range selection
            app.UI.settings.timeseries.(timeserieData).custom = [0 1];
            app.UI.table.timeseries_data.Data{table_call_row,5} = '0 1'; % Custom limits
            app.UI.settings.timeseries.(timeserieData).channels = 1:size(app.data.timeseries.(timeserieData).data,2);
            app.UI.table.timeseries_data.Data{table_call_row,6} = num2str(app.UI.settings.timeseries.(timeserieData).channels); % Channels

            app.UI.settings.timeseries.(timeserieData).lowerBoundary = min(app.data.timeseries.(timeserieData).data);
            app.UI.settings.timeseries.(timeserieData).upperBoundary = max(app.data.timeseries.(timeserieData).data);
        else
            app.UI.settings.timeseries.(timeserieData).show = false;
            app.UI.table.timeseries_data.Data{table_call_row,3} = false;
        end
        uiresume(app.UI.fig);
    end

% States
    function setStatesData(~,~)
        app.UI.settings.statesData = app.UI.panel.states.files.String{app.UI.panel.states.files.Value};
        app.UI.settings.showStates = false;
        showStates;
    end

    function showStates(~,~) % States (buzcode)
        if app.UI.settings.showStates
            app.UI.settings.showStates = false;
            app.UI.panel.states.showStates.Value = 0;
        elseif exist(fullfile(app.basepath,[app.basename,'.',app.UI.settings.statesData,'.states.mat']),'file')
            if ~isfield(app.data,'states') || ~isfield(app.data.states,app.UI.settings.statesData)
                app.data.states.(app.UI.settings.statesData) = ce.io.loadStruct(app.UI.settings.statesData,'states','session',app.data.session);
            end
            app.UI.settings.showStates = true;
            app.UI.panel.states.showStates.Value = 1;
            app.UI.panel.states.statesNumber.String = '1';
            if ~isfield(app.data.states.(app.UI.settings.statesData),'idx')
                if isfield(app.data.states.(app.UI.settings.statesData),'ints')
                    states = app.data.states.(app.UI.settings.statesData).ints;
                else
                    states = app.data.states.(app.UI.settings.statesData);
                end
                statenames = fieldnames(states);
                states_new = [];
                timestamps = [];
                for i = 1:length(statenames)
                    states_new = [states_new;i*ones(size(states.(statenames{i})))];
                    timestamps = [timestamps;states.(statenames{i})(:,1)];
                end
                app.data.states.(app.UI.settings.statesData).idx.states = states_new;
                app.data.states.(app.UI.settings.statesData).idx.timestamps = timestamps;
                app.data.states.(app.UI.settings.statesData).idx.statenames = statenames;
            end
            app.UI.panel.states.statesCount.String = ['nStates: ' num2str(numel(app.data.states.(app.UI.settings.statesData).idx.timestamps))];
        else
            app.UI.settings.showStates = false;
            app.UI.panel.states.showStates.Value = 0;
        end
        refreshOverviewLanes
        initTraces
        uiresume(app.UI.fig);
    end

    function previousStates(~,~)
        app.UI.settings.stream = false;
        if app.UI.settings.showStates
            timestamps = getTimestampsFromStates;
            idx = find(timestamps<app.UI.t0,1,'last');
            if ~isempty(idx)
                app.UI.t0 = timestamps(idx);
                app.UI.panel.states.statesNumber.String = num2str(idx);
                uiresume(app.UI.fig);
            end
        end
    end

    function nextStates(~,~)
        app.UI.settings.stream = false;
        if app.UI.settings.showStates
            timestamps = getTimestampsFromStates;
            idx = find(timestamps>app.UI.t0,1);
            if ~isempty(idx)
                app.UI.t0 = timestamps(idx);
                app.UI.panel.states.statesNumber.String = num2str(idx);
                uiresume(app.UI.fig);
            end
        end
    end

    function gotoState(~,~)
        app.UI.settings.stream = false;
        if app.UI.settings.showStates
            timestamps = getTimestampsFromStates;
            try, idx=ce.data.parseScalarInput(app.UI.panel.states.statesNumber.String,'State index',1,numel(timestamps),true);
            catch exception, MsgLog(exception.message,2); return; end
            if ~isempty(idx) && isnumeric(idx) && idx>0 && idx<=numel(timestamps)
                app.UI.t0 = timestamps(idx);
                uiresume(app.UI.fig);
            end
        end
    end

    function timestamps = getTimestampsFromStates
        timestamps = [];
        if isfield(app.data.states.(app.UI.settings.statesData),'ints')
            states1  = app.data.states.(app.UI.settings.statesData).ints;
        else
            states1  = app.data.states.(app.UI.settings.statesData);
        end
        timestamps1 = cellfun(@(fn) states1.(fn), setdiff(fieldnames(states1),{'idx','processinginfo','detectorinfo'}), 'UniformOutput', false);
        timestamps1 = vertcat(timestamps1{:});
        timestamps = [timestamps,timestamps1(:,1)];
        timestamps = sort(timestamps);
    end

    % Behavior
    function setBehaviorData(~,~)
        app.UI.settings.behaviorData = app.UI.panel.behavior.files.String{app.UI.panel.behavior.files.Value};
        app.UI.settings.showBehavior = false;
        showBehavior;
    end

    function showBehavior(~,~) % Behavior (CellExplorer/buzcode)
        if app.UI.panel.behavior.showBehavior.Value == 0
            app.UI.settings.showBehavior = false;
        elseif exist(fullfile(app.basepath,[app.basename,'.',app.UI.settings.behaviorData,'.behavior.mat']),'file')
            if ~isfield(app.data,'behavior') || ~isfield(app.data.behavior,app.UI.settings.behaviorData)
                temp = ce.io.loadStruct(app.UI.settings.behaviorData,'behavior','session',app.data.session);
                if ~isfield(temp,'timestamps')
                    MsgLog(['Failed to load behavior data - no timestamps: ' app.UI.settings.behaviorData],4);
                    app.UI.panel.behavior.showBehavior.Value = 0;
                    app.UI.settings.showBehavior = false;
                    return
                end
                app.data.behavior.(app.UI.settings.behaviorData) = temp;
                app.data.behavior.(app.UI.settings.behaviorData).limits.x = [min(app.data.behavior.(app.UI.settings.behaviorData).position.x),max(app.data.behavior.(app.UI.settings.behaviorData).position.x)];
                app.data.behavior.(app.UI.settings.behaviorData).limits.y = [min(app.data.behavior.(app.UI.settings.behaviorData).position.y),max(app.data.behavior.(app.UI.settings.behaviorData).position.y)];
                if ~isfield(app.data.behavior.(app.UI.settings.behaviorData).limits,'linearized') && isfield(app.data.behavior.(app.UI.settings.behaviorData).position,'linearized')
                    app.data.behavior.(app.UI.settings.behaviorData).limits.linearized = [min(app.data.behavior.(app.UI.settings.behaviorData).position.linearized),max(app.data.behavior.(app.UI.settings.behaviorData).position.linearized)];
                end
                if ~isfield(app.data.behavior.(app.UI.settings.behaviorData),'sr')
                    app.data.behavior.(app.UI.settings.behaviorData).sr = 1/diff(app.data.behavior.(app.UI.settings.behaviorData).timestamps(1:2));
                end
                if isfield(app.data.behavior.(app.UI.settings.behaviorData),'trials') && ~isempty(fieldnames(app.data.behavior.(app.UI.settings.behaviorData).trials))
                    app.UI.panel.behavior.showTrials.String = ['Trial data', fieldnames(app.data.behavior.(app.UI.settings.behaviorData).trials)];
                end
            end
            app.UI.settings.showBehavior = true;
        end
        initTraces
        uiresume(app.UI.fig);
    end

    function nextBehavior(~,~)
        app.UI.settings.stream = false;
        if app.UI.settings.showBehavior
            app.UI.t0 = app.data.behavior.(app.UI.settings.behaviorData).timestamps(end)-app.UI.settings.windowDuration;
            uiresume(app.UI.fig);
        end
    end

    function previousBehavior(~,~)
        app.UI.settings.stream = false;
        if app.UI.settings.showBehavior
            app.UI.t0 = app.data.behavior.(app.UI.settings.behaviorData).timestamps(1);
            uiresume(app.UI.fig);
        end
    end

    function initAnalysisToolsMenu
        if ~verLessThan('matlab', '9.3')
            menuLabel = 'Text';
            menuSelectedFcn = 'MenuSelectedFcn';
        else
            menuLabel = 'Label';
            menuSelectedFcn = 'Callback';
        end

        analysisTools = what('analysis_tools');
        analysisToolsPackages = analysisTools.packages;

        for j = 1:length(analysisToolsPackages)
            analysisTools = what(['analysis_tools/',analysisToolsPackages{j}]);
            analysisToolsOptions = cellfun(@(X) X(1:end-2),analysisTools.m,'UniformOutput', false);
            analysisToolsOptions(strcmpi(analysisToolsOptions,'wrapper_example')) = [];
            if ~isempty(analysisToolsOptions)
                app.UI.menu.analysis.(analysisToolsPackages{j}).topMenu = uimenu(app.UI.menu.analysis.topMenu,menuLabel,analysisToolsPackages{j},'Tag',analysisToolsPackages{j});
                for i = 1:length(analysisToolsOptions)
                    app.UI.menu.analysis.(analysisToolsPackages{j}).(analysisToolsOptions{i}) = uimenu(app.UI.menu.analysis.(analysisToolsPackages{j}).topMenu,menuLabel,analysisToolsOptions{i},menuSelectedFcn,@analysis_wrapper,'Tag',analysisToolsOptions{i});
                end
            end
        end
    end

    function summaryFigure(~,~)
        app.UI.settings.stream = false;
        % Spike data
        summaryfig = figure('name','Summary figure','Position',[50 50 1200 900],'visible','off');
        ax1 = axes(summaryfig,'XLim',[0,app.UI.t_total],'title','Summary figure','YLim',[0,1],'YTickLabel',[],'Color',app.UI.settings.background,'Position',[0.05 0.07 0.9 0.88],'XColor','k','TickDir','out'); hold on,
        xlabel('Time (s)')

        if app.UI.settings.showSpikes
            dataRange_spikes = app.UI.dataRange.spikes;
            temp = reshape(struct2array(app.UI.dataRange),2,[]);
            if ~app.UI.settings.spikesBelowTrace && ~isempty(temp(2,temp(2,:)<1))
                app.UI.dataRange.spikes(1) = max(temp(2,temp(2,:)<1));
            end
            app.UI.dataRange.spikes(2) = 0.97;
            spikesBelowTrace = app.UI.settings.spikesBelowTrace;
            app.UI.settings.spikesBelowTrace = true;

            plotSpikeData(0,app.UI.t_total,app.UI.settings.primaryColor,ax1)

            app.UI.dataRange.spikes = dataRange_spikes;
            app.UI.settings.spikesBelowTrace = spikesBelowTrace;

            if app.UI.settings.useSpikesYData
                spikes_sorting = app.UI.settings.spikesYData;
            elseif app.UI.settings.useMetrics
                spikes_sorting = app.UI.params.sortingMetric;
            else
                spikes_sorting = 'UID';
            end
            ylabel(['Neurons (sorting / ydata: ' spikes_sorting,')'],'interpreter','none'),
        end

        % KiloSort data
        if app.UI.settings.showKilosort
            plotKilosortData(app.UI.t0,app.UI.t0+app.UI.settings.windowDuration,'c')
        end

        % Klusta data
        if app.UI.settings.showKlusta
            plotKlustaData(app.UI.t0,app.UI.t0+app.UI.settings.windowDuration,'c')
        end

        % Spykingcircus data
        if app.UI.settings.showSpykingcircus
            plotSpykingcircusData(app.UI.t0,app.UI.t0+app.UI.settings.windowDuration,'c')
        end

        % Event data
        if any(app.UI.settings.showEvents)
            for i = 1:numel(app.UI.settings.showEvents)
                if app.UI.settings.showEvents(i)
                    eventName = app.UI.data.detectecFiles.events{i};
                    plotEventData(eventName,0,app.UI.t_total,app.UI.colors_events(i,:))
                end
            end
        end

        % Time series
        if any([app.UI.table.timeseries_data.Data{:,3}])
            for i = 1:length(app.UI.data.detectecFiles.timeseries)
                timeserieName = app.UI.data.detectecFiles.timeseries{i};
                if app.UI.settings.timeseries.(timeserieName).show
                    plotTimeseriesData(timeserieName,app.UI.t0,app.UI.t0+app.UI.settings.windowDuration,app.UI.colors_timeseries(i,:),2);
                end
            end
        end

        % States data
        if app.UI.settings.showStates
            plotTemporalStates(0,app.UI.t_total)
        end

        % Behavior
        if app.UI.settings.showBehavior
            plotBehavior(0,app.UI.t_total,'m')
        end

        % Trials
        if app.UI.settings.showTrials
            plotTrials(0,app.UI.t_total)
        end

        %Plotting epochs
        if isfield(app.data.session,'epochs')
            colors = 1-(1-lines(numel(app.data.session.epochs)))*0.7;
            for i = 1:numel(app.data.session.epochs)
                if isfield(app.data.session.epochs{i},'startTime') && isfield(app.data.session.epochs{i},'stopTime')
                    p1 = patch(ax1,[app.data.session.epochs{i}.startTime app.data.session.epochs{i}.stopTime  app.data.session.epochs{i}.stopTime app.data.session.epochs{i}.startTime],[0.990 0.990 0.999 0.999],colors(i,:),'EdgeColor',colors(i,:)*0.5,'HitTest','off');
                    alpha(p1,0.8);
                end
                if isfield(app.data.session.epochs{i},'startTime') && isfield(app.data.session.epochs{i},'name') && isfield(app.data.session.epochs{i},'behavioralParadigm')
                    text(app.data.session.epochs{i}.startTime,1,{app.data.session.epochs{i}.name;app.data.session.epochs{i}.behavioralParadigm},'color','k','VerticalAlignment', 'bottom','Margin',1,'interpreter','none','HitTest','off') %
%                     text(ax1,data.session.epochs{i}.startTime,1,[' ',num2str(i)],'color','k','VerticalAlignment', 'top','Margin',1,'interpreter','none','HitTest','off','fontweight', 'bold')
                elseif isfield(app.data.session.epochs{i},'startTime') && isfield(app.data.session.epochs{i},'name')
                    text(ax1,app.data.session.epochs{i}.startTime,1,[' ',app.data.session.epochs{i}.name],'color','k','VerticalAlignment', 'bottom','Margin',1,'interpreter','none','HitTest','off','fontweight', 'bold')
                elseif isfield(app.data.session.epochs{i},'startTime')
                    text(ax1,app.data.session.epochs{i}.startTime,1,[' ',num2str(i)],'color','k','VerticalAlignment', 'bottom','Margin',1,'interpreter','none','HitTest','off','fontweight', 'bold')
                end
            end
        end

        % Plotting current timepoint
        plot([app.UI.t0;app.UI.t0],[ax1.YLim(1);ax1.YLim(2)],'--b');

        movegui(summaryfig,'center'), set(summaryfig,'visible','on')
    end

    function analysis_wrapper(src,~)
        folder1 = src.Parent.Tag;
        function1 = src.Tag;

        % Older version of Matlab  did not support below line so introduced the switch
        % out = analysis_tools.(folder1).(function1)('ephys',ephys,'UI',UI,'data',data);
        switch(folder1)
            case 'behavior'
                out = analysis_tools.behavior.(function1)('ephys',app.ephys,'UI',app.UI,'data',app.data);
            case 'cell_metrics'
                out = analysis_tools.cell_metrics.(function1)('ephys',app.ephys,'UI',app.UI,'data',app.data);
            case 'events'
                out = analysis_tools.events.(function1)('ephys',app.ephys,'UI',app.UI,'data',app.data);
            case 'lfp'
                out = analysis_tools.lfp.(function1)('ephys',app.ephys,'UI',app.UI,'data',app.data);
            case 'session'
                out = analysis_tools.session.(function1)('ephys',app.ephys,'UI',app.UI,'data',app.data);
            case 'spikes'
                out = analysis_tools.spikes.(function1)('ephys',app.ephys,'UI',app.UI,'data',app.data);
            case 'states'
                out = analysis_tools.states.(function1)('ephys',app.ephys,'UI',app.UI,'data',app.data);
            case 'timeseries'
                out = analysis_tools.timeseries.(function1)('ephys',app.ephys,'UI',app.UI,'data',app.data);
            case 'traces'
                out = analysis_tools.traces.(function1)('ephys',app.ephys,'UI',app.UI,'data',app.data);
        end
        % Checking if any actions should be performed after the analysis is complete
        if ~isempty(out) && isfield(out,'refresh') && isfield(out.refresh, 'events') && out.refresh.events
            % Detecting CellExplorer/Buzcode files
            app.UI.data.detectecFiles = ce.io.listSessionFiles(app.UI.data.basepath,app.UI.data.basename);

            % Refreshing events: basename.*.events.mat
            updateEventsDataList

            out.refresh.events = false;

        elseif ~isempty(out) && isfield(out,'refresh') && isfield(out.refresh, 'timeseries') && out.refresh.timeseries
            % Detecting CellExplorer/Buzcode files
            app.UI.data.detectecFiles = ce.io.listSessionFiles(app.UI.data.basepath,app.UI.data.basename);

            % Refreshing timeseries: basename.*.timeseries.mat
            updateTimeSeriesDataList2

            out.refresh.timeseries = false;
        elseif ~isempty(out) && isfield(out,'refresh') && isfield(out.refresh, 'spikes') && out.refresh.spikes
            % Detecting CellExplorer/Buzcode files
            app.data = rmfield(app.data,'spikes');
            toggleSpikes

            out.refresh.spikes = false;
        end
    end

    function plotCSD(~,~)
        % Current source density plot
        % Original code from FMA
        % By Michaël Zugaro
        timeLine = [1:size(app.ephys.traces,1)]'/size(app.ephys.traces,1)*app.UI.settings.windowDuration/app.UI.settings.columns;
        for iShanks = app.UI.settings.electrodeGroupsToPlot
            channels = app.UI.channels{iShanks};
            [~,ia,~] = intersect(app.UI.channelOrder,channels,'stable');
            channels = app.UI.channelOrder(ia);
            if numel(channels)>3
                y = app.ephys.traces(:,channels);
                y = y - repmat(mean(y),length(timeLine),1);
                d = -diff(y,2,2);
                d = interp2(d);

                d = d(1:2:size(d,1),:);
                timeLine1 = timeLine+app.UI.settings.channels_relative_offset(channels(1));
                multiplier = -linspace(max(app.UI.channelOffset(channels)),min(app.UI.channelOffset(channels)),size(d,2));
                pcolor(app.UI.plot_axis1,timeLine1,multiplier,flipud(transpose(d)));
            end
        end

        set(app.UI.plot_axis1,'clim',[-0.05 0.05])
        shading interp;
    end

    function showTrials(~,~)
        if app.UI.panel.behavior.showTrials.Value == 1
            app.UI.settings.showTrials = false;
        else
            app.UI.settings.trialsData = app.UI.panel.behavior.showTrials.String{app.UI.panel.behavior.showTrials.Value};
            app.UI.settings.showTrials = true;
            app.UI.panel.behavior.trialNumber.String = '1';
            try
                app.UI.panel.behavior.trialCount.String = ['nTrials: ' num2str(app.data.behavior.(app.UI.settings.behaviorData).trials.(app.UI.settings.trialsData).nTrials)];
            end
        end
        initTraces
        uiresume(app.UI.fig);
    end

    function nextTrial(~,~)
        app.UI.settings.stream = false;
        if app.UI.settings.showTrials
            idx = find(app.data.behavior.(app.UI.settings.behaviorData).trials.(app.UI.settings.trialsData).start>app.UI.t0,1);
            if isempty(idx)
                idx = 1;
            end
            app.UI.t0 = app.data.behavior.(app.UI.settings.behaviorData).trials.(app.UI.settings.trialsData).start(idx);
            app.UI.panel.behavior.trialNumber.String = num2str(idx);
            uiresume(app.UI.fig);
        end
    end

    function previousTrial(~,~)
        app.UI.settings.stream = false;
        if app.UI.settings.showTrials
            idx = find(app.data.behavior.(app.UI.settings.behaviorData).trials.(app.UI.settings.trialsData).start<app.UI.t0,1,'last');
            if isempty(idx)
                idx = numel(app.data.behavior.(app.UI.settings.behaviorData).trials.(app.UI.settings.trialsData).start);
            end
            app.UI.t0 = app.data.behavior.(app.UI.settings.behaviorData).trials.(app.UI.settings.trialsData).start(idx);
            app.UI.panel.behavior.trialNumber.String = num2str(idx);
            uiresume(app.UI.fig);
        end
    end

    function gotoTrial(~,~)
        app.UI.settings.stream = false;
        if app.UI.settings.showTrials
            try, idx=ce.data.parseScalarInput(app.UI.panel.behavior.trialNumber.String,'Trial index',1,numel(app.data.behavior.(app.UI.settings.behaviorData).trials.(app.UI.settings.trialsData).start),true);
            catch exception, MsgLog(exception.message,2); return; end
            if ~isempty(idx) && isnumeric(idx) && idx>0 && idx<=numel(app.data.behavior.(app.UI.settings.behaviorData).trials.(app.UI.settings.trialsData).start)
                app.UI.t0 = app.data.behavior.(app.UI.settings.behaviorData).trials.(app.UI.settings.trialsData).start(idx);
                uiresume(app.UI.fig);
            end
        end

    end

    function tooglePopulationRate(~,~)
        try
            window=ce.data.parseScalarInput(app.UI.panel.spikes.populationRateWindow.String,'Population-rate window',realmin,inf,false);
            smoothing=ce.data.parseScalarInput(app.UI.panel.spikes.populationRateSmoothing.String,'Population-rate smoothing',0,inf,false);
        catch exception
            app.UI.panel.spikes.populationRate.Value=app.UI.settings.showPopulationRate;
            MsgLog(exception.message,2); return
        end
        app.UI.settings.populationRateWindow=window;
        app.UI.settings.populationRateSmoothing=smoothing;
        if app.UI.panel.spikes.populationRate.Value == 1
            app.UI.settings.showPopulationRate = true;
            app.UI.settings.populationRateBelowTrace = true;
%             if UI.panel.spikes.populationRateBelowTrace.Value == 1
%                UI.settings.populationRateBelowTrace = true;
%             else
%                 UI.settings.populationRateBelowTrace = false;
%             end
        else
            app.UI.settings.showPopulationRate = false;
        end
        initTraces
        uiresume(app.UI.fig);
    end

    function showKilosort(~,~)
        if app.UI.panel.spikesorting.showKilosort.Value == 1 && ~isfield(app.data,'spikes_kilosort')
            [file,path] = uigetfile('*.mat','Please select a KiloSort rez file for this session');
            if ~isequal(file,0)
                % Loading rez file
                load(fullfile(path,file),'rez');

                % Importing Kilosort data into spikes struct
                if size(rez.st3,2)>4
                    spikeClusters = uint32(rez.st3(:,5));
                    spike_cluster_index = uint32(spikeClusters); % -1 for zero indexing
                else
                    spikeTemplates = uint32(rez.st3(:,2));
                    spike_cluster_index = uint32(spikeTemplates); % -1 for zero indexing
                end

                spike_times = uint64(rez.st3(:,1));
                spike_amplitudes = rez.st3(:,3);
                spike_clusters = unique(spike_cluster_index);

                UID = 1;
                tol_ms = app.data.session.extracellular.sr/1100; % 1 ms tolerance in timestamp units
                for i = 1:length(spike_clusters)
                    spikes.ids{UID} = find(spike_cluster_index == spike_clusters(i));
                    tol = tol_ms/max(double(spike_times(spikes.ids{UID}))); % unique values within tol (=within 1 ms)
                    [spikes.ts{UID},ind_unique] = uniquetol(double(spike_times(spikes.ids{UID})),tol);
                    spikes.ids{UID} = spikes.ids{UID}(ind_unique);
                    spikes.times{UID} = spikes.ts{UID}/app.data.session.extracellular.sr;
                    spikes.cluID(UID) = spike_clusters(i);
                    spikes.total(UID) = length(spikes.ts{UID});
                    spikes.amplitudes{UID} = double(spike_amplitudes(spikes.ids{UID}));
                    try
                        [~,spikes.maxWaveformCh1(UID)] = max(abs(rez.U(:,rez.iNeigh(1,spike_clusters(i)),1)));
                    end
                    UID = UID+1;
                end
                spikes.numcells = numel(spikes.times);
                spikes.spindices = ce.processing.buildSpikeIndices(spikes.times);
                spikes.spindices(:,3) = spikes.maxWaveformCh1(spikes.spindices(:,2));

                app.data.spikes_kilosort = spikes;
                app.UI.settings.showKilosort = true;
                uiresume(app.UI.fig);
                MsgLog(['KiloSort data loaded succesful: ' app.basename],2)
            else
                app.UI.settings.showKilosort = false;
                app.UI.panel.spikesorting.showKilosort.Value = 0;
            end
        elseif app.UI.panel.spikesorting.showKilosort.Value == 1  && isfield(app.data,'spikes_kilosort')
            app.UI.settings.showKilosort = true;
            uiresume(app.UI.fig);
        else
            app.UI.settings.showKilosort = false;
            uiresume(app.UI.fig);
        end
        if app.UI.panel.spikesorting.kilosortBelowTrace.Value == 1
            app.UI.settings.kilosortBelowTrace = true;
        else
            app.UI.settings.kilosortBelowTrace = false;
        end
        initTraces
    end

    function showKlusta(~,~)
        if app.UI.panel.spikesorting.showKlusta.Value == 1 && ~isfield(app.data,'spikes_klusta')
            [file,path] = uigetfile('*.xml','Please select the klustakwik xml file for this session');
            if ~isequal(file,0)
                basename1 = file(1:end-4);
                spikes = ce.pipeline.loadSpikes('basepath',path,'basename',basename1,'format','klustakwik','saveMat',false,'getWaveformsFromDat',false,'getWaveformsFromSource',true);
                spikes.spindices = ce.processing.buildSpikeIndices(spikes.times);
                app.data.spikes_klusta = spikes;
                app.UI.settings.showKlusta = true;
                uiresume(app.UI.fig);
                MsgLog('Klustakwik data loaded succesful',2)
            else
                app.UI.settings.showKlusta = false;
                app.UI.panel.spikesorting.showKlusta.Value = 0;
                MsgLog('Failed to load KlustaKwik data',2)
            end
        elseif app.UI.panel.spikesorting.showKlusta.Value == 1  && isfield(app.data,'spikes_klusta')
            app.UI.settings.showKlusta = true;
            uiresume(app.UI.fig);
        else
            app.UI.settings.showKlusta = false;
            uiresume(app.UI.fig);
        end
        if app.UI.panel.spikesorting.klustaBelowTrace.Value == 1
            app.UI.settings.klustaBelowTrace = true;
        else
            app.UI.settings.klustaBelowTrace = false;
        end
        initTraces
    end

    function showSpykingcircus(~,~)
        if app.UI.panel.spikesorting.showSpykingcircus.Value == 1 && ~isfield(app.data,'spikes_spykingcircus')

            [file,path] = uigetfile('*.hdf5','Please select the Spyking Circus file for this session (hdf5 clusters)');
            if ~isequal(file,0)
                % Loading Spyking Circus file
                result_file = fullfile(path,file); % the user should use result.hdf5 which includes spiketimes of all templates (from the last template matching step)
                info = h5info(result_file);
                templates_file = replace(result_file,'result','templates'); % to read templates.hdf5 file
                % find max channel and correct for bad channels that are removed
                %preferred_electrodes = double(h5read(templates_file, '/electrodes')); % prefered electrode for every template may not be the maxCh
                bad_channels = app.data.session.channelTags.Bad.channels;
                bad_channels = sort(bad_channels); % in case they are not stored in Session in ascending order
                % extract templates for finding max channel
                temp_shape = double(h5read(templates_file, '/temp_shape'));
                Ne = temp_shape(1);
                Nt = temp_shape(2);
                N_templates = temp_shape(3)/2;
                temp_x = double(h5read(templates_file, '/temp_x') + 1);
                temp_y = double(h5read(templates_file, '/temp_y') + 1);
                temp_z = double(h5read(templates_file, '/temp_data'));
                tmp = sparse(temp_x, temp_y, temp_z, Ne*Nt, temp_shape(3));
                templates = reshape(full(tmp(:,1:N_templates)),Nt,Ne,N_templates); %spatiotemporal templates Nt*Ne*N_templates
                maxCh1 = zeros(N_templates,1);
                for i = 1:N_templates
                    template_i = templates(:,:,i);
                    [~, maxCh1(i,1)] = min(min(template_i,[],1));
                end
                %correct bad channel removal by Spyking_circus
                for i = 1:length(bad_channels)
                    ch = bad_channels(i);
                    mask = maxCh1>= ch;
                    maxCh1(mask) = maxCh1(mask)+1;
                end

                for i = 1: N_templates % which is equal to length(info.Groups(4).Datasets) = number of templates
                    spikes.times{i} = double(h5read(result_file,['/spiketimes/',info.Groups(4).Datasets(i).Name]))/app.data.session.extracellular.sr;
                    template_number = str2num(erase(info.Groups(4).Datasets(i).Name,'temp_'));
                    spikes.cluID(i) = template_number+1; %plus one since temps start with temp_0
                    spikes.total(i) = length(spikes.times{i});
                    spikes.maxWaveformCh1(i)=maxCh1(i); %preferred_electrodes(i);
                    spikes.ids{i} = spikes.cluID(i)*ones(size(spikes.times{i}));
                end

                spikes.numcells = numel(spikes.times);
                spikes.UID = 1:spikes.numcells;
                % generateSpinDices
                groups = cat(1,spikes.ids{:}); % from cell to array
                [alltimes,sortidx] = sort(cat(1,spikes.times{:})); % Sorting spikes
                spikes.spindices = [alltimes groups(sortidx)];


                % spikes = ce.pipeline.loadSpikes(data.session,'format','spykingcircus','saveMat',false,'getWaveformsFromDat',false,'getWaveformsFromSource',false);
                app.data.spikes_spykingcircus = spikes;
                app.UI.settings.showSpykingcircus = true;
                uiresume(app.UI.fig);
                MsgLog(['SpyKING circus data loaded succesful: ' app.basename],2)
            else
                app.UI.settings.showSpykingcircus = false;
                app.UI.panel.spikesorting.showSpykingcircus.Value = 0;
            end

        elseif app.UI.panel.spikesorting.showSpykingcircus.Value == 1  && isfield(app.data,'spikes_spykingcircus')
            app.UI.settings.showSpykingcircus = true;
            uiresume(app.UI.fig);
        else
            app.UI.settings.showSpykingcircus = false;
            uiresume(app.UI.fig);
        end
        if app.UI.panel.spikesorting.spykingcircusBelowTrace.Value == 1
            app.UI.settings.spykingcircusBelowTrace = true;
        else
            app.UI.settings.spykingcircusBelowTrace = false;
        end
        initTraces
    end

    function showIntan(src,evnt) % Intan data

        evnt_indice = evnt.Indices(1);
        value = evnt.EditData;
        tag = src.Data{evnt_indice,2};
        if strcmp(tag,'adc')
            if value && ~isempty(app.UI.table.timeseriesdata.Data{evnt_indice,3}) && exist(fullfile(app.basepath,app.UI.table.timeseriesdata.Data{evnt_indice,3}),'file')
                app.UI.settings.intan_showAnalog = true;
                app.UI.fid.timeSeries.adc = app.readers.open('adc',fullfile(app.basepath,app.UI.table.timeseriesdata.Data{evnt_indice,3}));

            elseif value
                app.UI.table.timeseriesdata.Data{evnt_indice,1} = false;
                MsgLog('Failed to load Analog file',4);
            else
                app.UI.settings.intan_showAnalog = false;
                app.UI.table.timeseriesdata.Data{evnt_indice,1} = false;
            end
        end
        if strcmp(tag,'aux')
            if value && ~isempty(app.UI.table.timeseriesdata.Data{evnt_indice,3}) && exist(fullfile(app.basepath,app.UI.table.timeseriesdata.Data{evnt_indice,3}),'file')
                app.UI.settings.intan_showAux = true;
                app.UI.fid.timeSeries.aux = app.readers.open('aux',fullfile(app.basepath,app.UI.table.timeseriesdata.Data{evnt_indice,3}));
            elseif value
                app.UI.table.timeseriesdata.Data{evnt_indice,1} = false;
                app.UI.settings.intan_showAux = false;
                MsgLog('Failed to load aux file',4);
            else
                app.UI.settings.intan_showAux = false;
                app.UI.table.timeseriesdata.Data{evnt_indice,1} = false;
            end
        end
        if strcmp(tag,'dig')
            if value && ~isempty(app.UI.table.timeseriesdata.Data{evnt_indice,3}) && exist(fullfile(app.basepath,app.UI.table.timeseriesdata.Data{evnt_indice,3}),'file')
                app.UI.settings.intan_showDigital = true;
                app.UI.fid.timeSeries.dig = app.readers.open('dig',fullfile(app.basepath,app.UI.table.timeseriesdata.Data{evnt_indice,3}));
            elseif value == 1
                app.UI.table.timeseriesdata.Data{evnt_indice,1} = false;
                MsgLog('Failed to load digital file',4);
            else
                app.UI.settings.intan_showDigital = false;
                app.UI.table.timeseriesdata.Data{evnt_indice,1} = false;
            end
        end
        initTraces
        uiresume(app.UI.fig);
    end

    function editIntanMeta(~,~)
        [session1,~,statusExit] = ce.ui.session.editSession(app.data.session,[],'inputs');
        if statusExit
            app.data.session = session1;
            initData(app.basepath,app.basename);
            initTraces;
            uiresume(app.UI.fig);
        end
    end

    function showTimeseriesBelowTrace(~,~)
        if app.UI.panel.timeseriesdata.showTimeseriesBelowTrace.Value == 1
            app.UI.settings.showTimeseriesBelowTrace = true;
        else
            app.UI.settings.showTimeseriesBelowTrace = false;
        end
        initTraces
        uiresume(app.UI.fig);
    end

    function plotTimeSeries(~,~)
        if any([app.UI.table.timeseries_data.Data{:,3}])
            figure,
            for i = 1:length(app.UI.data.detectecFiles.timeseries)
                timeserieName = app.UI.data.detectecFiles.timeseries{i};
                if app.UI.settings.timeseries.(timeserieName).show
                    plot(app.data.timeseries.(timeserieName).timestamps,app.data.timeseries.(timeserieName).data(:,app.UI.settings.timeseries.(timeserieName).channels)), axis tight, hold on
                end
            end
            ax = gca;
            plot([app.UI.t0;app.UI.t0],[ax.YLim(1);ax.YLim(2)],'--b');
            xlabel('Time (sec)'),
            title(app.UI.settings.timeseriesData)
        end
    end

    function exportPlotData(~,~)
        app.UI.settings.stream = false;

        content.title = 'Export plot options'; % dialog title
        content.columns = 1; % 1 or 2 columns
        content.field_names = {'format','notes','show_basename','show_scalebar','show_timestamps'}; % name of the variables/fields
        content.field_title = {'Export format','Notes','Print basename and basepath','Show scalebar in figure','Print timestamp and duration'}; % Titles shown above the fields
        content.field_style = {'popupmenu','edit','checkbox','checkbox','checkbox'}; % popupmenu, edit, checkbox, radiobutton, togglebutton, listbox
        content.field_default = {'png','',true,true,true}; % default values
        content.format = {'char','char','logical','logical','logical'}; % char, numeric, logical (boolean), integer (only popupmenu)
        content.field_options = {{'Export to .png file (image)','Export to .pdf file (vector graphics)','Export figure via the export setup dialog'},'text','text','text','text'}; % options for popupmenus
        content.field_required = [true false false false false]; % field required?
        content.field_tooltip = {'Export format','Add notes to export?','Show basename?','Show scalebar?','Show timestamp?'};
        content = ce.ui.dialogs.editContent(content);

        if ~content.continue
            return
        end
        % Adding text elements with timestamps and windows size
        if content.output2.show_basename
            text_string1 = [' Session: ', app.UI.data.basename, ',   Basepath: ', app.UI.data.basepath];
        else
            text_string1 = '';
        end

        % Adding notes
        if ~isempty(content.output2.notes) && isempty(text_string1)
           text_string1 = [' Notes: ', content.output2.notes];
        elseif ~isempty(content.output2.notes)
            text_string1 = [text_string1,'.   Notes: ', content.output2.notes];
        end

        if ~isempty(text_string1)
            text(app.UI.plot_axis1,0,1,text_string1,'FontWeight', 'Bold','VerticalAlignment', 'top','HorizontalAlignment','left', 'color',app.UI.settings.primaryColor,'Units','normalized','BackgroundColor',app.UI.settings.textBackground)
        end

        if content.output2.show_timestamps
            timestring = [num2str(floor(app.UI.t0/3600),'%02.0f'),':',num2str(floor(app.UI.t0/60-floor(app.UI.t0/3600)*60),'%02.0f'),':',num2str(app.UI.t0-floor(app.UI.t0/60)*60,'%02.3f')];
            text_string2 = ['Start time: ', timestring, ' (', num2str(app.UI.t0), ' sec), Window duration: ', num2str(app.UI.settings.windowDuration), ' sec '];
            text(app.UI.plot_axis1,1,1,text_string2,'FontWeight', 'Bold','VerticalAlignment', 'top','HorizontalAlignment','right','color',app.UI.settings.primaryColor,'Units','normalized','BackgroundColor',app.UI.settings.textBackground)
        end

        % Adding scalebar
        if ~app.UI.settings.showScalebar && content.output2.show_scalebar
            plot(app.UI.plot_axis1,[0.005,0.005],[0.93,0.98],'-','linewidth',3,'color',app.UI.settings.primaryColor)
            text(app.UI.plot_axis1,0.01,0.955,[num2str(0.05/(app.UI.settings.scalingFactor)*1000,3),' mV'],'FontWeight', 'Bold','VerticalAlignment', 'middle','HorizontalAlignment','left','color',app.UI.settings.primaryColor,'BackgroundColor',app.UI.settings.textBackground)
        end
        drawnow

        timestamp = char(datetime('now','TimeZone','local','Format','_dd-MM-yyyy_HH.mm.ss'));

        if strcmp(content.output2.format,'Export to .png file (image)')
            full_file_name = fullfile(app.basepath,[app.basename,'_NeuroScope',timestamp, '.png']);
            ce.ui.neuroscope.exportTraceView(app.UI.plot_axis1,full_file_name);
            MsgLog(['The .png file was saved to: ' full_file_name],2);

        elseif strcmp(content.output2.format,'Export to .pdf file (vector graphics)')
            full_file_name = fullfile(app.basepath,[app.basename,'_NeuroScope',timestamp, '.pdf']);
            ce.ui.neuroscope.exportTraceView(app.UI.plot_axis1,full_file_name);
            MsgLog(['The .pdf file was saved to: ' full_file_name,],2);

        else % 'Export figure via the export setup dialog'
            % renderer is set to painter (vector graphics)
            set(app.UI.fig,'Units','Inches','Renderer','painters');
            set(app.UI.fig,'PaperPositionMode','Auto','PaperUnits','Inches','PaperSize',[app.UI.fig.Position(3), app.UI.fig.Position(4)],'PaperPosition',app.UI.fig.Position)
            exportsetupdlg(app.UI.fig)
        end
    end

    function createVideo(~,~)
        app.UI.settings.stream = false;

        content.title = 'Create video/animation'; % dialog title
        content.columns = 1; % 1 or 2 columns
        content.field_names = {'profile','framerate','duration','playback_speed'}; % name of the variables/fields
        content.field_title = {'Video profile','Framerate (Hz)','Duration (sec)','Playback speed'}; % Titles shown above the fields
        content.field_style = {'popupmenu','edit','edit','popupmenu'}; % popupmenu, edit, checkbox, radiobutton, togglebutton, listbox
        content.field_default = {'Uncompressed AVI',10,10,'1x'}; % default values
        content.format = {'char','numeric','numeric','char'}; % 'char', 'numeric', 'logical' (boolean), 'integer' (only popupmenu)
        content.field_options = {{'Archival','Motion JPEG AVI', 'MPEG-4','Uncompressed AVI','Save as .gif file (animation)'},'text','text',{'x/10','x/5','x/4','x/2','1x','2x','4x'}}; % options for popupmenus
        content.field_required = [true,true,true,true]; % field required?
        content.field_tooltip = {'File profile','Framerate of video (Hz)','Duration of video (sec)','Playback speed'};
        content = ce.ui.dialogs.editContent(content);

        if ~content.continue
            return
        end

        parameters_video = content.output2;

        timestamp = char(datetime('now','TimeZone','local','Format','_dd-MM-yyyy_HH.mm.ss'));

        parameters_video.full_file_name = fullfile(app.basepath,[app.basename,'_NeuroScope',timestamp]);

        streamData_to_video(parameters_video)

        MsgLog(['The video was saved to: ' parameters_video.full_file_name],2);
    end

    function setTimeSeriesBoundary(~,~)
        app.UI.settings.timeseries.lowerBoundary = str2num(app.UI.panel.timeseries.lowerBoundary.String);
        app.UI.settings.timeseries.upperBoundary = str2num(app.UI.panel.timeseries.upperBoundary.String);
        if isempty(app.UI.settings.timeseries.lowerBoundary)
            app.UI.settings.timeseries.lowerBoundary = 0;
        end
        if isempty(app.UI.settings.timeseries.upperBoundary)
            app.UI.settings.timeseries.upperBoundary = 40;
        end
        app.UI.panel.timeseries.upperBoundary.String = num2str(app.UI.settings.timeseries.upperBoundary);
        app.UI.panel.timeseries.lowerBoundary.String = num2str(app.UI.settings.timeseries.lowerBoundary);
        uiresume(app.UI.fig);
    end

    function changeColormap(~,~)
        colormapList = {'lines','hsv','jet','colorcube','prism','parula','hot','cool','spring','summer','autumn','winter','gray','bone','copper','pink','white'};
        initial_colormap = app.UI.settings.colormap;
        color_idx = find(strcmp(app.UI.settings.colormap,colormapList));

        colormap_dialog = dialog('Position', [0, 0, 300, 350],'Name','Change colormap of ephys traces','visible','off'); movegui(colormap_dialog,'center'), set(colormap_dialog,'visible','on')
        colormap_uicontrol = uicontrol('Parent',colormap_dialog,'Style', 'ListBox', 'String', colormapList, 'Position', [10, 50, 280, 270],'Value',color_idx,'Max',1,'Min',1,'Callback',@(src,evnt)previewColormap);
        uicontrol('Parent',colormap_dialog,'Style','pushbutton','Position',[10, 10, 135, 30],'String','OK','Callback',@(src,evnt)close_dialog);
        uicontrol('Parent',colormap_dialog,'Style','pushbutton','Position',[155, 10, 135, 30],'String','Cancel','Callback',@(src,evnt)cancel_dialog);
        uicontrol('Parent',colormap_dialog,'Style', 'text', 'String', 'Colormaps', 'Position', [10, 320, 280, 20],'HorizontalAlignment','left');
        uicontrol(colormap_uicontrol)
        uiwait(colormap_dialog);

        % [idx,~] = listdlg('PromptString','Select colormap','ListString',colormapList,'ListSize',[250,400],'InitialValue',temp,'SelectionMode','single','Name','Colormap','Callback',@previewColormap);
        function close_dialog
            idx = colormap_uicontrol.Value;

            app.UI.settings.colormap = colormapList{idx};

            % Generating colormap
            app.UI.colors = eval([app.UI.settings.colormap,'(',num2str(app.data.session.extracellular.nElectrodeGroups),')']);
            updateChanCoordsColorHighlight
            refreshOverviewLanes

            % Updating table colors
            classColorsHex = rgb2hex(app.UI.colors);
            classColorsHex = cellstr(classColorsHex(:,2:end));
            app.UI.table.electrodeGroups.Data(:,2) = strcat('<html><BODY bgcolor="',classColorsHex','">&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;</BODY></html>');
            delete(colormap_dialog);
            uiresume(app.UI.fig);

        end
        function cancel_dialog
            % Closes dialog
            app.UI.settings.colormap = initial_colormap;
            app.UI.colors = eval([app.UI.settings.colormap,'(',num2str(app.data.session.extracellular.nElectrodeGroups),')']);
            updateChanCoordsColorHighlight
            refreshOverviewLanes
            plotData;
            delete(colormap_dialog);
        end

        function previewColormap
            % Previewing colormap
            idx = colormap_uicontrol.Value;
            if ~isempty(idx)
                app.UI.settings.colormap = colormapList{idx};
                app.UI.colors = eval([app.UI.settings.colormap,'(',num2str(app.data.session.extracellular.nElectrodeGroups),')']);
                updateChanCoordsColorHighlight
                refreshOverviewLanes
                plotData;
            end
        end
    end

    function changeLinewidth(~,~)
        prompt = {'Linewidth (range: 0.5-5)'};
        dlgtitle = 'Linewidth';
        definput = {num2str(app.UI.settings.linewidth)};
        dims = [1 40];
        opts.Interpreter = 'tex';
        answer = inputdlg(prompt,dlgtitle,dims,definput,opts);
        if ~isempty(answer)
            numeric_answer = str2num(answer{1});
            if ~isempty(answer{1}) && numeric_answer >= 0.5 && numeric_answer <= 5
                app.UI.settings.linewidth = numeric_answer;
            end
        end
        uiresume(app.UI.fig);
    end

    function changeSpikesColormap(~,~)
        colormapList = {'lines','hsv','jet','colorcube','prism','parula','hot','cool','spring','summer','autumn','winter','gray','bone','copper','pink','white'};
        initial_colormap = app.UI.settings.spikesColormap;
        color_idx = find(strcmp(app.UI.settings.spikesColormap,colormapList));

        colormap_dialog = dialog('Position', [0, 0, 300, 350],'Name','Change colormap of spikes','visible','off'); movegui(colormap_dialog,'center'), set(colormap_dialog,'visible','on')
        colormap_uicontrol = uicontrol('Parent',colormap_dialog,'Style', 'ListBox', 'String', colormapList, 'Position', [10, 50, 280, 270],'Value',color_idx,'Max',1,'Min',1,'Callback',@(src,evnt)previewColormap);
        uicontrol('Parent',colormap_dialog,'Style','pushbutton','Position',[10, 10, 135, 30],'String','OK','Callback',@(src,evnt)close_dialog);
        uicontrol('Parent',colormap_dialog,'Style','pushbutton','Position',[155, 10, 135, 30],'String','Cancel','Callback',@(src,evnt)cancel_dialog);
        uicontrol('Parent',colormap_dialog,'Style', 'text', 'String', 'Colormaps', 'Position', [10, 320, 280, 20],'HorizontalAlignment','left');
        uicontrol(colormap_uicontrol)
        uiwait(colormap_dialog);

        function close_dialog
            app.UI.settings.spikesColormap = colormapList{colormap_uicontrol.Value};
            delete(colormap_dialog);
            uiresume(app.UI.fig);

        end
        function cancel_dialog
            % Closes dialog
            app.UI.settings.spikesColormap = initial_colormap;
            plotData;
            delete(colormap_dialog);
        end

        function previewColormap
            % Previewing colormap
            color_idx = colormap_uicontrol.Value;
            if ~isempty(color_idx)
                app.UI.settings.spikesColormap = colormapList{color_idx};
                plotData;
            end
        end
    end

    function setColorGroups(src,~)
        app.UI.menu.display.colorgroups.option(1).Checked = 'off';
        app.UI.menu.display.colorgroups.option(2).Checked = 'off';
        app.UI.menu.display.colorgroups.option(3).Checked = 'off';

        if src.Position == 1
            app.UI.menu.display.colorgroups.option(1).Checked = 'on';
            app.UI.settings.colorByChannels = 1;

        elseif src.Position == 2
            prompt = {'Number of color groups (1-50)'};
            dlgtitle = 'Color groups';
            definput = {num2str(app.UI.settings.nColorGroups)};
            dims = [1 40];
            opts.Interpreter = 'tex';
            answer = inputdlg(prompt,dlgtitle,dims,definput,opts);
            if ~isempty(answer)
                numeric_answer = str2num(answer{1});
                if ~isempty(answer{1}) && rem(numeric_answer,1)==0 && numeric_answer > 0 && numeric_answer <= 50
                    app.UI.settings.nColorGroups = numeric_answer;
                end
                app.UI.menu.display.colorgroups.option(src.Position).Checked = 'on';
                app.UI.settings.colorByChannels = 2;
            end

        elseif src.Position == 3
            prompt = {'Number of channels per group (1-50)'};
            dlgtitle = 'Color groups';
            definput = {num2str(app.UI.settings.nColorGroups)};
            dims = [1 40];
            opts.Interpreter = 'tex';
            answer = inputdlg(prompt,dlgtitle,dims,definput,opts);
            if ~isempty(answer)
                numeric_answer = str2num(answer{1});
                if ~isempty(answer{1}) && rem(numeric_answer,1)==0 && numeric_answer > 0 && numeric_answer <= 50
                    app.UI.settings.nColorGroups = numeric_answer;
                end
                app.UI.menu.display.colorgroups.option(src.Position).Checked = 'on';
                app.UI.settings.colorByChannels = 3;
            end
        end
        app.UI.menu.display.colorgroups.option(app.UI.settings.colorByChannels).Checked = 'on';
        uiresume(app.UI.fig);
    end

    function columnTraces(~,~)
        app.UI.settings.plotTracesInColumns = ~app.UI.settings.plotTracesInColumns;
        if app.UI.settings.plotTracesInColumns
            app.UI.menu.display.plotTracesInColumns.Checked = 'on';
        else
            app.UI.menu.display.plotTracesInColumns.Checked = 'off';
        end
        initTraces;
        uiresume(app.UI.fig);
    end

    function changeBackgroundColor(~,~)
            backgroundColor = userSetColor(app.UI.plot_axis1.Color,'Background color');
            primaryColor = userSetColor(app.UI.plot_axis1.XColor,'Primary color (ticks, text, and rasters)');

            app.UI.settings.background = backgroundColor;
            app.UI.settings.textBackground = [backgroundColor,0.7];
            app.UI.settings.primaryColor = primaryColor;
            app.UI.plot_axis1.XColor = app.UI.settings.primaryColor;
            app.UI.plot_axis1.Color = app.UI.settings.background;
            uiresume(app.UI.fig);
    end

    function colorpick_out = userSetColor(colorpick1,title1)
        if verLessThan('matlab','9.9')
            try
                colorpick_out = uisetcolor(colorpick1,title1);
            catch
                MsgLog('Colorpick faield',4)
            end
        else
            colorpick_out = ce.ui.dialogs.pickColor(colorpick1,title1);
        end
    end

    function setTimeText(t0)
        timestring = [num2str(floor(t0/3600),'%02.0f'),':',num2str(floor(t0/60-floor(t0/3600)*60),'%02.0f'),':',num2str(t0-floor(t0/60)*60,'%02.3f')];
        app.UI.elements.lower.timeText.String = ['Time (s) ', timestring];
    end

    function toggleDebug(~,~)
        app.UI.settings.debug = ~app.UI.settings.debug;
        if app.UI.settings.debug
            app.UI.menu.display.debug.Checked = 'on';
        else
            app.UI.menu.display.debug.Checked = 'off';
        end
        uiresume(app.UI.fig);
    end

    function loadFromFolder(~,~)
        app.UI.settings.stream=false;
        path1=uigetdir(pwd,'Please select the data folder');
        if ~isequal(path1,0), switchRecording(path1,ce.io.basenameFromBasepath(path1)); end
    end

    function loadFromFile(~,~)
        app.UI.settings.stream=false;
        [file,path1]=uigetfile('*.mat;*.dat;*.lfp;*.xml','Please select any file with the basename in it');
        if ~isequal(file,0)
            % Match the session prefix, including basenames containing dots.
            files=dir(fullfile(path1,'*.session.mat')); name='';
            for index=1:numel(files)
                candidate=files(index).name(1:end-length('.session.mat'));
                if startsWith(file,[candidate,'.']) && numel(candidate)>numel(name), name=candidate; end
            end
            if isempty(name)
                [~,name]=fileparts(file);
                name=regexprep(name,'\.(session|spikes\.cellinfo|cell_metrics\.cellinfo)$','');
            end
            [~,~,extension]=fileparts(file); priority='';
            if ismember(lower(extension),{'.lfp','.eeg'}), priority='lfp';
            elseif strcmpi(extension,'.dat'), priority='dat'; end
            switchRecording(path1,name,priority);
        end
    end

    function loadFromRecentFiles(src,~)
        [path1,name,extension]=fileparts(src.Text);
        if isfile(fullfile(path1,[name,extension,'.session.mat'])) || ~isfile(fullfile(path1,[name,'.session.mat']))
            name=[name,extension];
        end
        switchRecording(path1,name);
    end

    function switchRecording(path1,name,priority)
        if nargin<3, priority=''; end
        app.UI.settings.stream=false;
        if ~isfolder(path1), MsgLog(['Basepath does not exist: ',path1],4); return; end
        if ~authorizeDeparture, return; end
        previousDirectory=pwd;
        try
            candidate=ce.ui.neuroscope.createViewer('basepath',ce.io.canonicalPath(path1),'basename',name, ...
                'layoutPreferencesFile',app.layoutPreferencesFile,'sidebarExtensions',app.sidebarExtensions,'initialStream',priority);
            if isempty(candidate), cd(previousDirectory); return; end
            if ~candidate.ready
                candidate.close();
                error('NeuroScope2:CandidateNotReady','The candidate has no readable ephys samples.');
            end
        catch exception
            cd(previousDirectory);
            MsgLog(['Recording not switched; current edits retained: ',exception.message],4);
            return
        end
        savePersonalPreferences;
        app.UI.nextViewer=candidate; app.UI.departed=true; stopRecoveryTimer; retireDraft;
        stopSummaryJob; app.readers.close(); delete(app.UI.fig);
    end

    function allowed=authorizeDeparture
        allowed=false;
        % Closing may precede the edit control's focus-loss callback.
        app.data.session.general.notes=app.UI.panel.notes.text.String;
        changes=ce.curation.neuroscopeDraftChanges(app.data,app.UI.savedDraft);
        dirty=changes.session || changes.metrics || ~isempty(changes.events);
        choice='Save';
        if dirty
            if ~app.UI.settings.allow_dialogs, return; end
            labels={};
            if changes.session, labels{end+1}='Session metadata'; end
            for name=changes.events, labels{end+1}=['Events: ',name{1}]; end
            if changes.metrics, labels{end+1}='Cell metrics'; end
            choice=questdlg(sprintf('Save changes before leaving this recording?\n\n%s',strjoin(labels,newline)), ...
                'Unsaved changes','Save','Discard','Cancel','Cancel');
        end
        if isempty(choice) || strcmp(choice,'Cancel'), return; end
        if strcmp(choice,'Discard'), allowed=true; return; end
        try
            if changes.session, saveSessionDraft; end
            for name=changes.events, saveEventDraft(name{1}); end
            if changes.metrics, saveMetricsDraft; end
        catch exception
            MsgLog(['Recording remains open; unsaved edits retained: ',exception.message],4);
            return
        end
        allowed=true;
    end

    function requestClose(~,~)
        if ~isfield(app.UI,'savedDraft') || ~authorizeDeparture, return; end
        savePersonalPreferences;
        app.UI.departed=true; stopRecoveryTimer; retireDraft; delete(app.UI.fig);
    end

    function cleanupViewer
        checkpointDrafts; stopRecoveryTimer;
        app.readers.close();
        if isfield(app.UI,'fig') && isgraphics(app.UI.fig)
            ce.ui.neuroscope.SummaryJob.cancelOwner(app.UI.fig);
            delete(app.UI.fig);
        end
    end


    function savePersonalPreferences
        values=struct('t0',max(0,app.UI.t0),'colors',app.UI.colors);
        for key=app.UI.settings.to_save, values.(key{1})=app.UI.settings.(key{1}); end
        try
            app.UI.viewerPreferencesHash=ce.ui.neuroscope.saveViewerPreferences( ...
                app.UI.viewerPreferencesFile,values,app.UI.viewerPreferencesHash);
        catch exception
            warning('NeuroScope2:Preferences','Personal preferences were not saved: %s',exception.message);
        end
    end

    function value=recoverDraft(file,value)
        if ~app.UI.settings.allow_dialogs, return; end
        candidates=app.UI.journal.discover(file);
        for item=candidates
            if ~isempty(item.error)
                warning('NeuroScope2:RecoveryConflict','Recovery retained at %s: %s',item.file,item.error);
                continue
            end
            choice=questdlg(sprintf('Restore unsaved draft from %s?\nSource files will not be changed.',datestr(item.record.savedAt)), ...
                'Recover unsaved edits','Restore','Keep for later','Keep for later');
            if strcmp(choice,'Restore')
                try
                    value=app.UI.journal.restore(item,@validateRecovered);
                catch exception
                    warning('NeuroScope2:RecoveryRejected','Recovery retained at %s: %s',item.file,exception.message);
                end
            end
            return
        end
        function validateRecovered(candidate)
            assert(isstruct(candidate) && isscalar(candidate),'ce:recovery:InvalidDraft','Recovery needs a scalar source struct.');
            if strcmp(file,app.UI.sessionFile)
                report=ce.data.validateSessionMetadata(candidate);
                assert(report.valid,'ce:recovery:InvalidDraft','Recovered session metadata did not pass validation.');
            elseif endsWith(file,'.cell_metrics.cellinfo.mat')
                ce.data.spikeMetricOrder(app.data.spikes,candidate);
            end
        end
    end

    function checkpointDrafts
        if ~isfield(app.UI,'savedDraft') || app.UI.departed, return; end
        try
            if isgraphics(app.UI.panel.notes.text), app.data.session.general.notes=app.UI.panel.notes.text.String; end
            changes=ce.curation.neuroscopeDraftChanges(app.data,app.UI.savedDraft);
            if changes.session, app.UI.journal.checkpoint(app.UI.sessionFile,app.UI.sessionRevision,app.data.session);
            else, retireDraft(app.UI.sessionFile); end
            if isfield(app.data,'events')
                for name=fieldnames(app.data.events)'
                    file=fullfile(app.basepath,[app.basename,'.',name{1},'.events.mat']);
                    if ismember(name{1},changes.events)
                        app.UI.journal.checkpoint(file,app.UI.eventRevisions.(name{1}),app.data.events.(name{1}));
                    else, retireDraft(file); end
                end
            end
            if changes.metrics
                app.UI.journal.checkpoint(fullfile(app.basepath,[app.basename,'.cell_metrics.cellinfo.mat']),app.UI.metricRevision,app.data.cell_metrics);
            elseif isfield(app.data,'cell_metrics')
                retireDraft(fullfile(app.basepath,[app.basename,'.cell_metrics.cellinfo.mat']));
            end
            app.UI.recoveryError='';
        catch exception
            if ~strcmp(app.UI.recoveryError,exception.message)
                warning('NeuroScope2:RecoveryWrite','Recovery checkpoint failed: %s',exception.message);
                app.UI.recoveryError=exception.message;
            end
        end
    end

    function stopRecoveryTimer
        if isfield(app.UI,'recoveryTimer') && ~isempty(app.UI.recoveryTimer) && isvalid(app.UI.recoveryTimer)
            stop(app.UI.recoveryTimer); delete(app.UI.recoveryTimer); app.UI.recoveryTimer=[];
        end
    end

    function retireDraft(file)
        try
            if nargin, app.UI.journal.retire(file); else, app.UI.journal.retire(); end
        catch exception
            warning('NeuroScope2:RecoveryRetire','Recovery retained: %s',exception.message);
        end
    end

    function openWebsite(src,~)
        % Opens the CellExplorer website in your browser
        if isprop(src,'Text')
            source = src.Text;
        else
            source = '';
        end
        switch source
            case '- About NeuroScope2'
                web('https://cellexplorer.org/interface/neuroscope2/','-new','-browser')
            case '- Tutorial on metadata'
                web('https://cellexplorer.org/tutorials/metadata-tutorial/','-new','-browser')
            case '- Documentation on session metadata'
                web('https://cellexplorer.org/datastructure/data-structure-and-format/#session-metadata','-new','-browser')
            case 'Support'
                 web('https://cellexplorer.org/#support','-new','-browser')
            case '- Report an issue'
                web('https://github.com/petersenpeter/CellExplorer/issues/new?assignees=&labels=bug&template=bug_report.md&title=','-new','-browser')
            case '- Submit feature request'
                web('https://github.com/petersenpeter/CellExplorer/issues/new?assignees=&labels=enhancement&template=feature_request.md&title=','-new','-browser')
            otherwise
                web('https://cellexplorer.org/','-new','-browser')
        end
    end

    function MsgLog(message,priority)
        % Writes the input message to the message log with a timestamp. The second parameter
        % defines the priority i.e. if any  message or warning should be given as well.
        % priority:
        % 1: Show message in Command Window
        % 2: Show msg dialog
        % 3: Show warning in Command Window
        % 4: Show warning dialog
        % -1: disp only
        app.UI.settings.stream = false;
        timestamp = datetime('now','TimeZone','local','Format','dd-MM-yyyy HH:mm:ss');
        message2 = sprintf('[%s] %s', timestamp, message);
        %         if ~exist('priority','var') || (exist('priority','var') && any(priority >= 0))
        %             UI.popupmenu.log.String = [UI.popupmenu.log.String;message2];
        %             UI.popupmenu.log.Value = length(UI.popupmenu.log.String);
        %         end
        try
            if exist('priority','var')
                dialog1.Interpreter = 'none';
                dialog1.WindowStyle = 'modal';
                if any(priority < 0)
                    disp(message2)
                end
                if any(priority == 1)
                    disp(message)
                end
                if any(priority == 2)
                    if app.UI.settings.allow_dialogs
                        msgbox(message,'NeuroScope2',dialog1);
                    else
                        disp(message)
                    end
                end
                if any(priority == 3)
                    warning(message)
                end
                if any(priority == 4)
                    if app.UI.settings.allow_dialogs
                        warndlg(message,'NeuroScope2')
                    else
                        warning(message)
                    end
                end
            end
        end
    end
end
