classdef ViewerState < handle
    %VIEWERSTATE State shared by the functions of one NeuroScope2 viewer.
    %
    % createViewer makes one object per viewer and every viewer function reads and
    % writes the state through it, e.g. app.UI.settings.windowDuration. Because the
    % object is a handle, a function in its own file that is given app sees and
    % changes the same state as the functions still nested in createViewer.
    %
    % The properties are plain values (structs, arrays, handles), as they were when
    % they were variables of createViewer: isfield, fieldnames and struct copies
    % (settings = app.UI.settings) behave as before. Do not add set/get methods or
    % property validation here: they make every access slower and can force a copy
    % of the trace arrays on an indexed assignment.

    properties
        % Handles of the viewer functions that are still nested in createViewer and
        % are called from functions in their own files: app.fn.plotData()
        fn = []

        % Interface: graphics handles (fig, panel, table, menu, elements), settings,
        % current window start t0 (seconds), channel and unit selections
        UI = []
        % Loaded recording data: session, spikes, cell_metrics, events, states, behavior
        data = []
        % Signal of the window on display: raw (as read), traces (processed), sr
        ephys = []

        % Spike raster of the window on display, kept for highlighting units
        spikes_raster = []
        % Detected-spike raster of the window on display
        raster = []
        % Graphics of the epoch strip (legacy; read by setActiveEvents)
        epoch_plotElements = []
        % Interval being drawn in the trace axes: handle and coordinates
        polygon1 = []
        % True while the time slider is being dragged by the user
        sliderMovedManually = false
        % audioDeviceWriter while audio playback is on
        deviceWriter = []
        % Cached raw-data block of the last read
        binaryCache = []

        % ce.io.OwnedFileReaders: the files this viewer holds open
        readers = []
        % ce.ui.neuroscope.InitializationGuard of a viewer under construction
        initialization = []

        % Recording folder and name the viewer was opened with
        basepath = ''
        basename = ''
        % Parsed NeuroScope2 inputs; empty in a deployed application
        parameters = []
        % MAT file with the user's sidebar layout
        layoutPreferencesFile = ''
        % Sidebar extension specifications given by the caller
        sidebarExtensions = {}
        % Validator of filter frequencies: true when n is not usable at rate sr
        int_gt_0 = []
    end
end
