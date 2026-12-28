function SleepScope(varargin)
%SLEEPSCOPE Check and edit the sleep states of a session against its LFP.
%
%   SleepScope                      the session in the current folder
%   SleepScope(basepath)
%   SleepScope(session)
%   SleepScope(...,<options>)
%
% SleepScope shows whitened spectrograms of up to six LFP channels, a motion
% signal, the LFP itself and the sleep states of basename.SleepState.states.mat
% (from scoreSleepStates, or made here). States are added and changed with the
% mouse and the keyboard and saved to the same file. Press H in the window for
% the list of keys.
%
% The first time a session is opened you are asked for the LFP channels and the
% motion signal to show, and the spectrograms are computed (about a minute per
% channel). They are kept in basename.eegstates.mat, which makes the next start
% quick. To see other channels, pass 'channels' or delete that file.
%
%INPUT
%   session         session struct, or the path of a session folder. The folder
%                   needs basename.lfp (or basename.eeg), unless 'lfp' is given.
%
%   OPTIONS
%   'channels'      LFP channels to show, numbered from 1, at most six.
%                   Default: those of basename.eegstates.mat; without that file
%                   you are asked, with the channels scoreSleepStates picked as
%                   the suggestion.
%   'motion'        Motion signal to show:
%                   'EMGFromLFP'  muscle tone from the LFP (default), computed
%                                 with ce_EMGFromLFP when it has no file yet
%                   'channels'    from LFP channels that record movement (an
%                                 accelerometer), see 'motionChannels'
%                   'none'        no motion signal
%                   a struct      with .timestamps (s) and .data, such as a
%                                 CellExplorer timeseries
%   'motionChannels' Channels for 'motion','channels', numbered from 1
%   'lfp'           LFP to show in place of the file: a struct with .data
%                   [samples x channels], .samplingRate and .channels, as
%                   returned by ce.lfp.load
%   'portable'      (default: false) Keep the LFP in basename.eegstates.mat, so
%                   that the session can be opened without its LFP file
%   'showGUI'       (default: true) Set to false to compute and save the
%                   spectrograms without opening the window
%   'restoreView'   (default: true) Open the window as it was closed last: the
%                   time shown, the traces, smoothing, colours and the width
%                   of the panel of controls. Set to false to start afresh.
%
% FILES
%   basename.SleepState.states.mat  the states: read at start, written on save
%   basename.eegstates.mat          spectrograms, motion signal and channels shown,
%                                   and how the window was when it was closed
%   basename.RawEEG.eegstates.mat   the LFP shown, kept for a quick next start
%
% Channels are numbered from 1, as in the session struct. basename.eegstates.mat
% also keeps them numbered from 0 (field Chs), as Buzcode's TheStateEditor
% wrote and reads them.
%
% If you use the states that scoreSleepStates scores, please cite Watson,
% Levenstein, Greene, Gelinas and Buzsaki (2016), Neuron 90(4):839-852,
% https://doi.org/10.1016/j.neuron.2016.03.036
%
% From Buzcode, where this is TheStateEditor: created by Andres Grosmark at
% Gyuri Buzsaki's lab, 12/2012, with improvements by Brendon Watson and Dan
% Levenstein. Adapted to CellExplorer and its session metadata and UI
% refreshed by Peter Petersen in 2026.
%
% Licence: GNU General Public License v3, as Buzcode (see +ce/+sleep/LICENSE).

%% Inputs
args = varargin;
session = [];
basepath = '';
optionNames = {'session','basepath','basename','channels','motion','motionchannels','lfp','portable','showgui','restoreview'};
if ~isempty(args) && isstruct(args{1})
    session = args{1}; args(1) = [];
elseif ~isempty(args) && (ischar(args{1}) || isstring(args{1})) && ~any(strcmpi(char(args{1}),optionNames))
    basepath = char(args{1}); args(1) = [];
end
p = inputParser;
addParameter(p,'session',session,@(x) isempty(x) || isstruct(x));
addParameter(p,'basepath',basepath,@ischar);
addParameter(p,'basename','',@ischar);
addParameter(p,'channels',[],@isnumeric);
addParameter(p,'motion','',@(x) ischar(x) || isstruct(x));
addParameter(p,'motionChannels',[],@isnumeric);
addParameter(p,'lfp',[],@(x) isempty(x) || isstruct(x));
addParameter(p,'portable',false);
addParameter(p,'showGUI',true);
addParameter(p,'restoreView',true);
parse(p,args{:})
session = p.Results.session;
basepath = p.Results.basepath;
basename = p.Results.basename;
channels = p.Results.channels(:)';
motionInput = p.Results.motion;
motionChannels = p.Results.motionChannels(:)';
lfpInput = p.Results.lfp;

if isempty(session)
    if isempty(basepath)
        basepath = pwd;
    elseif ~isfolder(basepath) && isfolder(fileparts(basepath))
        % 'folder/basename', as TheStateEditor was called
        [basepath,basename] = fileparts(basepath);
    end
    if isempty(basename)
        session = loadSession(basepath);
    else
        session = loadSession(basepath,basename);
    end
end

%These parameters are passed through all functions
FO.session = session;
FO.basePath = session.general.basePath;
FO.baseName = session.general.name;
FO.downsampleGoal = 312.5;% display Hz goal, to save memory... will calculate downsample factor to match (ie 4 if 1250hz lfp file)
FO.eegAlreadyDownsampled = 0; %will have been downsampled if saved by user as raw
FO.eegDisplaySeconds = 2; %show 2 seconds of eeg
FO.maxFreq = 40; %default starting frequency extent
FO.hanningW = 10; %default hanning smoothing window
FO.EegUpdateBoolean = true; %the LFP is shown, around the last click
FO.stateAxisToggleModeBool = true;
FO.lfpInput = lfpInput; %LFP given in place of the file

%FO.lax - handle for state label axes
%FO.ilab - handle for state label plot
%FO.sax{1:nCh} - handles for the spectrogram axes
%FO.iSpec{1:nCh} - handles for the spectrogram objects
%FO.max - handle for motion axes
%FO.Mplot - handle for motion plot
%FO.eax{1:nCh} - handles for eeg axes
%FO.Eplot{1:nCh} - handles for eeg plots
%FO.sMiddline{1:nCh} - handles for spectrogram center of view line objects
%FO.timeLines - lines that mark the active time in every panel

statesInfoFile = sessionFile(FO,'.eegstates.mat');
if isempty(lfpInput)
    eegFS = session.extracellular.srLfp;
else
    eegFS = lfpInput.samplingRate;
    if isempty(channels)
        channels = lfpInput.channels(:)';
    end
end

%% Spectrograms and motion signal: from basename.eegstates.mat, or computed now
StateInfo = [];
storedView = []; %how the window was when it was closed last
if exist(statesInfoFile,'file')
    stored = load(statesInfoFile);
    StateInfo = stored.StateInfo;
    if isfield(stored,'StateView')
        storedView = stored.StateView;
    end
    if ~isfield(StateInfo,'channels')
        StateInfo.channels = StateInfo.Chs(:)'+1; %written by Buzcode: numbered from 0
    end
    if ~isfield(StateInfo,'eegFS')
        StateInfo.eegFS = 1250; %old files, which were all sampled at 1250 Hz
    end
    if ~isempty(channels) && ~isequal(channels,StateInfo.channels(:)')
        disp('SleepScope: other channels than those of the eegstates file were asked for. Computing the spectrograms again.')
        StateInfo = [];
    else
        disp([FO.baseName, '.eegstates.mat loaded']);
    end
end

rawEeg = {};
if isempty(StateInfo)
    % Channels and motion signal: as given, otherwise ask
    if isempty(channels)
        [channels,motionInput,motionChannels] = askForChannels(FO,motionInput);
        if isempty(channels)
            return
        end
    end
    if isempty(motionInput)
        motionInput = 'EMGFromLFP';
    end
    if isempty(channels) || numel(channels) > 6 || any(channels < 1 | mod(channels,1) ~= 0) || ...
            (isempty(lfpInput) && any(channels > session.extracellular.nChannels))
        error('SleepScope:channels','''channels'' must be one to six channels of the recording, numbered from 1.')
    end
    
    disp(['Loading eeg channels: ', int2str(channels)]);
    [eeg,eegFS] = loadEeg(FO,channels,lfpInput);
    disp('Done.');
    fspec = cell(1,numel(channels));
    for i = 1:numel(channels)
        rawEeg{i} = eeg(i, :); %#ok<AGROW>
        disp(['Whitening and computing spectrogram for channel ', int2str(channels(i)),'. This will all be over in a minute.']);
        fspec{i} = channelSpectrogram(FO,rawEeg{i},eegFS,channels(i));
        disp('Done.');
    end
    
    [motion,MotionType] = motionSignal(FO,motionInput,motionChannels,fspec{1}.to,eegFS);
    
    StateInfo = [];
    StateInfo.nCh = session.extracellular.nChannels;
    StateInfo.Chs = channels-1; %numbered from 0, as Buzcode stores them
    StateInfo.channels = channels;
    StateInfo.mChs = motionChannels-1;
    StateInfo.motionChannels = motionChannels;
    StateInfo.MotionType = MotionType;
    StateInfo.fspec = fspec;
    StateInfo.motion = motion;
    StateInfo.eegFS = eegFS;
    if p.Results.portable
        StateInfo.rawEeg = rawEeg;
    end
    
    disp(['Saving ', FO.baseName, '.eegstates.mat...']);
    try
        if isempty(storedView)
            save(statesInfoFile, 'StateInfo');
        else
            StateView = storedView; %#ok<NASGU>
            save(statesInfoFile, 'StateInfo', 'StateView');
        end
    catch
        warning('SleepScope:eegstates','Failed to save %s',statesInfoFile);
    end
end

if ~p.Results.showGUI
    return
end

%% LFP to show
channels = StateInfo.channels(:)';
eegFS = StateInfo.eegFS;
rawEegFile = sessionFile(FO,'.RawEEG.eegstates.mat');
if isempty(rawEeg) && isfield(StateInfo,'rawEeg') %made portable: taken from the eegstates file
    rawEeg = StateInfo.rawEeg;
elseif isempty(rawEeg) && exist(rawEegFile,'file') %exported from the window before, already downsampled
    stored = load(rawEegFile);
    if isequal(stored.RawEegData.channels(:),StateInfo.Chs(:))
        rawEeg = cellfun(@double,stored.RawEegData.data,'UniformOutput',false);
        FO.eegAlreadyDownsampled = 1;
    end
end
if isempty(rawEeg)
    disp(['Using channel(s): ', int2str(channels)]);
    disp('Retrieving eeg channel(s)...');
    eeg = loadEeg(FO,channels,lfpInput);
    for i = 1:numel(channels)
        rawEeg{i} = eeg(i, :); %#ok<AGROW>
    end
    disp('Done.');
end

%% States scored before, from basename.SleepState.states.mat
[states,scored] = statesFromFile(FO,StateInfo.fspec{1}.to);
FO.scoring = scoringSignals(scored); %the signals that the states were scored from, to show as traces

if eegFS>FO.downsampleGoal
    FO.downsample = round(eegFS/FO.downsampleGoal);
else
    FO.downsample = 1;
end
FO.Chs = channels(:);
FO.Events = eventsFromFile(FO);
if ~FO.eegAlreadyDownsampled && isempty(lfpInput) %read from the LFP file: kept for the next start
    FO.eegFS = eegFS;
    cacheShownLfp(FO,cellfun(@(x) x(1:FO.downsample:end),rawEeg,'UniformOutput',false),channels);
end

FO.storedView = []; %how the window was when it was closed last
if p.Results.restoreView
    FO.storedView = storedView;
end
StateEditorSetup(StateInfo.fspec, StateInfo.motion, states, rawEeg, FO, eegFS);

end


function file = sessionFile(FO,suffix)
% A file of the session: basepath/basename<suffix>
file = fullfile(FO.basePath,[FO.baseName,suffix]);
end


function [eeg,eegFS] = loadEeg(FO,channels,lfpInput)
% LFP of the channels as single, one channel per row
if isempty(lfpInput)
    lfp = ce.lfp.load(FO.session,channels);
    eeg = single(lfp.data)';
    eegFS = lfp.samplingRate;
else
    [found,column] = ismember(channels,lfpInput.channels);
    if ~all(found)
        error('SleepScope:channels','''channels'' has channels that are not in ''lfp''.')
    end
    eeg = single(lfpInput.data(:,column))';
    eegFS = lfpInput.samplingRate;
end
end


function [SleepState,filename] = loadSleepState(FO,filename)
% The states of the session; empty when it has no basename.SleepState.states.mat.
% With a file name: the states struct of that file.
if nargin < 2
    filename = sessionFile(FO,'.SleepState.states.mat');
end
SleepState = [];
if exist(filename,'file')
    stored = load(filename);
    names = fieldnames(stored);
    if isfield(stored,'SleepState')
        SleepState = stored.SleepState;
    elseif numel(names) == 1 && isstruct(stored.(names{1}))
        SleepState = stored.(names{1});
    end
    SleepState = ce.sleep.updateFormat(SleepState); %field names of older Buzcode versions
end
end


function [states,SleepState] = statesFromFile(FO,timevector,filename)
% State of each second of the spectrogram, from basename.SleepState.states.mat
% or from another states file
if nargin < 3
    SleepState = loadSleepState(FO);
else
    SleepState = loadSleepState(FO,filename);
end
if isempty(SleepState)
    states = zeros(1,length(timevector));
elseif isfield(SleepState,'idx') || isfield(SleepState,'ints')
    if ~isfield(SleepState,'idx')
        SleepState.idx = ce.sleep.intsToIdx(SleepState.ints,'statenames',{'WAKE','','NREM','','REM'});
    end
    %Interpolate to the timestamps of the spectrogram
    states = interp1(SleepState.idx.timestamps,SleepState.idx.states,timevector,'nearest');
else
    error('SleepScope:states','%s has neither .idx nor .ints.',sessionFile(FO,'.SleepState.states.mat'))
end
states(isnan(states)) = 0;
end


function [motion,MotionType] = motionSignal(FO,motionInput,motionChannels,tos,eegFS)
% The motion signal at the seconds of the spectrogram
motion = [];
if isstruct(motionInput)
    MotionType = 'File';
    values = double(motionInput.data);
    if size(values,1) ~= numel(motionInput.timestamps)
        values = values';
    end
    if size(values,2) > 1
        values = sqrt(sum(values.^2,2));
    end
    motion = interp1(double(motionInput.timestamps(:)),values,tos,'nearest');
    return
end
switch lower(motionInput)
    case {'emgfromlfp','emg'}
        MotionType = 'EMGFromLFP';
        file = sessionFile(FO,'.EMGFromLFP.LFP.mat');
        if exist(file,'file')
            stored = load(file);
            EMGFromLFP = stored.EMGFromLFP;
        else
            disp('SleepScope: no EMGFromLFP file. Calculating the muscle tone from the LFP, which takes a while.')
            EMGFromLFP = ce_EMGFromLFP(FO.session,'rejectChannels',get_bad_channels(FO.session),'noPrompts',true);
        end
        motion = ResampleTolerant_IN(EMGFromLFP.data,length(tos),length(EMGFromLFP.timestamps));
    case 'none'
        MotionType = 'none';
    case 'channels'
        MotionType = 'Channels (accelerometer)';
        if isempty(motionChannels) || any(motionChannels < 1 | motionChannels > FO.session.extracellular.nChannels)
            error('SleepScope:motionChannels','''motionChannels'' must be channels of the recording, numbered from 1.')
        end
        disp(['Loading and preprocessing motion data from channel(s) ', int2str(motionChannels), '...']);
        lfp = ce.lfp.load(FO.session,motionChannels);
        meeg = single(lfp.data)';
        meeg = abs(zscore(meeg')');
        meeg = sum(meeg, 1);%summate across channels
        motion = reshape(meeg(1:(length(meeg) - mod(length(meeg), eegFS))), eegFS, []);
        motion = mean(motion,1);
        motion = movvar(motion,3);%show the variance across 3 points, not the raw value
        if length(motion) == (length(tos) + 1)
            motion = motion(1:(end - 1));
        end
        disp('Done.');
    otherwise
        error('SleepScope:motion','''motion'' is ''EMGFromLFP'', ''channels'', ''none'' or a struct with timestamps and data.')
end
end


function [channels,motionInput,motionChannels] = askForChannels(FO,motionInput)
% Asks for the LFP channels and the motion signal to show. channels is empty
% when the question is cancelled.
channels = []; motionChannels = [];
suggestion = '';
file = sessionFile(FO,'.SleepScoreLFP.LFP.mat');
if exist(file,'file')
    stored = load(file,'SleepScoreLFP');
    picked = stored.SleepScoreLFP;
    if isfield(picked,'SWchannel')
        suggestion = sprintf('%d, %d',picked.SWchannel,picked.THchannel);
    else
        suggestion = sprintf('%d, %d',picked.SWchanID+1,picked.THchanID+1);
    end
end
nChannels = FO.session.extracellular.nChannels;
motionOptions = {'Muscle tone from the LFP (EMGFromLFP)','LFP channels (accelerometer)','File with timestamps and data','None'};
motionKeys = {'EMGFromLFP','channels','file','none'};

inputFig = figure('Position', [280   453   550   250], 'MenuBar', 'none', 'numbertitle', 'off', 'name', [FO.baseName, ' channel selection']);
uicontrol(inputFig,'style','text','Units','normalized','Position',[0.02 0.85 0.96 0.1],'HorizontalAlignment','left','FontWeight','bold',...
    'String',['LFP channels to show (up to 6, numbered from 1; the recording has ', int2str(nChannels), '):']);
channelBox = uicontrol(inputFig,'style', 'edit', 'Units', 'Normalized', 'Position', [0.37, 0.75, 0.45, 0.09],'String',suggestion,'HorizontalAlignment','left');
uicontrol(inputFig,'style','text','Units','normalized','Position',[0.02 0.62 0.96 0.1],'HorizontalAlignment','left','FontWeight','bold',...
    'String','Motion signal:');
motionPopup = uicontrol(inputFig,'style', 'popupmenu', 'string', motionOptions,'Units', 'normalized', 'Position', [0.37, 0.5, 0.62, 0.1]);
uicontrol(inputFig,'style','text','Units','normalized','Position',[0.02 0.38 0.96 0.1],'HorizontalAlignment','left','FontWeight','bold',...
    'String','Motion channels (for LFP channels with an accelerometer):');
motionChannelBox = uicontrol(inputFig,'style', 'edit', 'Units', 'Normalized', 'Position', [0.37, 0.295, 0.45, 0.09],'HorizontalAlignment','left');
uicontrol(inputFig,'style', 'pushbutton', 'string', 'Go!', 'Units', 'normalized', 'Position', [0.4, 0.05, 0.25, 0.12], ...
    'Callback', @(~,~) answer(inputFig,true));
uicontrol(inputFig,'style', 'pushbutton', 'string', 'Cancel', 'Units', 'normalized', 'Position', [0.7, 0.05, 0.25, 0.12], ...
    'Callback', @(~,~) answer(inputFig,false));
setappdata(inputFig,'accepted',false);
uiwait(inputFig);
if ~isgraphics(inputFig) %closed with its close button
    return
end
accepted = getappdata(inputFig,'accepted');
channelText = get(channelBox, 'string');
motionKey = motionKeys{get(motionPopup, 'Value')};
motionChannelText = get(motionChannelBox, 'string');
close(inputFig);
if ~accepted
    return
end
asked = str2num(channelText); %#ok<ST2NM>  a list such as '82, 51' or '3:5'
if isempty(asked) || numel(asked) > 6 || any(asked < 1 | asked > nChannels | mod(asked,1) ~= 0)
    uiwait(msgbox('The channels must be one to six channels of the recording, numbered from 1.','SleepScope'));
    return
end
motionChannels = str2num(motionChannelText); %#ok<ST2NM>
motionChannels = motionChannels(:)';
switch motionKey
    case 'file'
        [name, path] = uigetfile('*.mat', 'Choose a file with a struct that has timestamps and data');
        if isequal(name,0)
            return
        end
        stored = load(fullfile(path,name));
        names = fieldnames(stored);
        motionInput = stored.(names{1});
        if ~isstruct(motionInput) || ~isfield(motionInput,'timestamps') || ~isfield(motionInput,'data')
            uiwait(msgbox('The first variable of the file must be a struct with the fields timestamps and data.','SleepScope'));
            return
        end
    otherwise
        motionInput = motionKey;
end
channels = asked(:)';
end


function answer(fig,accepted)
% Go and Cancel of the channel question
setappdata(fig,'accepted',accepted);
uiresume(fig);
end


function StateEditorSetup(f, MP, States, rawEeg, FO, eegFS)
% Builds the window: the panel of controls on the left; beside it the state
% bar, a spectrogram per channel, the motion signal and the LFP of each channel

if ~iscell(f)
    f = {f};
    rawEeg = {rawEeg};
end
nCh = length(f);
if nCh > 6
    error('SleepScope:channels','At most six channels can be shown.')
end
FO.nCh = nCh;
if ~isfield(FO,'Chs') %channels shown, numbered from 1
    FO.Chs = cellfun(@(x) x.info.Ch+1,f(:));
end
if isempty(States)
    States = zeros(1, length(f{1}.to));
end
for i = 1:nCh
    if FO.eegAlreadyDownsampled
        FO.eeg{i} = rawEeg{i};
    else
        FO.eeg{i} = rawEeg{i}(1:FO.downsample:end);
    end
end

FO.clickPoint = [];
FO.startLine = {};
FO.startLocation = [];
FO.States = States;
FO.stateHistory = {};
FO.stateHistoryNum = 0;
FO.newStates = {};
FO.currAction = 'Browse';
FO.currentState = 1;
FO.status = '';
FO.eegFS = eegFS;
FO.overlayLines = {};
FO.madeChanges = 0;
FO.spanToReset = [];
FO.CurrEventLines = {};
FO.Transitions = [];
FO.viewShown = true(1,nCh); %a spectrogram and its LFP can be hidden
FO.traceAxes = {}; %panels of more signals of the session, see drawTraces
FO.tracesShown = {};
FO.traceSettings = struct('name',{},'range',{},'custom',{},'color',{});
FO.eventOverlays = struct('name',{},'color',{});
FO.activeEvents = ''; %events of the session that Previous and Next step through
if ~isfield(FO,'Events') %events saved with the states are handed in
    FO.Events = zeros(0,2);
end

%% The window
posvar = get(0,'Screensize');
posvar(1) = 20;
posvar(2) = 20;
posvar(3) = posvar(3)-100;
posvar(4) = posvar(4)-100;
%The window is built out of sight and shown when it is ready: until then it
%has nothing for the mouse or the keys to act on
FO.fig = figure('Position', posvar, 'MenuBar', 'none', 'ToolBar', 'none', 'Visible', 'off');
window = FO.fig;
reveal = onCleanup(@() revealWindow(window)); %also when something goes wrong on the way
set(FO.fig, 'numbertitle', 'off', 'name', ['States: ', FO.baseName], 'Units', 'normalized');
%One action of the mouse or the keys is finished before the next begins
set(FO.fig, 'Interruptible', 'off', 'BusyAction', 'queue');
setappdata(FO.fig,'press',[]);
set(FO.fig, 'CloseRequestFcn', {@CloseDialog});
set(FO.fig, 'Tag', 'StateEditorMaster');
editorFigure(FO.fig);
%The controls are in a panel on the left, as in NeuroScope2; the plots fill the rest
FO.controlWidth = 300;
FO.leftPanel = uipanel('Parent',FO.fig,'Units','pixels','BorderType','none');
FO.plotPanel = uipanel('Parent',FO.fig,'Units','pixels','BorderType','none');
FO.bottomBar = uipanel('Parent',FO.fig,'Units','pixels','BorderType','none'); %time, window and a scrollbar, under the plots
FO.divider = uipanel('Parent',FO.fig,'Units','pixels','BorderType','none','BackgroundColor',[0.82 0.82 0.82]); %dragged to change the width of the controls
FO.topBar = uipanel('Parent',FO.fig,'Units','pixels','BorderType','none'); %above the plots: what a click does now
FO.modeDisp = uicontrol('Parent',FO.topBar,'Style','text','Units','pixels','Position',[10 3 400 20],'String','', ...
    'HorizontalAlignment','center','FontWeight','bold','FontSize',12,'Tooltip','What the mouse does now');
setappdata(FO.fig,'SleepScopePanels',struct('left',FO.leftPanel,'plots',FO.plotPanel,'bar',FO.bottomBar, ...
    'divider',FO.divider,'dividerWidth',5,'width',FO.controlWidth,'top',FO.topBar,'mode',FO.modeDisp));
placePanels(FO.fig);
set(FO.fig,'SizeChangedFcn',@placePanels);

%% The spectrograms as they are shown: fewer frequency bins, smoothed over time
FO.resolution = 0.5;
FO.specBin = round(sum(f{1}.fo >= 2 & f{1}.fo <= 4)/(2./FO.resolution));
FO.originalFO = f{1}.fo;
FO.to = f{1}.to;
% Each row of a spectrogram is the second that starts at its time: it is drawn
% at the middle of that second, and the recording is shown to the end of the last
FO.binWidth = 1;
if numel(FO.to) > 1
    FO.binWidth = median(diff(double(FO.to(:))));
end
FO.binCenters = double(FO.to(:)) + FO.binWidth/2;
FO.lims = [min(FO.to), max(FO.to) + FO.binWidth];
for i = 1:nCh
    [FO.unsmoothedSpec{i},FO.fo] = binSpectrogram(FO,f{i});
    FO.spec{i} = smoothSpectrogram(FO,FO.unsmoothedSpec{i});
end
for i = 2:nCh %the colours of every spectrogram cover the range of the first
    FO.spec{i} = matchRange(FO,FO.spec{i},FO.spec{1});
end

colors.states{1} = reshape([0, 0, 0], [1, 1, 3])/255;%black/wake
colors.states{2} = reshape([255, 236, 79], [1, 1, 3])/255;%yellow/drowzy
colors.states{3} = reshape([6, 113, 148], [1, 1, 3])/255;%blue/NREM
colors.states{4} = reshape([19, 166, 50], [1, 1, 3])/255;%green/Microarousal
colors.states{5} = reshape([207, 46, 49], [1, 1, 3])/255;%red/REM
colors.white = reshape([1, 1, 1], [1, 1, 3]);
colors.grey = reshape([206, 206, 206], [1, 1, 3])/255;
colors.orange = reshape([238, 113, 25], [1, 1, 3])/255;
FO.colors = colors;
FO.rows = {1,2,3,4,5};
FO.SM = ones(5, length(States), 3); %SM holds the color matrix for the states plot
for I = 1:5 %sets up the states plot
    found = find(States == I);
    FO.SM(FO.rows{I}, found, :) = repmat(colors.states{I}, [1, length(found), 1]);
end

%% The plots. Their places are set by applyLayout
% State bar
FO.lax = axes('Parent', FO.plotPanel);
FO.ilab = image(FO.to, 1:(size(FO.SM, 1)), FO.SM);
set(FO.ilab, 'HitTest', 'off');
set(FO.lax, 'YTick', [1, 2, 3, 4, 5], 'YTickLabel', {'Wake','Drowsy','NREM','MA','REM'}, 'XTick', [], 'TickLength', [0 0]);

% Spectrograms, with a line at the time that the LFP shows
for i = 1:nCh
    FO.sax{i} = axes('Parent', FO.plotPanel);
    FO.iSpec{i} = imagesc(FO.binCenters, FO.fo(FO.fo <= FO.maxFreq), FO.spec{i}(:, FO.fo <= FO.maxFreq)');
    colormap(FO.sax{i},'jet');
    ylabel(sprintf('Ch %d: Freq. (Hz)',FO.Chs(i)));
    set(FO.iSpec{i}, 'HitTest', 'off');
    set(FO.sax{i}, 'YDir', 'normal', 'XTick', [],'xticklabels',[]);
    set(FO.sax{i}, 'YLim', get(FO.sax{i}, 'YLim')); %kept when lines are drawn over it
end

% Motion signal
MP(~isnan(MP)) = zscore(MP(~isnan(MP)));
FO.max = axes('Parent', FO.plotPanel);
if ~isempty(MP)
    FO.Mplot = plot(FO.to, MP, '-k');
    ylabel('Motion ZS');
    set(FO.Mplot, 'HitTest', 'off');
    ylim([prctile(MP(~isnan(MP)), 1), prctile(MP(~isnan(MP)), 99)]);
else
    ylabel('Motion');
end

% LFP of each channel
for i = 1:nCh
    eegX = (1:length(FO.eeg{i}))/(FO.eegFS/FO.downsample);
    FO.eax{i} = axes('Parent', FO.plotPanel);
    FO.Eplot{i} = plot(eegX(eegX >= 0 & eegX <= 120), FO.eeg{i}(eegX >= 0 & eegX <= 120), 'y');
    set(FO.Eplot{i}, 'HitTest', 'off');
    set(FO.eax{i}, 'Color', [0 0 0], 'XColor', 'b');
    ylabel(sprintf('LFP Ch %d',FO.Chs(i)));
end
FO.eegWidthDisp = text(FO.eax{1}, 0.005, 0.93, '', 'Units', 'normalized', 'Color', 'r', ...
    'FontWeight', 'bold', 'VerticalAlignment', 'top', 'HitTest', 'off');

%The active time (the last click, where the LFP is shown) is marked in every panel
FO.timeLines = gobjects(0);
light = [{FO.lax}, FO.sax(:)', {FO.max}];
for i = 1:numel(light) %black on white, to be seen on any colour
    FO.timeLines(end+1) = xline(light{i}, mean(FO.lims), '-', 'Color', [1 1 1], 'LineWidth', 3.5, 'HitTest', 'off', 'Tag', 'activeTime');
    FO.timeLines(end+1) = xline(light{i}, mean(FO.lims), '-', 'Color', [0 0 0], 'LineWidth', 1.5, 'HitTest', 'off', 'Tag', 'activeTime');
end
for i = 1:nCh
    FO.timeLines(end+1) = xline(FO.eax{i}, mean(FO.lims), '-', 'Color', [1 1 1], 'LineWidth', 1.5, 'HitTest', 'off', 'Tag', 'activeTime');
end

%The spectrograms, the motion signal and the state bar show the same time; the
%LFP panels have a view of their own
linkaxes([FO.sax{:}, FO.max, FO.lax], 'x');
linkaxes([FO.eax{:}], 'x');
%The editor handles the mouse itself: no built-in zooming, panning or data tips
panels = [FO.sax(:)', FO.eax(:)', {FO.max, FO.lax}];
for i = 1:numel(panels)
    try %#ok<TRYNC>  not in MATLAB versions before R2018b
        disableDefaultInteractivity(panels{i});
        panels{i}.Toolbar.Visible = 'off';
    end
end
%Plain numbers on the time axes (no x10^4)
try %#ok<TRYNC>
    FO.max.XAxis.Exponent = 0;
    for i = 1:nCh
        FO.eax{i}.XAxis.Exponent = 0;
    end
end
FO = applyLayout(FO);

%The spectrograms and the LFP are kept with the window, not in every copy of FO
setappdata(FO.fig,'unsmoothedSpec',FO.unsmoothedSpec)
setappdata(FO.fig,'spec',FO.spec)
setappdata(FO.fig,'eeg',FO.eeg)
FO = rmfield(FO,{'spec','unsmoothedSpec','eeg'});

%% Controls: in the panel on the left
FO = buildControls(FO);

FO = setView(FO,FO.lims);
if FO.EegUpdateBoolean
    FO = updateEEG(FO);
end
FO = updateEventLines(FO);
FO = UpdateGUI(FO);
FO.loadedView = [];
guidata(FO.fig, FO);

% As the window was when it was closed last
if isstruct(FO.storedView)
    try
        restoreView(FO.fig,FO.storedView);
        FO = guidata(FO.fig);
        FO.loadedView = currentView(FO);
    catch problem %a view that no longer fits the session
        FO = guidata(FO.fig);
        FO = setStatus(FO,['The view of last time was not restored: ',problem.message]);
    end
    guidata(FO.fig, FO);
end

% The window fills the screen, as that of NeuroScope2 does
if ~verLessThan('matlab','9.4')
    try %#ok<TRYNC>  where a window cannot be maximized it keeps its size
        set(FO.fig,'WindowState','maximized');
    end
end

% Ready: the mouse and the keys act from here on, and the window is shown
set(FO.fig, 'KeyReleaseFcn', @DefKey, 'WindowButtonDownFcn', {@MouseClick}, 'WindowButtonUpFcn', {@unMouseClick}, ...
    'WindowButtonMotionFcn', {@MouseMove}, 'WindowScrollWheelFcn', {@MouseScroll});
delete(reveal);

end


function revealWindow(fig)
% Shows the window once it is built
if isgraphics(fig)
    set(fig,'Visible','on');
end
end


function view = currentView(FO)
% How the window is now: what is kept for the next time the session is opened
panels = getappdata(FO.fig,'SleepScopePanels');
view.sidebarWidth = panels.width;
view.window = get(FO.sax{1},'XLim');
view.activeTime = [];
if isfield(FO,'activeTime')
    view.activeTime = FO.activeTime;
end
view.lfpShown = FO.EegUpdateBoolean;
view.lfpSeconds = FO.eegDisplaySeconds;
view.smoothing = FO.hanningW;
view.maxFreq = FO.maxFreq;
maps = get(FO.colormapDisp,'String');
view.colormap = maps{get(FO.colormapDisp,'Value')};
view.channels = FO.Chs(:)';
view.colorLimits = zeros(FO.nCh,2);
for i = 1:FO.nCh
    view.colorLimits(i,:) = caxis(FO.sax{i});
end
view.shown = logical(FO.viewShown(:)');
series = get(FO.tsTable,'Data'); events = get(FO.evTable,'Data'); others = get(FO.otherTable,'Data');
view.timeseries = series(:,2:end); %name, Show, Range, Custom
view.events = events(:,2:end);     %name, Show, Active, Below
view.other = others(:,2:end);      %name, Show
end


function restoreView(fig,view)
% Brings the window to how it was closed last (see currentView). What does not
% fit the session any more, such as a trace whose file is gone, is skipped.
FO = guidata(fig);
if isfield(view,'sidebarWidth') && isscalar(view.sidebarWidth)
    resizeSidebar(fig,view.sidebarWidth);
end
if isfield(view,'smoothing') && any(FO.Woptions == view.smoothing) && view.smoothing ~= FO.hanningW
    set(FO.hanningWDisp,'Value',find(FO.Woptions == view.smoothing,1));
    ChangeSmoothingWindow(FO.hanningWDisp,[]);
    FO = guidata(fig);
end
if isfield(view,'maxFreq') && isscalar(view.maxFreq) && view.maxFreq ~= FO.maxFreq
    FO = ResizeFreqY(FO,(view.maxFreq - FO.maxFreq)/10);
end
if isfield(view,'colormap')
    choice = find(strcmp(get(FO.colormapDisp,'String'),view.colormap),1);
    if ~isempty(choice)
        set(FO.colormapDisp,'Value',choice);
        guidata(fig,FO);
        changeColormap(FO.colormapDisp);
    end
end
if isfield(view,'channels') && isequal(view.channels(:)',FO.Chs(:)') %the same spectrograms as then
    for i = 1:FO.nCh
        limits = view.colorLimits(i,:);
        if all(isfinite(limits)) && limits(2) > limits(1)
            caxis(FO.sax{i},limits);
        end
    end
    if isfield(view,'shown') && numel(view.shown) == FO.nCh && any(view.shown)
        FO.viewShown = reshape(logical(view.shown),size(FO.viewShown));
        for i = 1:FO.nCh
            set(FO.viewBox{i},'Value',FO.viewShown(i));
        end
    end
end
if isfield(view,'lfpSeconds') && isscalar(view.lfpSeconds)
    FO.eegDisplaySeconds = min(max(view.lfpSeconds,0.25),60);
    set(FO.eegDisplayWidthBox,'String',num2str(FO.eegDisplaySeconds));
end
if isfield(view,'lfpShown')
    FO.EegUpdateBoolean = logical(view.lfpShown);
    set(FO.updateEegOnClickCheckbox,'Value',FO.EegUpdateBoolean);
end
FO = applyLayout(FO);

% The traces, by their names
tables = {FO.tsTable,FO.evTable,FO.otherTable};
fields = {'timeseries','events','other'};
for k = 1:3
    if ~isfield(view,fields{k}) || isempty(view.(fields{k}))
        continue
    end
    data = get(tables{k},'Data');
    saved = view.(fields{k});
    for row = 1:size(data,1)
        match = find(strcmp(saved(:,1),data{row,2}),1);
        if ~isempty(match) && size(saved,2) == size(data,2)-1
            data(row,3:end) = saved(match,2:end);
        end
    end
    set(tables{k},'Data',data);
end
FO = applyTraceTables(FO);

% The time shown and the active time
if isfield(view,'window') && numel(view.window) == 2
    FO = setView(FO,view.window);
end
time = mean(get(FO.sax{1},'XLim'));
if isfield(view,'activeTime') && isscalar(view.activeTime) && view.activeTime >= FO.lims(1) && view.activeTime <= FO.lims(2)
    time = view.activeTime;
end
FO.clickPoint = time;
if FO.EegUpdateBoolean
    FO = updateEEG(FO,time);
else
    for i = 1:FO.nCh
        set(FO.Eplot{i}, 'XData', [], 'YData', []);
    end
    FO = markTime(FO,time);
end
FO = UpdateGUI(FO);
guidata(fig,FO);
end


function storeView(FO)
% Keeps how the window is in basename.eegstates.mat (StateView), unless it is
% as it was opened
file = sessionFile(FO,'.eegstates.mat');
StateView = currentView(FO);
if ~exist(file,'file') || (isfield(FO,'loadedView') && isequal(StateView,FO.loadedView))
    return
end
try
    save(file,'StateView','-append');
catch
    warning('SleepScope:view','The view could not be kept in %s.eegstates.mat.',FO.baseName);
end
end


function position = plotPositions(nShown,nTraces,withLfp,barHeight)
% Places of the plots in their panel (0 to 1), for a number of spectrograms
% shown and a number of traces under the motion signal, with or without the
% LFP panels
%   barHeight   height of the state bar, of that of the panel
left = 0.06; width = 0.915;
position.lax = [left 0.99-barHeight width barHeight];
% LFP panels at the bottom
position.eax = {};
if withLfp
    gap = 0.004; top = 0.185; bottom = 0.04;
    height = (top - bottom - gap*(nShown-1))/nShown;
    for q = 1:nShown
        position.eax{q} = [left, top - q*height - (q-1)*gap, width, height];
    end
end
% Above them the traces, and above those the motion signal
gap = 0.006; bottom = 0.04 + 0.175*withLfp;
height = min(0.07, (0.36 - gap*nTraces)/(nTraces+1));
for q = 1:nTraces
    position.traces{q} = [left, bottom + (nTraces-q)*(height+gap), width, height];
end
if nTraces == 0
    position.traces = {};
end
position.MP = [left, bottom + nTraces*(height+gap), width, height];
% The spectrograms take the rest
gap = 0.006; top = position.lax(2) - 0.01; bottom = position.MP(2) + height + 0.015;
height = (top - bottom - gap*(nShown-1))/nShown;
for q = 1:nShown
    position.sax{q} = [left, top - q*height - (q-1)*gap, width, height];
end
end


function FO = applyLayout(FO)
% Places the plots. The spectrograms and LFP panels that are shown share the
% room; those that are hidden are moved out of sight, as are all LFP panels
% when the LFP is not shown.
shown = find(FO.viewShown);
nTraces = numel(FO.traceAxes);
% The state bar keeps a height at which the names of its five rows can be read
pixels = getpixelposition(FO.plotPanel);
position = plotPositions(numel(shown),nTraces,FO.EegUpdateBoolean,min(max(62/pixels(4),0.03),0.25));
set(FO.lax, 'Position', position.lax);
set(FO.max, 'Position', position.MP);
for i = 1:FO.nCh
    k = find(shown == i);
    if isempty(k)
        set(FO.sax{i}, 'Position', [2 2 0.1 0.1]);
        set(FO.eax{i}, 'Position', [2 2 0.1 0.1]);
        continue
    end
    set(FO.sax{i}, 'Position', position.sax{k});
    if ~FO.EegUpdateBoolean
        set(FO.eax{i}, 'Position', [2 2 0.1 0.1]);
        continue
    end
    set(FO.eax{i}, 'Position', position.eax{k});
    if k == numel(shown) %the time is written under the lowest LFP panel
        set(FO.eax{i}, 'XTickLabelMode', 'auto');
    else
        set(FO.eax{i}, 'XTickLabel', []);
    end
end
for q = 1:nTraces
    set(FO.traceAxes{q}, 'Position', position.traces{q});
    if q == nTraces
        set(FO.traceAxes{q}, 'XTickMode', 'auto', 'XTickLabelMode', 'auto');
    else
        set(FO.traceAxes{q}, 'XTickLabel', []);
    end
end
if nTraces == 0 %the time of the view is written under the lowest of these panels
    set(FO.max, 'XTickLabelMode', 'auto');
else
    set(FO.max, 'XTickLabel', []);
end
set(FO.eegWidthDisp, 'Parent', FO.eax{shown(1)});
% Where the mouse acts: from left to right, and the heights of the panels
FO.xplotLims = [position.lax(1), position.lax(1) + position.lax(3)];
edges = @(p) [p(2), p(2) + p(4)];
main = [position.sax(:); position.traces(:)];
FO.yplotLims = [cell2mat(cellfun(edges,main,'UniformOutput',false)); edges(position.lax); edges(position.MP)];
FO.yplotLFPLims = zeros(0,2);
if ~isempty(position.eax)
    FO.yplotLFPLims = cell2mat(cellfun(edges,position.eax(:),'UniformOutput',false));
end
end


function items = availableTraces(FO)
% What can be shown beside the LFP: the other data of the session that
% CellExplorer keeps in its folder (found as NeuroScope2 finds it), and two
% signals made here.
%   items.timeseries, items.events   names of the files of those kinds
%   items.other                      everything else that can be a trace
items = struct('timeseries',{{}},'events',{{}},'other',{{'Theta/delta ratio'}});
if isfield(FO,'scoring') && ~isempty(FO.scoring)
    items.other = [items.other, {'Scoring: slow wave','Scoring: theta','Scoring: EMG'}];
end
found = struct();
try %#ok<TRYNC>  a folder that cannot be listed has no traces
    found = detectCellExplorerFiles(FO.basePath,FO.baseName);
end
if ~isstruct(found)
    found = struct();
end
names = @(kind) reshape(cellstr(found.(kind)),1,[]);
if isfield(found,'timeseries')
    items.timeseries = names('timeseries');
end
if isfield(found,'events')
    items.events = names('events');
end
if exist(sessionFile(FO,'.spikes.cellinfo.mat'),'file')
    items.other{end+1} = 'Population firing rate';
end
if isfield(found,'behavior')
    items.other = [items.other, strcat({'behavior: '},names('behavior'))];
end
if isfield(found,'states') %the sleep states themselves are in the state bar
    items.other = [items.other, strcat({'states: '},setdiff(names('states'),{'SleepState','SleepStateEpisodes'},'stable'))];
end
if isfield(found,'manipulation')
    items.other = [items.other, strcat({'manipulation: '},names('manipulation'))];
end
end


function scoring = scoringSignals(SleepState)
% The three signals that scoreSleepStates scored the states from, with their
% thresholds; empty for states that were not scored from signals
scoring = [];
if isempty(SleepState) || ~isfield(SleepState,'detectorinfo') || ~isfield(SleepState.detectorinfo,'detectionparms') ...
        || ~isfield(SleepState.detectorinfo.detectionparms,'SleepScoreMetrics')
    return
end
metrics = SleepState.detectorinfo.detectionparms.SleepScoreMetrics;
if ~isstruct(metrics) || ~all(isfield(metrics,{'t_clus','broadbandSlowWave','thratio','motiondata','histsandthreshs'}))
    return
end
scoring = struct('t',double(metrics.t_clus(:)),'slowWave',double(metrics.broadbandSlowWave(:)), ...
    'theta',double(metrics.thratio(:)),'motion',double(metrics.motiondata(:)),'thresholds',metrics.histsandthreshs, ...
    'metrics',metrics,'minTimes',[],'automatic',metrics.histsandthreshs);
if isfield(metrics,'histsandthreshs_orig') && isstruct(metrics.histsandthreshs_orig)
    scoring.automatic = metrics.histsandthreshs_orig; %as scoreSleepStates found them, before they were moved
end
if isfield(SleepState.detectorinfo.detectionparms,'MinTimeWindowParms')
    scoring.minTimes = SleepState.detectorinfo.detectionparms.MinTimeWindowParms; %shortest states, for scoring again
end
end


function thresholds = currentThresholds(FO)
% The thresholds in use: as they were moved in this window, otherwise those
% that the states were scored with
if isfield(FO,'AutoScore') && isfield(FO.AutoScore,'histsandthreshs') && isstruct(FO.AutoScore.histsandthreshs)
    thresholds = FO.AutoScore.histsandthreshs;
else
    thresholds = FO.scoring.thresholds;
end
for name = {'stickySW','stickyTH','stickyMotion'}
    if ~isfield(thresholds,name{1})
        thresholds.(name{1}) = false;
    end
end
end


function FO = setThreshold(FO,kind,value)
% Gives one threshold (1 slow wave, 2 theta, 3 EMG) a value and scores the
% states again
names = {'swthresh','THthresh','MotionThresh'};
labels = {'Slow wave','Theta','EMG'};
thresholds = currentThresholds(FO);
thresholds.(names{kind}) = value;
FO = rescoreStates(FO,thresholds,sprintf('%s threshold %.3g',labels{kind},value));
end


function FO = rescoreStates(FO,thresholds,what)
% Scores the states again from the signals of the scoring, with these
% thresholds. It is one change that can be undone, thresholds included; the
% message says how many seconds changed their state.
before = currentThresholds(FO);
[~,scored] = ce.sleep.determineStates(FO.scoring.metrics,FO.scoring.minTimes,thresholds);
states = interp1(double(scored.timestamps(:)),double(scored.states(:)),double(FO.to(:)),'nearest');
states(isnan(states)) = 0; %the spectrograms start before the scoring does
states = reshape(states,size(FO.States));
changed = nnz(states ~= FO.States);
FO.stateHistory = FO.stateHistory(1:FO.stateHistoryNum);
FO.newStates = FO.newStates(1:FO.stateHistoryNum);
FO.stateHistory{end + 1} = struct('location',1,'state',FO.States,'thresholds',before,'image',FO.SM);
FO = showStates(FO,1,states,false);
FO.newStates{end + 1} = struct('location',1,'state',states,'thresholds',thresholds,'image',FO.SM);
FO.stateHistoryNum = FO.stateHistoryNum + 1;
FO = useThresholds(FO,thresholds);
FO = setStatus(FO,sprintf('%s: %d s changed state (U undoes it)',what,changed));
refreshThresholdsWindow(FO);
end


function FO = useThresholds(FO,thresholds)
% Makes these the thresholds in use, and shows them where they are drawn
FO.AutoScore.histsandthreshs = thresholds;
if any(strncmp(FO.tracesShown,'Scoring: ',9))
    FO = drawTraces(FO);
end
end


function [kind,line] = thresholdUnderPointer(FO,c)
% Which threshold of a trace of the scoring is under a point of the panel of
% the plots (1 slow wave, 2 theta, 3 EMG; 0 for none), and its line
kind = 0;
line = [];
if ~isfield(FO,'thresholdLines') || isempty(FO.thresholdLines) || c(1) < FO.xplotLims(1) || c(1) > FO.xplotLims(2)
    return
end
plots = getpixelposition(FO.plotPanel);
for index = 1:numel(FO.thresholdLines)
    candidate = FO.thresholdLines(index);
    if ~isgraphics(candidate.line)
        continue
    end
    place = get(candidate.axes,'Position');
    range = get(candidate.axes,'YLim');
    height = place(2) + (get(candidate.line,'Value') - range(1))/diff(range)*place(4);
    if abs(c(2) - height)*plots(4) <= 5 %within a few pixels of the line
        kind = candidate.kind;
        line = candidate.line;
        return
    end
end
end


function trace = loadTrace(FO,name)
% The data of a trace, for each second of the spectrograms (drawn at the middle
% of the second).
%   .label      text beside its panel
%   .x          the times of the values: the middle of each second, or the
%               second itself for the signals of the scoring
%   .y          [seconds x lines] values, for lines
%   .marks      times to mark with a tick (events)
%   .intervals  for states: a struct array with .name and .times [n x 2]
%   .threshold  a value to draw a line at (the scoring signals), which can be
%               dragged; .kind says which threshold it is, and .sticky has the
%               two levels of a sticky threshold
edges = [FO.to(:); FO.to(end)+FO.binWidth];
trace = struct('name',name,'label',name,'x',FO.binCenters,'y',[],'marks',[],'intervals',[],'lineNames',{{}}, ...
    'threshold',[],'sticky',[],'kind',0);
parts = strsplit(name,': ');
switch parts{1}
    case 'Theta/delta ratio'
        unsmoothed = getappdata(FO.fig,'unsmoothedSpec');
        for view = 1:FO.nCh
            ratio = mean(unsmoothed{view}(:, FO.fo >= 5 & FO.fo <= 10), 2)./mean(unsmoothed{view}(:, FO.fo >= 0.5 & FO.fo <= 4), 2);
            if FO.hanningW > 0 && numel(ratio) > FO.hanningW
                ratio = convtrimIn(ratio, hanning(FO.hanningW))/sum(hanning(FO.hanningW));
            end
            trace.y(:,view) = log10(double(ratio));
            trace.lineNames{view} = sprintf('Ch %d',FO.Chs(view));
        end
        trace.label = {'Theta/delta','(log10)'};
    case 'Scoring' %a signal of scoreSleepStates, with the threshold that is in use
        kind = find(strcmp(parts{2},{'slow wave','theta','EMG'}));
        fields = {'slowWave','theta','motion'};
        % These are scored from the two seconds around a whole second, and belong there
        seconds = double(FO.to(:));
        values = interp1(FO.scoring.t,FO.scoring.(fields{kind}),seconds,'nearest','extrap');
        scored = interp1(FO.scoring.t,FO.scoring.t,seconds,'nearest','extrap');
        values(abs(scored - seconds) > 1.5) = NaN; %time that was left out of the scoring
        trace.x = seconds;
        trace.y = values;
        thresholds = currentThresholds(FO);
        names = {'swthresh','THthresh','MotionThresh'};
        sticky = {'stickySW','stickyTH','stickyMotion'};
        trace.threshold = double(thresholds.(names{kind}));
        trace.kind = kind;
        if thresholds.(sticky{kind}) %the two levels that a sticky threshold works with
            levels = ce.sleep.stickyLevels(FO.scoring.metrics,thresholds);
            trace.sticky = levels(kind,isfinite(levels(kind,:)));
        end
        labels = {'Slow wave','Theta','EMG'};
        trace.label = {labels{kind},'(scoring)'};
    case 'timeseries'
        data = loadStruct(parts{2},'timeseries','session',FO.session);
        values = double(data.data);
        if size(values,1) ~= numel(data.timestamps)
            values = values';
        end
        trace.y = perSecond(double(data.timestamps(:)),values(:,1:min(end,4)),edges);
        trace.label = parts{2};
    case 'events'
        data = loadStruct(parts{2},'events','session',FO.session);
        if isfield(data,'peaks') && ~isempty(data.peaks)
            times = double(data.peaks(:));
        else
            times = double(data.timestamps(:,1));
        end
        counts = histcounts(times,edges)';
        trace.y = movmean(counts,max(FO.hanningW,1));
        trace.marks = times;
        trace.label = {parts{2},'(per s)'};
    case 'behavior'
        data = loadStruct(parts{2},'behavior','session',FO.session);
        if isfield(data,'speed') && numel(data.speed) == numel(data.timestamps)
            speed = double(data.speed(:));
            times = double(data.timestamps(:));
        elseif isfield(data,'position') && isfield(data.position,'x') && isfield(data.position,'y')
            times = double(data.timestamps(:));
            speed = hypot(diff(double(data.position.x(:))),diff(double(data.position.y(:))))./diff(times);
            times = times(1:end-1);
        else
            error('SleepScope:trace','%s has no speed, and no position to take it from.',parts{2})
        end
        trace.y = perSecond(times,speed,edges);
        trace.label = {parts{2},'speed'};
    case {'states','manipulation'}
        data = loadStruct(parts{2},parts{1},'session',FO.session);
        if isfield(data,'ints') && isstruct(data.ints)
            sets = fieldnames(data.ints);
            for k = 1:numel(sets)
                trace.intervals(end+1).name = sets{k}; %#ok<AGROW>
                trace.intervals(end).times = double(data.ints.(sets{k}));
            end
        elseif isfield(data,'timestamps') && size(data.timestamps,2) == 2
            trace.intervals = struct('name',parts{2},'times',double(data.timestamps));
        else
            error('SleepScope:trace','%s has no intervals (.ints, or .timestamps with two columns).',parts{2})
        end
        trace.label = parts{2};
    case 'Population firing rate'
        spikes = loadStruct('spikes','cellinfo','session',FO.session);
        times = cellfun(@(cell) double(cell(:)),spikes.times(:),'UniformOutput',false);
        trace.y = histcounts(vertcat(times{:}),edges)'/numel(times);
        trace.label = {'Population','rate (Hz)'};
    otherwise
        error('SleepScope:trace','Unknown trace %s.',name)
end
end


function values = perSecond(timestamps,data,edges)
% Mean of the samples in each second; NaN where a second has none
bin = discretize(timestamps,edges);
inside = ~isnan(bin);
values = nan(numel(edges)-1,size(data,2));
for column = 1:size(data,2)
    values(:,column) = accumarray(bin(inside),data(inside,column),[numel(edges)-1 1],@mean,NaN);
end
end


function color = rowColor(row)
% The colour of a row of the tables of traces, and of what it shows
palette = lines(7);
color = palette(mod(row-1,7)+1,:);
end


function fillTraceTable(table,rows,webFigure)
% Puts the rows into a table of traces, each with its colour in the first column
set(table,'Data',rows);
for row = 1:size(rows,1)
    color = rowColor(row);
    if webFigure
        addStyle(table,uistyle('BackgroundColor',color),'cell',[row 1]);
    else %a cell of a table in a Java figure is coloured with HTML
        rows{row,1} = sprintf('<html><body bgcolor="#%02X%02X%02X">&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;',round(color*255));
    end
end
if ~webFigure
    set(table,'Data',rows);
end
end


function traceTableEdited(table,event)
% A box or a list of one of the tables of traces was changed
FO = guidata(table);
if strcmp(get(table,'Tag'),'events') && event.Indices(2) == 4 && isequal(event.NewData,true)
    data = get(table,'Data'); %one kind of event is the active one
    data(:,4) = {false};
    data{event.Indices(1),4} = true;
    set(table,'Data',data);
end
FO = applyTraceTables(FO);
FO = UpdateGUI(FO);
guidata(FO.fig, FO);
end


function FO = applyTraceTables(FO)
% Reads the three tables of traces, loads what they ask for and shows it:
%   time series    Show: a panel. Range: its limits from the whole trace, from
%                  what the window shows, or as typed under Custom ('0 40')
%   events         Show: lines over the spectrograms. Active: Previous and Next
%                  go from event to event. Below: a panel with their rate
%   others         Show: a panel
shown = {};
settings = struct('name',{},'range',{},'custom',{},'color',{});
overlays = struct('name',{},'color',{});
active = '';

series = get(FO.tsTable,'Data');
for row = 1:size(series,1)
    name = ['timeseries: ',series{row,2}];
    if series{row,3}
        [FO,loaded] = loadForTable(FO,name);
        if loaded
            shown{end+1} = name; %#ok<AGROW>
            settings(end+1) = struct('name',name,'range',series{row,4},'custom',series{row,5},'color',rowColor(row)); %#ok<AGROW>
        else
            series{row,3} = false;
        end
    end
end
events = get(FO.evTable,'Data');
for row = 1:size(events,1)
    name = ['events: ',events{row,2}];
    if events{row,3} || events{row,4} || events{row,5}
        [FO,loaded] = loadForTable(FO,name);
        if ~loaded
            events(row,3:5) = {false};
            continue
        end
    end
    if events{row,3}
        overlays(end+1) = struct('name',name,'color',rowColor(row)); %#ok<AGROW>
    end
    if events{row,4}
        active = name;
    end
    if events{row,5}
        shown{end+1} = name; %#ok<AGROW>
        settings(end+1) = struct('name',name,'range','Full trace','custom','','color',rowColor(row)); %#ok<AGROW>
    end
end
others = get(FO.otherTable,'Data');
for row = 1:size(others,1)
    name = others{row,2};
    if others{row,3}
        [FO,loaded] = loadForTable(FO,name);
        if loaded
            shown{end+1} = name; %#ok<AGROW>
            settings(end+1) = struct('name',name,'range','Full trace','custom','','color',rowColor(row)); %#ok<AGROW>
        else
            others{row,3} = false;
        end
    end
end
set(FO.tsTable,'Data',series); set(FO.evTable,'Data',events); set(FO.otherTable,'Data',others);

FO.tracesShown = shown;
FO.traceSettings = settings;
FO.eventOverlays = overlays;
FO.activeEvents = active;
FO = drawTraces(FO);
FO = drawEventOverlays(FO);
end


function [FO,loaded] = loadForTable(FO,name)
% Loads the data of a trace once; false, with a message, when that fails
loaded = true;
cache = getappdata(FO.fig,'traceData');
if isempty(cache)
    cache = struct('name',{},'trace',{});
end
if strcmp(name,'Theta/delta ratio') || strncmp(name,'Scoring: ',9) || any(strcmp({cache.name},name))
    return
end
FO = setStatus(FO,['Loading ',name,'...']);
set(FO.fig,'Pointer','watch');
drawnow
try
    cache(end+1) = struct('name',name,'trace',loadTrace(FO,name));
    setappdata(FO.fig,'traceData',cache);
    FO = setStatus(FO,'');
catch problem
    loaded = false;
    FO = setStatus(FO,['Not shown: ',problem.message]);
end
end


function trace = cachedTrace(FO,name)
% The data of a trace that was loaded
if strcmp(name,'Theta/delta ratio') || strncmp(name,'Scoring: ',9)
    trace = loadTrace(FO,name); %follows the channels and the smoothing, or the thresholds
else
    cache = getappdata(FO.fig,'traceData');
    trace = cache(strcmp({cache.name},name)).trace;
end
end


function FO = drawTraces(FO)
% Draws the panels of the traces that are shown, anew
view = get(FO.sax{1}, 'XLim');
for q = 1:numel(FO.traceAxes)
    FO.timeLines(ismember(FO.timeLines,findall(FO.traceAxes{q}))) = [];
    delete(FO.traceAxes{q});
end
FO.traceAxes = {};
FO.thresholdLines = struct('axes',{},'kind',{},'line',{});
palette = lines(7);
for q = 1:numel(FO.tracesShown)
    name = FO.tracesShown{q};
    trace = cachedTrace(FO,name);
    setting = FO.traceSettings(strcmp({FO.traceSettings.name},name));
    ax = axes('Parent', FO.plotPanel, 'XTick', []);
    hold(ax,'on');
    if ~isempty(trace.intervals) %bars, one row for each kind of interval
        for k = 1:numel(trace.intervals)
            times = trace.intervals(k).times;
            x = [times, nan(size(times,1),1)]';
            plot(ax, x(:), k*ones(numel(x),1), '-', 'Color', palette(mod(k-1,7)+1,:), 'LineWidth', 5, 'HitTest', 'off');
        end
        set(ax, 'YLim', [0.4 numel(trace.intervals)+0.6], 'YDir', 'reverse', 'YTick', 1:numel(trace.intervals), ...
            'YTickLabel', strrep({trace.intervals.name},'_',' '));
    else
        for k = 1:size(trace.y,2)
            if size(trace.y,2) == 1
                ink = setting.color; %the colour of its row in the table
            else
                ink = palette(mod(k-1,7)+1,:);
            end
            plot(ax, trace.x, trace.y(:,k), '-', 'Color', ink, 'HitTest', 'off', 'Tag', 'trace');
            if numel(trace.lineNames) >= k
                text(ax, 0.005+0.05*(k-1), 0.93, trace.lineNames{k}, 'Units', 'normalized', 'Color', ink, ...
                    'FontWeight', 'bold', 'VerticalAlignment', 'top', 'HitTest', 'off');
            end
        end
        setappdata(ax,'trace',struct('y',trace.y,'marks',trace.marks,'range',setting.range,'custom',setting.custom,'ink',setting.color));
        if ~isempty(trace.threshold) %dragged with the mouse to score again
            for level = trace.sticky
                yline(ax, level, ':', 'Color', [0.85 0.1 0.1], 'LineWidth', 1, 'HitTest', 'off', 'Tag', 'sticky');
            end
            FO.thresholdLines(end+1) = struct('axes',ax,'kind',trace.kind,'line', ...
                yline(ax, trace.threshold, '--', 'Color', [0.85 0.1 0.1], 'LineWidth', 1.5, 'HitTest', 'off', 'Tag', 'threshold'));
        end
        if ~isempty(trace.marks) %a tick for each event, above the rate
            plot(ax, trace.marks, nan(size(trace.marks)), '|', 'Color', setting.color, 'MarkerSize', 5, 'HitTest', 'off', 'Tag', 'marks');
        end
    end
    ylabel(ax, strrep(trace.label,'_',' '));
    set(ax, 'Box', 'on', 'XLim', view);
    try %#ok<TRYNC>  not in MATLAB versions before R2018b
        disableDefaultInteractivity(ax);
        ax.Toolbar.Visible = 'off';
        ax.XAxis.Exponent = 0;
    end
    FO.timeLines(end+1) = xline(ax, FO.lims(1), '-', 'Color', [1 1 1], 'LineWidth', 3.5, 'HitTest', 'off', 'Tag', 'activeTime');
    FO.timeLines(end+1) = xline(ax, FO.lims(1), '-', 'Color', [0 0 0], 'LineWidth', 1.5, 'HitTest', 'off', 'Tag', 'activeTime');
    FO.traceAxes{q} = ax;
end
linkaxes([FO.sax{:}, FO.max, FO.lax, FO.traceAxes{:}], 'x');
FO = applyLayout(FO);
scaleTraces(FO,false);
FO = setView(FO,view);
if isfield(FO,'activeTime')
    FO = markTime(FO,FO.activeTime);
end
end


function scaleTraces(FO,onlyWindow)
% The limits of the panels of the traces: of the whole trace, of what the
% window shows, or as typed. With onlyWindow, only those that follow the window.
view = get(FO.sax{1}, 'XLim');
inView = FO.binCenters >= view(1) & FO.binCenters <= view(2);
for q = 1:numel(FO.traceAxes)
    ax = FO.traceAxes{q};
    trace = getappdata(ax,'trace');
    if isempty(trace) || (onlyWindow && ~strcmp(trace.range,'Window'))
        continue
    end
    limits = [min(trace.y(:)), max(trace.y(:))];
    switch trace.range
        case 'Window'
            shown = trace.y(inView,:);
            limits = [min(shown(:)), max(shown(:))];
        case 'Custom'
            typed = sscanf(strrep(char(trace.custom),',',' '),'%f')';
            if numel(typed) == 2 && typed(2) > typed(1)
                limits = typed;
            end
    end
    if numel(limits) ~= 2 || ~all(isfinite(limits)) || limits(2) <= limits(1)
        continue
    end
    marks = findobj(ax,'Tag','marks');
    if ~isempty(marks) %room above the rate for the ticks of the events
        set(marks,'YData',(limits(2) + 0.12*diff(limits))*ones(size(get(marks,'XData'))));
        limits(2) = limits(2) + 0.2*diff(limits);
    end
    set(ax, 'YLim', limits, 'YTick', limits(1) + [0.2 0.8]*diff(limits)); %two numbers, clear of the panels above and below
    try %#ok<TRYNC>
        ytickformat(ax,'%.3g');
    end
end
end


function FO = drawEventOverlays(FO)
% Lines over the spectrograms for the events with 'Show' in their table
delete(findall(FO.fig,'Tag','eventOverlay'));
for k = 1:numel(FO.eventOverlays)
    trace = cachedTrace(FO,FO.eventOverlays(k).name);
    x = [trace.marks(:), trace.marks(:), nan(numel(trace.marks),1)]';
    y = repmat([0 1e4 nan],numel(trace.marks),1)';
    for i = 1:FO.nCh
        line(x(:), y(:), 'Parent', FO.sax{i}, 'Color', FO.eventOverlays(k).color, 'LineWidth', 0.5, 'HitTest', 'off', 'Tag', 'eventOverlay');
    end
end
end


function [binned,fo] = binSpectrogram(FO,fspec)
% Averages neighbouring frequencies of a spectrogram: FO.specBin of them a bin
starts = 1:FO.specBin:(size(fspec.spec, 2) - FO.specBin);
used = 1:numel(starts)*FO.specBin;
binned = reshape(mean(reshape(fspec.spec(:, used), size(fspec.spec,1), FO.specBin, numel(starts)), 2), size(fspec.spec,1), numel(starts));
fo = mean(reshape(fspec.fo(used), FO.specBin, numel(starts)), 1)';
end


function spec = smoothSpectrogram(FO,unsmoothed)
% Logarithm of the power, smoothed over FO.hanningW seconds
if FO.hanningW == 0
    spec = log10(unsmoothed);
else
    spec = log10(convWithIn(unsmoothed, hanning(FO.hanningW)));
end
end


function spec = matchRange(FO,spec,reference)
% Scales a spectrogram to the range of another, up to the highest frequency shown
shown = FO.fo <= FO.maxFreq;
min1 = min(min(reference(:, shown)));
max1 = max(max(reference(:, shown)));
spec = spec - min(min(spec(:, shown)));
spec = spec./max(max(spec(:, shown)));
spec = spec.*(max1 - min1) + min1;
end


function fspec = channelSpectrogram(FO,eeg,eegFS,channel)
% The whitened multitaper spectrogram of one channel, one row per second, in
% the form that is kept in basename.eegstates.mat
weeg = ce.lfp.whiten(eeg,eegFS*2000,1);
[fspec.spec, fspec.fo, fspec.to] = ce.lfp.multitaperSpectrogram(weeg, 3072, eegFS, eegFS, 0, [], [], [], [0 200]);
fspec.spec = single(fspec.spec);
fspec.info.Ch = channel-1; %numbered from 0, as Buzcode stores it
fspec.info.channel = channel;
fspec.info.FileInfo.name = FO.baseName;
end


function toggleView(box,view)
% 'Show' of a spectrogram: hides or shows it and its LFP panel
FO = guidata(box);
want = logical(get(box,'Value'));
if ~want && nnz(FO.viewShown) == 1
    set(box,'Value',1);
    setStatus(FO,'One spectrogram stays shown');
    return
end
FO.viewShown(view) = want;
FO = applyLayout(FO);
guidata(FO.fig, FO);
end


function brightenView(fig,view,delta)
% Colour scale of one spectrogram
FO = guidata(fig);
if isnan(delta) %from the values shown
    caxis(FO.sax{view},'auto');
else
    caxis(FO.sax{view}, caxis(FO.sax{view}) + delta);
end
end


function changeChannel(box,view)
% The channel box of a spectrogram: shows another channel there and in its LFP
% panel. The spectrogram is computed and kept in basename.eegstates.mat.
FO = guidata(box);
channel = str2double(get(box,'String'));
nChannels = FO.session.extracellular.nChannels;
if isnan(channel) || mod(channel,1) ~= 0 || channel < 1 || channel > nChannels
    set(box,'String',int2str(FO.Chs(view)));
    setStatus(FO,sprintf('Channels are 1 to %d',nChannels));
    return
end
if channel == FO.Chs(view)
    return
end
FO = setStatus(FO,sprintf('Computing the spectrogram of channel %d...',channel));
set(FO.fig,'Pointer','watch');
drawnow
try
    [eeg,eegFS] = loadEeg(FO,channel,FO.lfpInput);
    fspec = channelSpectrogram(FO,eeg,eegFS,channel);
catch problem
    set(box,'String',int2str(FO.Chs(view)));
    FO = setStatus(FO,['Channel not changed: ',problem.message]);
    FO = UpdateGUI(FO);
    guidata(FO.fig, FO);
    return
end

% For the next time the session is opened
file = sessionFile(FO,'.eegstates.mat');
if exist(file,'file')
    stored = load(file);
    StateInfo = stored.StateInfo;
    if ~isfield(StateInfo,'channels')
        StateInfo.channels = StateInfo.Chs(:)'+1;
    end
    StateInfo.fspec{view} = fspec;
    StateInfo.Chs(view) = channel-1;
    StateInfo.channels(view) = channel;
    if isfield(StateInfo,'rawEeg')
        StateInfo.rawEeg{view} = eeg;
    end
    stored.StateInfo = StateInfo;
    save(file,'-struct','stored'); %with what else the file holds
end

% In the window
spec = getappdata(FO.fig,'spec');
unsmoothed = getappdata(FO.fig,'unsmoothedSpec');
shownEeg = getappdata(FO.fig,'eeg');
unsmoothed{view} = binSpectrogram(FO,fspec);
spec{view} = smoothSpectrogram(FO,unsmoothed{view});
if view > 1
    spec{view} = matchRange(FO,spec{view},spec{1});
end
shownEeg{view} = eeg(1:FO.downsample:end);
setappdata(FO.fig,'spec',spec);
setappdata(FO.fig,'unsmoothedSpec',unsmoothed);
setappdata(FO.fig,'eeg',shownEeg);
set(FO.iSpec{view}, 'CData', spec{view}(:, FO.fo <= FO.maxFreq)');
caxis(FO.sax{view},'auto');
if numel(FO.overlayLines) >= view && isgraphics(FO.overlayLines{view})
    delete(FO.overlayLines{view}); %it belonged to the channel that was shown
end
FO.Chs(view) = channel;
ylabel(FO.sax{view},sprintf('Ch %d: Freq. (Hz)',channel)); ylabel(FO.eax{view},sprintf('LFP Ch %d',channel));
if isempty(FO.lfpInput)
    cacheShownLfp(FO,shownEeg,FO.Chs);
end
if any(strcmp(FO.tracesShown,'Theta/delta ratio'))
    FO = drawTraces(FO);
end
if FO.EegUpdateBoolean
    FO = updateEEG(FO,mean(get(FO.eax{1}, 'XLim')));
end
FO = setStatus(FO,sprintf('Spectrogram %d shows channel %d',view,channel));
FO = UpdateGUI(FO);
guidata(FO.fig, FO);
end


function channelOverview(fig,view)
% 'Pick' of a spectrogram: a window with the delta power, the theta power and
% the slope of the power spectrum of every channel, to choose a channel from.
% The line under the pointer says which channel it is on; a click shows that
% channel in the spectrogram chosen at the top of the window.
FO = guidata(fig);
spectra = getappdata(fig,'channelSpectra');
if isempty(spectra)
    FO = setStatus(FO,'Reading a sample of every channel...');
    set(fig,'Pointer','watch');
    drawnow
    try
        spectra = ce.lfp.channelSpectra(FO.session);
    catch problem
        FO = setStatus(FO,['No overview of the channels: ',problem.message]);
        FO = UpdateGUI(FO);
        guidata(fig,FO);
        return
    end
    setappdata(fig,'channelSpectra',spectra);
    FO = setStatus(FO,'');
    FO = UpdateGUI(FO);
    guidata(fig,FO);
end

% Channels in the order of their electrode groups
picker.order = [];
picker.group = [];
try %#ok<TRYNC>  a session without electrode groups: in the order of the file
    groups = FO.session.extracellular.electrodeGroups.channels;
    for g = 1:numel(groups)
        picker.order = [picker.order, groups{g}(:)'];
        picker.group = [picker.group, g*ones(1,numel(groups{g}))];
    end
end
[picker.order,first] = unique(picker.order,'stable');
picker.group = picker.group(first);
known = ismember(picker.order,spectra.channels);
picker.order = picker.order(known);
picker.group = picker.group(known);
rest = setdiff(spectra.channels,picker.order,'stable');
picker.order = [picker.order, rest];
picker.group = [picker.group, zeros(1,numel(rest))];
[~,column] = ismember(picker.order,spectra.channels);
nChannels = numel(picker.order);
bad = ismember(picker.order,get_bad_channels(FO.session));
picker.values = [10*log10(spectra.delta(column)); 10*log10(spectra.theta(column)); spectra.slope(column)];
picker.editor = fig;

window = findall(groot,'Type','figure','Tag','SleepScopeChannels');
delete(window);
window = figure('Tag','SleepScopeChannels','NumberTitle','off','MenuBar','none','ToolBar','none', ...
    'Position',[120 120 960 640],'Name',['Channels: ', FO.baseName],'Units','normalized', ...
    'WindowButtonMotionFcn',@pickerHover,'WindowButtonDownFcn',@pickerClick);
setappdata(window,'SleepScopeEditor',fig);
background = get(window,'Color');

% What to do, and for which spectrogram
uicontrol(window,'Style','text','Units','normalized','Position',[0.07 0.945 0.33 0.035],'BackgroundColor',background, ...
    'HorizontalAlignment','left','FontWeight','bold','String','Click a channel to show it in');
picker.viewList = uicontrol(window,'Style','popupmenu','Units','normalized','Position',[0.31 0.945 0.2 0.04], ...
    'String',arrayfun(@(v) sprintf('Spectrogram %d',v),1:FO.nCh,'UniformOutput',false),'Value',view, ...
    'Callback',@(~,~) pickerMarks(window));
picker.readout = uicontrol(window,'Style','text','Units','normalized','Position',[0.07 0.895 0.9 0.035],'BackgroundColor',background, ...
    'HorizontalAlignment','left','String','Move the pointer over the plots: the channel under it is named here.');

labels = {'Delta power, 1-4 Hz (dB)','Theta power, 5-10 Hz (dB)','Slope of the spectrum, 4-90 Hz'};
picker.xlim = [0.5 nChannels+0.5];
picker.place = [0.07 0.07 0.9 0.80]; %of the three plots together
height = picker.place(4)/3;
% Names of the electrode groups under the lowest plot
groupNumbers = unique(picker.group(picker.group > 0),'stable');
centers = arrayfun(@(g) mean(find(picker.group == g)),groupNumbers);
borders = arrayfun(@(g) find(picker.group == g,1,'last'),groupNumbers) + 0.5;
for row = 1:3
    ax = axes('Parent',window,'Position',[picker.place(1), picker.place(2)+(3-row)*height+0.02, picker.place(3), height-0.035]);
    hold(ax,'on');
    plot(ax,1:nChannels,picker.values(row,:),'-','Color',[0.7 0.7 0.7]);
    plot(ax,find(~bad),picker.values(row,~bad),'.k','MarkerSize',12);
    if any(bad)
        plot(ax,find(bad),picker.values(row,bad),'x','Color',[0.6 0.6 0.6],'MarkerSize',8,'LineWidth',1.5);
    end
    for b = borders(1:end-1) %between electrode groups
        xline(ax,b,':','Color',[0.6 0.6 0.6]);
    end
    set(ax,'XLim',picker.xlim,'Box','off','XTick',centers,'XTickLabel',[]);
    if row == 3
        set(ax,'XTickLabel',arrayfun(@(g) sprintf('%d',g),groupNumbers,'UniformOutput',false));
        xlabel(ax,'Electrode group (its channels in their order; crosses: tagged Bad)');
    end
    ylabel(ax,labels{row});
    try %#ok<TRYNC>
        disableDefaultInteractivity(ax);
        ax.Toolbar.Visible = 'off';
    end
    picker.axes(row) = ax;
    picker.cursor(row) = xline(ax,1,'-','Color',[0.9 0.6 0],'LineWidth',1.5,'Visible','off');
end
picker.marks = gobjects(0);
setappdata(window,'picker',picker);
pickerMarks(window);
end


function pickerMarks(window)
% Marks the channels that the spectrograms show: the one that a click changes
% in red, the others in blue
picker = getappdata(window,'picker');
FO = guidata(picker.editor);
delete(picker.marks(isgraphics(picker.marks)));
picker.marks = gobjects(0);
chosen = get(picker.viewList,'Value');
for view = 1:FO.nCh
    at = find(picker.order == FO.Chs(view),1);
    if isempty(at)
        continue
    end
    ink = [0.2 0.4 0.8];
    if view == chosen
        ink = [0.8 0.1 0.1];
    end
    for row = 1:3
        text = '';
        if row == 1
            text = sprintf('Spectrogram %d: ch %d',view,FO.Chs(view));
        end
        side = 'right'; %the label is written where there is room for it
        if at > numel(picker.order)/2
            side = 'left';
        end
        picker.marks(end+1) = xline(picker.axes(row),at,'-',text,'Color',ink,'LineWidth',1.5,'LabelOrientation','horizontal', ...
            'LabelHorizontalAlignment',side);
    end
end
setappdata(window,'picker',picker);
end


function index = pickerChannel(window)
% The place in the order of channels that the pointer is over; empty outside the plots
picker = getappdata(window,'picker');
c = get(window,'CurrentPoint');
index = [];
if c(1) < picker.place(1) || c(1) > picker.place(1)+picker.place(3) || c(2) < picker.place(2) || c(2) > picker.place(2)+picker.place(4)
    return
end
index = round(picker.xlim(1) + (c(1)-picker.place(1))/picker.place(3)*diff(picker.xlim));
index = min(max(index,1),numel(picker.order));
end


function pickerHover(window,~)
% The pointer moves over the overview of the channels: names the channel under it
picker = getappdata(window,'picker');
if isempty(picker)
    return
end
index = pickerChannel(window);
if isempty(index)
    set(picker.cursor,'Visible','off');
    return
end
set(picker.cursor,'Value',index,'Visible','on');
group = '';
if picker.group(index) > 0
    group = sprintf(' (electrode group %d)',picker.group(index));
end
set(picker.readout,'String',sprintf('Channel %d%s:   delta %.1f dB   theta %.1f dB   slope %.2f', ...
    picker.order(index),group,picker.values(1,index),picker.values(2,index),picker.values(3,index)));
end


function pickerClick(window,~)
% A click in the overview of the channels: shows the channel in the spectrogram
% that is chosen at the top
picker = getappdata(window,'picker');
index = pickerChannel(window);
if isempty(picker) || isempty(index)
    return
end
view = get(picker.viewList,'Value');
channel = picker.order(index);
set(picker.readout,'String',sprintf('Computing the spectrogram of channel %d...',channel));
set(window,'Pointer','watch');
drawnow
showChannel(picker.editor,view,channel);
if ~isgraphics(window)
    return
end
set(window,'Pointer','arrow');
FO = guidata(picker.editor);
if FO.Chs(view) == channel
    set(picker.readout,'String',sprintf('Spectrogram %d now shows channel %d.',view,channel));
else
    set(picker.readout,'String',sprintf('Channel %d could not be shown; spectrogram %d still shows channel %d.',channel,view,FO.Chs(view)));
end
pickerMarks(window);
end


function showChannel(fig,view,channel)
% Shows a channel in a spectrogram, as when typed into its box
FO = guidata(fig);
set(FO.channelBox{view},'String',int2str(channel));
changeChannel(FO.channelBox{view},view);
end


function FO = markTime(FO,time)
% Marks the active time in every panel. The bar under the plots says it.
set(FO.timeLines, 'Value', time);
FO.activeTime = time;
end


function DefKey(fig, e)
% Keys of the editor. The toolbar buttons come here too, with the key they
% stand for.
FO = guidata(fig);
key = e.Key;
modifiers = {};
try %#ok<TRYNC>  a struct from the toolbar has no Modifier
    modifiers = e.Modifier;
end
if any(ismember(modifiers,{'control','command','alt'}))
    return %shortcuts of the system, such as Cmd+S, are not for the editor
end

% An epoch was selected in the state bar: the next key gives it its state
if strcmp(FO.currAction,'ResetState')
    if any(strcmp(key,{'0','1','2','3','4','5'})) && ~isempty(FO.spanToReset)
        span = FO.spanToReset;
        FO = changeStates(FO,span(1),str2double(key)*ones(1,diff(span)+1));
    end
    FO.spanToReset = [];
    FO.currAction = 'Browse';
    markSelectedEpoch(FO); %it is no longer selected
    FO = setStatus(FO,'');
    FO = UpdateGUI(FO);
    guidata(fig,FO);
    return
end

switch key
    case 'uparrow'
        if strcmpi(FO.currAction, 'FreqResize')
            FO = ResizeFreqY(FO,1);
        else
            FO = shiftColorLimits(FO,-0.1);
        end
    case 'downarrow'
        if strcmpi(FO.currAction, 'FreqResize')
            FO = ResizeFreqY(FO,-1);
        else
            FO = shiftColorLimits(FO,0.1);
        end
    case 'rightarrow'
        if any(strcmp(modifiers,'shift')) %with Shift: one second
            FO = stepSecond(FO,1);
        else
            FO = moveView(FO,0.15);
        end
    case 'leftarrow'
        if any(strcmp(modifiers,'shift'))
            FO = stepSecond(FO,-1);
        else
            FO = moveView(FO,-0.15);
        end
    case 'stepright' %the buttons of the one second steps
        FO = stepSecond(FO,1);
    case 'stepleft'
        FO = stepSecond(FO,-1);
    case 'r'
        FO = setView(FO,FO.lims);
    case 'period'
        FO = gotoStateChange(FO,1);
    case 'comma'
        FO = gotoStateChange(FO,-1);
    case 'f'
        if strcmpi(FO.currAction, 'FreqResize')
            FO = leaveMode(FO);
        else
            FO.currAction = 'FreqResize';
        end
    case {'0','1','2','3','4','5'}
        FO.currentState = str2double(key);
        FO.currAction = 'Add';
        FO = setStatus(FO,'');
    case 'e'
        if strcmp(FO.currAction, 'AddEvent')
            FO = leaveMode(FO);
        elseif FO.eventNum > 0
            FO.currAction = 'AddEvent';
        else
            FO = setStatus(FO,'Choose an event number on the right first');
        end
    case 'd'
        if strcmp(FO.currAction, 'DeleteEvent')
            FO = leaveMode(FO);
        elseif ~isempty(FO.Events) && any(FO.Events(:, 1) == FO.eventNum)
            FO.currAction = 'DeleteEvent';
        else
            FO = setStatus(FO,'No events are shown to delete');
        end
    case {'c', 'escape'}
        FO.currAction = 'Browse';
        FO = removeStartLine(FO);
        FO = setStatus(FO,'');
    case 'a'
        FO = ViewAutoScoreThresholds(fig);
    case 'k'
        FO = openStateSpace(fig);
    case 'u'
        FO = undoChange(FO);
    case 'y'
        FO = redoChange(FO);
    case 's'
        guidata(fig,FO);
        saveStates;
        FO = guidata(fig);
    case 'l'
        guidata(fig,FO);
        LoadStates;
        FO = guidata(fig);
    case 'n'
        FO = gotoEvent(FO,1);
    case 'p'
        FO = gotoEvent(FO,-1);
    case 'hyphen'
        FO = stepEegWidth(FO,-1);
    case 'equal'
        FO = stepEegWidth(FO,1);
    case 'frequp' %toolbar
        FO = ResizeFreqY(FO,1);
    case 'freqdown' %toolbar
        FO = ResizeFreqY(FO,-1);
    case 'h'
        showHelp(FO);
    otherwise
        return
end

FO = UpdateGUI(FO);
guidata(fig, FO);
end


function FO = leaveMode(FO)
% Back from frequency scaling or an event mode: to adding a state
% when its first bound is set, otherwise to browsing
if isempty(FO.startLocation)
    FO.currAction = 'Browse';
else
    FO.currAction = 'Add';
end
end


function FO = setStatus(FO,text)
% A short message in the bar under the plots. It does not have to be answered.
FO.status = text;
showStatus(FO);
end


function showStatus(FO)
% Writes what the mouse does now in the strip above the plots, in the colour
% of the state that is being added, and the last message in the bar under them
ink = [0.25 0.25 0.25];
paper = get(FO.fig,'Color');
switch FO.currAction
    case 'Browse'
        text = 'Browse: click to go to a time, drag to move the view, scroll to zoom, double click for all';
    case 'Add'
        if FO.currentState == 0
            text = 'Remove states: drag over them, or click the two bounds';
            paper = [0.35 0.35 0.35]; ink = [1 1 1];
        else
            text = sprintf('Add state %d, %s: drag over it, or click its two bounds',FO.currentState,stateName(FO.currentState));
            paper = reshape(FO.colors.states{FO.currentState},1,3);
            ink = [1 1 1];
            if mean(paper) > 0.6
                ink = [0 0 0];
            end
        end
    case 'AddEvent'
        text = sprintf('Add event %d: click its time',FO.eventNum);
        paper = [1 0.92 0.55]; ink = [0 0 0];
    case 'DeleteEvent'
        text = sprintf('Delete event %d: click it',FO.eventNum);
        paper = [1 0.92 0.55]; ink = [0 0 0];
    case 'FreqResize'
        text = 'Frequencies: up and down arrow';
        paper = [1 0.92 0.55]; ink = [0 0 0];
    case 'ResetState'
        text = 'Epoch selected: choose its state (0-5)';
        paper = [0.8 0.15 0.15]; ink = [1 1 1];
    otherwise
        text = FO.currAction;
end
if isfield(FO,'modeDisp') && isgraphics(FO.modeDisp)
    set(FO.modeDisp, 'String', text, 'ForegroundColor', ink, 'BackgroundColor', paper);
end
message = '';
if isfield(FO,'status')
    message = FO.status;
end
if isfield(FO,'actionDisp') && isgraphics(FO.actionDisp)
    set(FO.actionDisp, 'String', message);
end
end


function FO = shiftColorLimits(FO,delta)
% Colour scale of every spectrogram
for i = 1:FO.nCh
    caxis(FO.sax{i}, caxis(FO.sax{i}) + delta);
end
end


function FO = setView(FO,xl)
% Shows the time from xl(1) to xl(2) in the spectrograms, the motion signal and
% the state bar. A view that would leave the recording is moved back into it
% and keeps its width.
width = min(diff(xl), diff(FO.lims));
if ~(width > 0) || any(isnan(xl))
    return
end
first = max(FO.lims(1), min(xl(1), FO.lims(2) - width));
xl = [first, first + width];
for i = 1:length(FO.sax)
    set(FO.sax{i}, 'XLim', xl);
end
set(FO.max, 'XLim', xl);
set(FO.lax, 'XLim', xl);
for i = 1:length(FO.traceAxes)
    set(FO.traceAxes{i}, 'XLim', xl);
end
if ~isempty(FO.traceAxes)
    scaleTraces(FO,true);
end
end


function FO = moveView(FO,fraction)
% Moves the view by a fraction of its width. The active time stays where it
% is: it changes only when a time is pointed at.
xl = get(FO.sax{1}, 'XLim');
FO = setView(FO,xl + fraction*diff(xl));
end


function FO = stepEegWidth(FO,direction)
% Widens (1) or narrows (-1) the time shown in the LFP panels
width = FO.eegDisplaySeconds;
if direction > 0
    steps = [0.25 0.5 1 2.5 5];
    step = steps(find(width >= [0 2 5 15 30],1,'last'));
    width = min(width + step, 60);
else
    steps = [0.25 0.5 1 2.5 5];
    step = steps(find(width > [0 2 5 15 30],1,'last'));
    width = max(width - step, 0.25);
end
FO.eegDisplaySeconds = width;
if FO.EegUpdateBoolean
    FO = updateEEG(FO,mean(get(FO.eax{1}, 'XLim')));
end
set(FO.eegDisplayWidthBox,'String',num2str(FO.eegDisplaySeconds));
end


function FO = updateEEG(FO,varargin)
% Draws the LFP around a time, which becomes the active time. Without a time:
% around the active time, or the middle of the view when there is none yet.
eeg = getappdata(FO.fig,'eeg');
eegX = (1:length(eeg{1}))/(FO.eegFS/FO.downsample);
if ~isempty(varargin)
    pos = varargin{1};
elseif isfield(FO,'activeTime') && ~isempty(FO.activeTime)
    pos = FO.activeTime;
else
    pos = mean(get(FO.sax{1}, 'XLim'));
end

low = pos - FO.eegDisplaySeconds/2;
high = pos + FO.eegDisplaySeconds/2;
if low < FO.lims(1)
    high = high + (FO.lims(1) - low);
    low = FO.lims(1);
elseif high > FO.lims(2)
    low = low + (FO.lims(2) - high);
    high = FO.lims(2);
end
lowMargin = low - 60;
highMargin = high + 60;

for i = 1:FO.nCh
    shown = eegX >= lowMargin & eegX <= highMargin;
    set(FO.Eplot{i}, 'XData', eegX(shown), 'YData', eeg{i}(shown));
    inView = eeg{i}(eegX >= low & eegX <= high);
    l1 = double([min(inView), max(inView)]);
    if numel(l1) == 2 && l1(2) > l1(1)
        set(FO.eax{i}, 'YLim', l1);
    end
    set(FO.eax{i}, 'XLim', [pos - FO.eegDisplaySeconds/2, pos + FO.eegDisplaySeconds/2]);
end

FO = markTime(FO,pos);

set(FO.eegDisplayWidthBox,'String',num2str(FO.eegDisplaySeconds));%update display
end


function region = pointerRegion(FO,c)
% What is under a point of the window: 'states' (the state bar, when epochs can
% be selected there), 'main' (spectrograms, motion, state bar), 'lfp' or ''
region = '';
if c(1) < FO.xplotLims(1) || c(1) > FO.xplotLims(2)
    return
end
bar = get(FO.lax,'Position');
selecting = get(FO.stateAxisActiveCheckbox,'Value') && any(strcmp(FO.currAction,{'Browse','FreqResize','ResetState'}));
if selecting && c(2) >= bar(2) && c(2) <= bar(2)+bar(4)
    region = 'states';
elseif any(c(2) >= FO.yplotLims(:, 1) & c(2) <= FO.yplotLims(:, 2))
    region = 'main';
elseif any(c(2) >= FO.yplotLFPLims(:, 1) & c(2) <= FO.yplotLFPLims(:, 2))
    region = 'lfp';
end
end


function MouseClick(obj, ~)
% The mouse button goes down in the plots. What it does is decided when it
% comes up: a click acts at the time under the pointer; a press that is moved
% drags the view, or paints a state while one is being added.
FO = guidata(obj);
if overDivider(obj) %the strip beside the controls: a drag there changes their width
    setappdata(obj,'press',struct('region','divider','moved',true,'paint',false));
    return
end
c = pointerInPlots(FO);
[kind,line] = thresholdUnderPointer(FO,c);
if kind > 0 %a threshold of the scoring: a drag moves it, and the states are scored again
    setappdata(obj,'press',struct('region','threshold','moved',true,'paint',false,'kind',kind,'line',line));
    return
end
press.region = pointerRegion(FO,c);
if isempty(press.region)
    return
end
% A double click while browsing shows the whole recording again, as in
% NeuroScope2. (While a state or an event is set, two quick clicks are two clicks.)
if strcmp(get(FO.fig,'SelectionType'),'open') && strcmp(press.region,'main') && strcmp(FO.currAction,'Browse')
    setappdata(FO.fig,'press',[]);
    FO = setView(FO,FO.lims);
    FO = setStatus(FO,'The whole recording is shown');
    FO = UpdateGUI(FO);
    guidata(FO.fig,FO);
    return
end
press.point = c;
press.button = get(FO.fig, 'SelectionType');
press.moved = false;
press.mainView = get(FO.sax{1}, 'XLim');
press.lfpView = get(FO.eax{1}, 'XLim');
press.time = timeUnderPointer(FO,press,c);
% While a state is added and no bound is set yet, a drag paints the state
press.paint = strcmp(FO.currAction,'Add') && isempty(FO.startLocation);
press.lines = gobjects(0);
setappdata(FO.fig,'press',press);
end


function time = timeUnderPointer(FO,press,c)
% The time at a place of the window, in the panel where the button went down
fraction = (c(1) - FO.xplotLims(1))./diff(FO.xplotLims);
if strcmp(press.region,'lfp')
    view = get(FO.eax{1}, 'XLim');
else
    view = get(FO.sax{1}, 'XLim');
end
time = view(1) + diff(view)*fraction;
end


function MouseMove(obj, ~)
% The pointer moves. With the button down this drags the view (or the LFP), or
% stretches the state that is being painted.
press = getappdata(obj,'press');
if isempty(press) %over the strip beside the controls the pointer shows that it can be dragged
    over = overDivider(obj);
    if over
        set(obj,'Pointer','left');
    else %over a threshold of the scoring it shows that too
        FO = guidata(obj);
        over = thresholdUnderPointer(FO,pointerInPlots(FO)) > 0;
        if over
            set(obj,'Pointer','top');
        elseif isequal(getappdata(obj,'overDivider'),true)
            actionPointer(FO);
        end
    end
    setappdata(obj,'overDivider',over);
    showPointer(obj);
    return
end
if strcmp(press.region,'divider')
    [~,x] = overDivider(obj);
    resizeSidebar(obj,x - 2);
    return
end
if strcmp(press.region,'threshold') %the line follows the pointer, within its panel
    FO = guidata(obj);
    c = pointerInPlots(FO);
    ax = ancestor(press.line,'axes');
    place = get(ax,'Position');
    range = get(ax,'YLim');
    value = range(1) + min(max((c(2) - place(2))/place(4),0),1)*diff(range);
    set(press.line,'Value',value);
    labels = {'Slow wave','Theta','EMG'};
    FO = setStatus(FO,sprintf('%s threshold %.3g: let go to score again',labels{press.kind},value));
    guidata(obj,FO);
    return
end
FO = guidata(obj);
c = pointerInPlots(FO);
plots = getpixelposition(FO.plotPanel);
if ~press.moved && abs(c(1) - press.point(1))*plots(3) < 4
    return %within a few pixels it is still a click
end
if ~press.moved
    press.moved = true;
    if press.paint
        panels = [{FO.lax}, FO.sax(:)', {FO.max}, FO.eax(:)'];
        for i = 1:numel(panels) %the two bounds of the state, in every panel
            press.lines(end+1) = xline(panels{i}, press.time, '-', 'Color', [0.9 0.3 0], 'LineWidth', 2, 'HitTest', 'off', 'Tag', 'stateBound');
            press.lines(end+1) = xline(panels{i}, press.time, '-', 'Color', [0.9 0.3 0], 'LineWidth', 2, 'HitTest', 'off', 'Tag', 'stateBound');
        end
    else
        set(FO.fig, 'Pointer', 'fleur');
    end
end
if press.paint
    set(press.lines(2:2:end), 'Value', timeUnderPointer(FO,press,c));
else
    moved = (press.point(1) - c(1))./diff(FO.xplotLims);
    if strcmp(press.region,'lfp')
        first = max(FO.lims(1), min(press.lfpView(1) + moved*diff(press.lfpView), FO.lims(2) - diff(press.lfpView)));
        for i = 1:FO.nCh
            set(FO.eax{i}, 'XLim', [first, first + diff(press.lfpView)]);
        end
    else
        setView(FO,press.mainView + moved*diff(press.mainView));
    end
end
setappdata(obj,'press',press);
end


function unMouseClick(obj, ~)
% The mouse button comes up: the end of a click, a drag or a painted state
press = getappdata(obj,'press');
if isempty(press)
    return
end
setappdata(obj,'press',[]);
FO = guidata(obj);
if strcmp(press.region,'divider')
    return
end
if strcmp(press.region,'threshold')
    FO = setThreshold(FO,press.kind,get(press.line,'Value'));
    FO = UpdateGUI(FO);
    guidata(obj,FO);
    return
end
c = pointerInPlots(FO);
if ~press.moved
    [FO,pointTo] = clickAction(FO,press);
elseif press.paint
    delete(press.lines(isgraphics(press.lines)));
    pointTo = timeUnderPointer(FO,press,c);
    f = sort([dsearchn(FO.to(:), press.time), dsearchn(FO.to(:), pointTo)]);
    FO = changeStates(FO,f(1),zeros(1, diff(f) + 1) + FO.currentState);
elseif strcmp(press.region,'lfp') %the LFP was dragged: the time in its middle is the active time now
    pointTo = mean(get(FO.eax{1}, 'XLim'));
    if pointTo < press.mainView(1) || pointTo > press.mainView(2) %the spectrograms follow where it leaves their view
        FO = setView(FO,pointTo + diff(press.mainView)*[-0.5 0.5]);
    end
else %the view was dragged: the active time stays where it is
    pointTo = [];
end
if ~isempty(pointTo)
    FO.clickPoint = pointTo;
    if FO.EegUpdateBoolean
        FO = updateEEG(FO,pointTo);
    end
end
FO = UpdateGUI(FO);
guidata(FO.fig, FO);
end


function [FO,pointTo] = clickAction(FO,press)
% A click: what it does depends on the panel and on the current action.
% pointTo is the time that becomes the active time; empty to leave that as it is.
pointTo = press.time;
mainView = press.mainView;
switch press.region
    case 'states' %selects the epoch under the pointer; the active time and the view stay
        FO = ChangeThisStateAssigmnent_Setup(FO,pointTo);
        pointTo = [];
    case 'main'
        switch FO.currAction
            case 'Add'
                FO = addStateLine(FO,pointTo);
            case 'AddEvent'
                FO = addEvent(FO,pointTo);
            case 'DeleteEvent'
                FO = deleteEvent(FO,pointTo,diff(mainView));
            otherwise %center the view on the click
                FO = setView(FO,pointTo + diff(mainView)*[-0.5 0.5]);
        end
    case 'lfp'
        switch FO.currAction
            case 'Add'
                FO = addStateLine(FO,pointTo);
                pointTo = mean(press.lfpView); %the LFP stays where it is, for the other bound
            case 'AddEvent'
                FO = addEvent(FO,pointTo);
                pointTo = mean(press.lfpView);
            case 'DeleteEvent'
                FO = deleteEvent(FO,pointTo,diff(press.lfpView));
                pointTo = mean(press.lfpView);
            otherwise %center the LFP and the view on the click
                FO = setView(FO,pointTo + diff(mainView)*[-0.5 0.5]);
        end
end
end


function showPointer(fig)
% Writes what is under the pointer in the bar under the plots: the time, in a
% spectrogram the frequency, and the state at that time
FO = guidata(fig);
if ~isfield(FO,'pointerDisp')
    return
end
text = '';
c = pointerInPlots(FO);
region = pointerRegion(FO,c);
if ~isempty(region)
    views = struct('region',region,'mainView',get(FO.sax{1},'XLim'),'lfpView',get(FO.eax{1},'XLim'));
    time = timeUnderPointer(FO,views,c);
    text = sprintf('%.1f s',time);
    for view = find(FO.viewShown(:)')
        place = get(FO.sax{view},'Position');
        if c(2) >= place(2) && c(2) <= place(2)+place(4)
            range = get(FO.sax{view},'YLim');
            text = sprintf('%s   %.1f Hz',text,range(1) + (c(2)-place(2))/place(4)*diff(range));
        end
    end
    [~,second] = min(abs(FO.to(:) - time));
    text = sprintf('%s   %s',text,stateName(FO.States(second)));
end
if ~strcmp(get(FO.pointerDisp,'String'),text)
    set(FO.pointerDisp,'String',text);
end
end


function MouseScroll(obj, src)
% The wheel zooms the view, with the time under the pointer staying where it
% is on the screen; over the LFP it changes the time shown there, and over the
% controls it scrolls them
FO = guidata(obj);
panels = getappdata(obj,'SleepScopePanels');
[~,x] = overDivider(obj);
if x <= panels.width %over the controls: scrolls them, when the window is too low for them
    scrollSidebar(obj,panels.scroll + 40*src.VerticalScrollCount);
    return
end
c = pointerInPlots(FO);
region = pointerRegion(FO,c);
switch region
    case {'main','states'}
        fraction = (c(1) - FO.xplotLims(1))./diff(FO.xplotLims);
        xl = get(FO.sax{1}, 'XLim');
        pointTo = xl(1) + diff(xl)*fraction;
        % As in CellExplorer and NeuroScope2: the time under the pointer stays
        % under it, and the view shrinks or grows around it by the same steps
        if src.VerticalScrollCount > 0
            factor = 1.3;
        else
            factor = 0.8;
        end
        width = factor*diff(xl);
        FO = setView(FO,pointTo - fraction*width + [0 width]); %the active time stays where it is
    case 'lfp'
        FO = stepEegWidth(FO,sign(src.VerticalScrollCount));
    otherwise
        return
end
FO = UpdateGUI(FO);
guidata(FO.fig, FO);
end


function FO = addStateLine(FO,location)
% First click of a new state: marks its first bound. Second click: the state.
if isempty(FO.startLine)
    panels = [{FO.lax}, FO.sax(:)', {FO.max}, FO.eax(:)'];
    for i = 1:numel(panels)
        FO.startLine{end + 1} = xline(panels{i}, location, '-', 'Color', [0.9 0.3 0], 'LineWidth', 2, 'HitTest', 'off', 'Tag', 'stateBound');
    end
    FO.startLocation = location;
else
    first = FO.startLocation;
    FO = removeStartLine(FO);
    f = sort([dsearchn(FO.to(:), first), dsearchn(FO.to(:), location)]);
    FO = changeStates(FO,f(1),zeros(1, diff(f) + 1) + FO.currentState);
    FO.currAction = 'Browse';
    FO = setStatus(FO,'');
end
end


function FO = removeStartLine(FO)
% Takes away the mark of the first bound of a state that is being added
for i = 1:length(FO.startLine)
    if isgraphics(FO.startLine{i})
        delete(FO.startLine{i});
    end
end
FO.startLine = {};
FO.startLocation = [];
end


function FO = changeStates(FO,first,newState)
% One edit: the states from bin 'first' on become newState. It can be undone;
% what was undone before can then no longer be redone.
last = first + numel(newState) - 1;
FO.stateHistory = FO.stateHistory(1:FO.stateHistoryNum);
FO.newStates = FO.newStates(1:FO.stateHistoryNum);
FO.stateHistory{end + 1} = struct('location',first,'state',FO.States(first:last));
FO.newStates{end + 1} = struct('location',first,'state',newState);
FO.stateHistoryNum = FO.stateHistoryNum + 1;
FO = showStates(FO,first,newState,true);
refreshStateSpace(FO);
end


function FO = replaceStates(FO,states,what,byHand)
% The states of the whole recording become these, as one change that can be
% undone. Only the seconds that change are painted anew (grey behind them when
% set by hand); the message says how many they are.
states = reshape(states,size(FO.States));
changed = find(states ~= FO.States);
FO.stateHistory = FO.stateHistory(1:FO.stateHistoryNum);
FO.newStates = FO.newStates(1:FO.stateHistoryNum);
FO.stateHistory{end + 1} = struct('location',1,'state',FO.States,'image',FO.SM);
FO.States(changed) = states(changed);
paper = ones(size(FO.SM,1),numel(changed),3);
if byHand
    paper = repmat(FO.colors.grey,[size(FO.SM,1),numel(changed),1]);
end
for state = 1:5
    these = find(states(changed) == state);
    paper(FO.rows{state},these,:) = repmat(FO.colors.states{state},[numel(FO.rows{state}),numel(these),1]);
end
FO.SM(:,changed,:) = paper;
FO.madeChanges = 1;
set(FO.ilab,'CData',FO.SM);
FO.newStates{end + 1} = struct('location',1,'state',FO.States,'image',FO.SM);
FO.stateHistoryNum = FO.stateHistoryNum + 1;
FO = setStatus(FO,sprintf('%s: %d s changed state (U undoes it)',what,numel(changed)));
refreshThresholdsWindow(FO);
refreshStateSpace(FO);
end


function FO = showStates(FO,first,newState,byHand)
% Sets the states from bin 'first' on: in the state vector and in the state
% bar. Bins set by hand get a grey background there.
loc = first:(first + numel(newState) - 1);
FO.States(loc) = newState;

colors = FO.colors;
rows = FO.rows;
newC = ones(size(FO.SM, 1), numel(newState), 3);
if byHand
    newC = repmat(colors.grey, [size(FO.SM, 1), numel(newState), 1]);
end
for i = 1:5
    f = find(newState == i);
    newC(rows{i}, f, :) = repmat(colors.states{i}, [length(rows{i}), length(f), 1]);
end
FO.SM(:, loc, :) = newC;
FO.madeChanges = 1;
set(FO.ilab, 'CData', FO.SM);
end


function FO = undoChange(FO)
if FO.stateHistoryNum >= 1
    entry = FO.stateHistory{FO.stateHistoryNum};
    FO.stateHistoryNum = FO.stateHistoryNum - 1;
    FO = showStates(FO,entry.location,entry.state,true);
    FO = historyOfScoring(FO,entry);
    FO = setStatus(FO,['History rewound to ', int2str(FO.stateHistoryNum), ' of ', int2str(length(FO.stateHistory))]);
else
    FO = setStatus(FO,'There are no changes to undo');
end
end


function FO = historyOfScoring(FO,entry)
% A step of the history that was a scoring: the state bar as it was, with
% what was set by hand, and the thresholds of that scoring
if isfield(entry,'image')
    FO.SM = entry.image;
    set(FO.ilab, 'CData', FO.SM);
end
if isfield(entry,'thresholds')
    FO = useThresholds(FO,entry.thresholds);
end
refreshThresholdsWindow(FO);
refreshStateSpace(FO);
end


function FO = redoChange(FO)
if length(FO.newStates) > FO.stateHistoryNum
    FO.stateHistoryNum = FO.stateHistoryNum + 1;
    entry = FO.newStates{FO.stateHistoryNum};
    FO = showStates(FO,entry.location,entry.state,true);
    FO = historyOfScoring(FO,entry);
    FO = setStatus(FO,['History moved forward to ', int2str(FO.stateHistoryNum), ' of ', int2str(length(FO.stateHistory))]);
else
    FO = setStatus(FO,'There are no changes to redo');
end
end


function changeEEGDisplaySeconds(obj,~)
FO = guidata(obj);
sec = str2double(get(FO.eegDisplayWidthBox,'String'));
if isnan(sec)
    sec = FO.eegDisplaySeconds; %not a number: as it was
end
sec = min(max(sec,0.25),60);
FO.eegDisplaySeconds = sec;
set(FO.eegDisplayWidthBox,'String',num2str(sec))
if FO.EegUpdateBoolean
    FO = updateEEG(FO);
end
FO = UpdateGUI(FO);
guidata(FO.fig, FO);
end


function cacheShownLfp(FO,shown,channels)
% Keeps the LFP as it is shown (at the rate of the screen) in
% basename.RawEEG.eegstates.mat, so that the next start need not read it from
% the LFP file, which takes long for a recording with many channels
RawEegData.data = cellfun(@int16,shown,'UniformOutput',false);
RawEegData.channels = channels(:)-1; %numbered from 0, as in the eegstates file
RawEegData.eegFS = FO.eegFS/FO.downsample;
try
    save(sessionFile(FO,'.RawEEG.eegstates.mat'), 'RawEegData');
catch
    warning('SleepScope:lfpCache','The LFP shown could not be kept in %s.RawEEG.eegstates.mat.',FO.baseName);
end
end


function ToggleUpdateEeg(obj,~)
% The LFP panels are there only while their box is checked: without them the
% other plots take their room
FO = guidata(obj);
FO.EegUpdateBoolean = logical(get(FO.updateEegOnClickCheckbox,'Value'));
FO = applyLayout(FO);
if FO.EegUpdateBoolean
    FO = updateEEG(FO);
else
    for i = 1:FO.nCh
        set(FO.Eplot{i}, 'XData', [], 'YData', []);
    end
end
FO = UpdateGUI(FO);
guidata(FO.fig, FO);
end


function saved = saveStates
% ?Give user question of whether to impose minimum MA onto
% SleepState.state.mat?

%get figure and figure data
obj = editorFigure;  FO = guidata(obj);
FO = guidata(obj(end));
baseName = FO.baseName;
basePath = FO.basePath;

%Load baseName.SleepState.states.mat
[SleepState,sleepstatefilename] = loadSleepState(FO);

%Check if the SleepState file is new, manually detected, or auto-detected
if isempty(SleepState)
    STATESFILETYPE = 'new';
    SleepState.detectorinfo.detectorname = 'SleepScope';
    SleepState.detectorinfo.detectiondate = char(datetime('now','Format','yyyy-MM-dd'));
    SleepState.idx.statenames = {'WAKE','','NREM','','REM'};
    SleepState.idx.timestamps = FO.to;
elseif isfield(FO,'AutoScore') && isfield(FO.AutoScore,'histsandthreshs')
    STATESFILETYPE = 'auto';
elseif isfield(SleepState,'detectorinfo')
        if isfield(SleepState.detectorinfo,'detectorname')
            switch SleepState.detectorinfo.detectorname
                case {'SleepScoreMaster','scoreSleepStates'}
                    STATESFILETYPE = 'auto';
                case {'TheStateEditor','SleepScope'}
                    STATESFILETYPE = 'manual';
                otherwise
                    STATESFILETYPE = 'unknown'; 
            end
        end
else
	STATESFILETYPE = 'unknown';   
end


%Put the new states in format for buzcode
%Make an buzcode-style idx structure
if ~isfield(SleepState,'idx') %a file with intervals only
    SleepState.idx = ce.sleep.intsToIdx(SleepState.ints,'statenames',{'WAKE','','NREM','','REM'});
end
if isfield(SleepState,'idx')
    idx.statenames = SleepState.idx.statenames;
else
    idx.statenames = {'WAKE','','NREM','','REM'}; %assume...
end
%Interpolate back to the scoring timestamps
idx.timestamps = SleepState.idx.timestamps;
%The spectrogram has no window for the last second of the recording, nor
%for a time before its first: these take the state next to them
idx.states = interp1(FO.to,FO.States,idx.timestamps,'nearest','extrap');


%Make a buzcode-style ints structure (should wrap this into IDXtoINT.mat)
%States 2 and 4 get a name when they are used (the pipeline scores 1, 3 and 5 only)
names = {'WAKE','DROWSY','NREM','MA','REM'}; %MA: microarousal
idx.statenames(end+1:5) = {''};
for state = 1:5
    if any(idx.states == state) && isempty(idx.statenames{state})
        idx.statenames{state} = names{state};
    end
end
[ints,idx] = ce.sleep.idxToInts(idx);


switch STATESFILETYPE
    case 'auto'
        %Save old Autoscoring in AutoScoreInts
        if ~isfield(SleepState,'AutoScoreInts') 
            if isfield(SleepState,'detectorinfo')
                if isfield(SleepState.detectorinfo,'detectorname')
                    if any(strcmp(SleepState.detectorinfo.detectorname,{'SleepScoreMaster','scoreSleepStates'}))
                        disp('Original state scoring from scoreSleepStates detected...')
                        disp('   saving old states as SleepState.AutoScoreInts')
                        SleepState.AutoScoreInts = SleepState.ints;
                    end
                end
            end
        end

        %Save histsandthreshs... different depending on whether AutoScore was
        %used or not
        HistAndThreshNew_Bool = 0;
        if isfield(FO,'AutoScore') %If autoscoring was updated (new thresholds)
            if isfield(FO.AutoScore,'histsandthreshs')
                HistAndThreshNew_Bool = 1;
            end
        end
        if HistAndThreshNew_Bool
            histsandthreshs = FO.AutoScore.histsandthreshs;
        else
            try %If autoscoring wasn't updated but histsandthreshs exist
                histsandthreshs = SleepState.detectorinfo.detectionparms.SleepScoreMetrics.histsandthreshs;
            catch
                answer = questdlg({'We usually save histograms and thresholds for sleep autoscoring, but they are not here... Regenerate them?'});
                switch answer
                    case 'Yes'
                        histsandthreshs = SSHistogramsAndThresholds_In(FO);
                end
            end
        end
        if exist('histsandthreshs','var')
            metrics = SleepState.detectorinfo.detectionparms.SleepScoreMetrics;
            if isfield(metrics,'histsandthreshs') && ~isfield(metrics,'histsandthreshs_orig')
                metrics.histsandthreshs_orig = metrics.histsandthreshs; %the thresholds of the automatic scoring stay known
            end
            metrics.histsandthreshs = histsandthreshs;
            SleepState.detectorinfo.detectionparms.SleepScoreMetrics = metrics;
        end
end

%Write the new ints/idx
SleepState.ints = ints;
SleepState.idx = idx;
SleepState = ce.sleep.addEpisodes(SleepState);
SleepState.detectorinfo.LastManualUpdate = char(datetime('now','Format','yyyy-MM-dd'));
%Events marked in the editor: one row each, number and time (s)
if ~isempty(FO.Events)
    SleepState.events = FO.Events;
elseif isfield(SleepState,'events')
    SleepState = rmfield(SleepState,'events');
end

%Save the results!
save(sleepstatefilename,'SleepState')


%The summary figures are made when the window is closed: they take a few seconds
FO.figuresPending = true;

%If autoscored, calculate and save new StateEpisodes
ce.sleep.updateEpisodesFile(SleepState,FO.session);



FO.madeChanges = 0;
FO = setStatus(FO,['Saved to ', baseName, '.SleepState.states.mat at ', char(datetime('now','Format','HH:mm'))]);
guidata(FO.fig, FO);
saved = 1;

end


function LoadStates(filepath)
% Loads states from another file, in place of those shown: a states file of a
% session (name.SleepState.states.mat), or a .mat file with the variables
% states (one number per second of the spectrogram) and/or events (one row
% each: number and time).
obj = editorFigure;  FO = guidata(obj);
if exist('filepath','var')
    file = filepath;
else
    [name, path] = uigetfile('*.mat', 'Choose a file with states: they replace the states shown');
    if isequal(name,0)
        return;
    end
    file = fullfile(path,name);
end

newStates = [];
newEvents = [];
if endsWith(file,'.states.mat')
    newStates = statesFromFile(FO,FO.to,file);
    newEvents = eventsFromFile(FO,file);
else
    stored = load(file);
    if isfield(stored,'States')
        newStates = stored.States;
    elseif isfield(stored,'states')
        newStates = stored.states;
    end
    if isfield(stored,'events')
        newEvents = stored.events;
    end
    problem = '';
    if isempty(newStates) && isempty(newEvents)
        problem = 'That file has no variable states or events';
    elseif ~isempty(newStates) && (~isvector(newStates) || numel(newStates) ~= numel(FO.States))
        problem = sprintf('Not loaded: states must be a vector of %d numbers, one per second',numel(FO.States));
    elseif ~isempty(newEvents) && size(newEvents, 2) ~= 2
        problem = 'Not loaded: events must have two columns, number and time';
    end
    if ~isempty(problem)
        setStatus(FO,problem);
        return
    end
end

if ~isempty(newEvents)
    FO.Events = newEvents;
    FO = updateEventLines(FO);
end
if ~isempty(newStates)
    FO = showStates(FO,1,reshape(newStates,size(FO.States)),false);
    %What could be undone belonged to the states that were replaced
    FO.stateHistory = {};
    FO.newStates = {};
    FO.stateHistoryNum = 0;
end
FO.madeChanges = 1;
[~,name,extension] = fileparts(file);
FO = setStatus(FO,['Loaded ', name, extension]);
FO = UpdateGUI(FO);
guidata(FO.fig, FO);
end


function events = eventsFromFile(FO,filename)
% Events saved with the states: one row each, number and time (s)
if nargin < 2
    SleepState = loadSleepState(FO);
else
    SleepState = loadSleepState(FO,filename);
end
events = zeros(0,2);
if isstruct(SleepState) && isfield(SleepState,'events') && size(SleepState.events,2) == 2
    events = SleepState.events;
end
end


function out = convWithIn(sp, win1)
% Smooths each column of sp with the window win1, keeping its length (as
% convtrimIn does for one column)
win1 = win1(:);
full = conv2(sp, win1);
front = floor(length(win1)/2);
if mod(length(win1),2) ~= 0
    back = floor(length(win1)/2);
else
    back = floor(length(win1)/2)-1;
end
out = full(front+1:end-back, :)/sum(win1);
end


function actionPointer(FO)
% The pointer that goes with the current action
switch FO.currAction
    case {'Browse','FreqResize'}
        set(FO.fig,'Pointer','hand');
    case 'AddEvent'
        set(FO.fig,'Pointer','crosshair');
    case 'DeleteEvent'
        skullCursor(FO.fig);
    otherwise
        set(FO.fig,'Pointer','arrow');
end
end


function [over,x] = overDivider(fig)
% Whether the pointer is on the strip between the controls and the plots, and
% how far the pointer is from the left of the window (pixels)
panels = getappdata(fig,'SleepScopePanels');
window = getpixelposition(fig);
point = get(fig,'CurrentPoint'); %the window has normalized units
x = point(1)*window(3);
over = x > panels.width - 1 && x <= panels.width + panels.dividerWidth + 1;
end


function resizeSidebar(fig,width)
% The panel of controls gets a width (pixels), within what leaves both it and
% the plots usable
panels = getappdata(fig,'SleepScopePanels');
window = getpixelposition(fig);
panels.width = round(min(max(width,150),max(window(3)-300,150)));
setappdata(fig,'SleepScopePanels',panels);
placePanels(fig);
end


function FO = UpdateGUI(FO)
% Shows the current action, the pointer that goes with it, and where the last
% click was
if ~exist('FO','var')
    obj = editorFigure;  FO = guidata(obj);
end
actionPointer(FO);
showStatus(FO);
updateControls(FO);
title = ['States: ', FO.baseName];
if FO.madeChanges ~= 0 %changes that are not saved
    title = [title, ' *'];
end
if ~strcmp(get(FO.fig,'Name'),title)
    set(FO.fig,'Name',title);
end
if ~FO.EegUpdateBoolean && ~isempty(FO.clickPoint) %without the LFP the marker follows the clicks
    FO = markTime(FO,FO.clickPoint);
end
if isfield(FO,'activeTime')
    set(FO.timeDisp, 'String', clockText(FO.activeTime));
    set(FO.gotosecondbox, 'String', num2str(FO.activeTime,7));
end
% The scrollbar: where the view starts, of where it can start
view = get(FO.sax{1}, 'XLim');
room = diff(FO.lims) - diff(view);
if room > 1e-6
    set(FO.viewSlider, 'Enable', 'on', 'Min', FO.lims(1), 'Max', FO.lims(1)+room, ...
        'Value', min(max(view(1),FO.lims(1)),FO.lims(1)+room), ...
        'SliderStep', min([0.15 0.9]*diff(view)/room,1));
else %the whole recording is shown
    set(FO.viewSlider, 'Enable', 'off', 'Min', 0, 'Max', 1, 'Value', 0);
end
set(FO.eegWidthDisp, 'String', [num2str(FO.eegDisplaySeconds), ' sec']);
set(FO.xlimbox, 'String', int2str(round(diff(get(FO.sax{1}, 'XLim')))));
drawnow
end


function FO = ResizeFreqY(FO,direction)
% Shows 10 Hz more (1) or less (-1) of the spectrograms
spec = getappdata(FO.fig,'spec');
m = FO.maxFreq + 10*direction;
if m >= 10 && m <= max(FO.fo)
    FO.maxFreq = m;
    for i = 1:FO.nCh
        set(FO.iSpec{i}, 'CData', spec{i}(:, FO.fo <= m)', 'YData', FO.fo(FO.fo <= m));
        set(FO.sax{i}, 'Ylim', [min(FO.fo), m]);
    end
end
end


function CloseDialog(e, ~)
% Closing the window: asks about changes that are not saved
FO = guidata(e);
if isempty(FO)
    delete(e);
    return;
end
if FO.madeChanges ~= 0
    choice = questdlg('Save the changes before closing?','SleepScope');
    switch choice
        case 'Yes'
            saved = saveStates;
            if saved ~= 1
                return;
            end
            FO = guidata(e);
        case 'No'
        otherwise %Cancel, or the question was closed
            return;
    end
end
if isfield(FO,'figuresPending') && FO.figuresPending
    % States were saved: the summary figures of the session are made anew
    try %#ok<TRYNC>  a scoring by hand has no thresholds to draw
        ce.sleep.summaryFigures(loadSleepState(FO),FO.session);
    end
end
storeView(FO); %for the next time the session is opened
if isfield(FO,'stateSpaceFig') && isgraphics(FO.stateSpaceFig) %the windows that belong to this one
    delete(FO.stateSpaceFig);
end
if isfield(FO,'AutoClusterFig') && isfield(FO.AutoClusterFig,'fig') && isgraphics(FO.AutoClusterFig.fig)
    delete(FO.AutoClusterFig.fig);
end
delete(findall(groot,'Type','figure','Tag','SleepScopeHelp'));
delete(e);
end


function changeColormap(list)
% 'Colours': the colour map of the spectrograms
FO = guidata(list);
maps = get(list,'String');
for view = 1:FO.nCh
    colormap(FO.sax{view},maps{get(list,'Value')});
end
end


function ChangeSmoothingWindow(e, src)
FO = guidata(e);
spec = getappdata(FO.fig,'spec');
unsmoothedSpec = getappdata(FO.fig,'unsmoothedSpec');

val = get(FO.hanningWDisp, 'Value');

Woptions = FO.Woptions;
newW = Woptions(val);
if FO.hanningW == newW
    return;
else
    FO.hanningW = newW;
    if newW == 0
        for i = 1:FO.nCh
            spec{i} = log10(unsmoothedSpec{i});
        end
    else
        for i = 1:FO.nCh
            spec{i} = log10(convWithIn(unsmoothedSpec{i}, hanning(FO.hanningW)));
        end
    end
    for i = 1:FO.nCh
        set(FO.iSpec{i}, 'CData', spec{i}(:, FO.fo <= FO.maxFreq)');
    end
end

setappdata(FO.fig,'spec',spec)
if any(strcmp(FO.tracesShown,'Theta/delta ratio'))
    FO = drawTraces(FO); %smoothed as the spectrograms are
end
guidata(FO.fig, FO); 
end

function OverlayDisplay(e, src)
FO = guidata(e);
unsmoothedSpec = getappdata(FO.fig,'unsmoothedSpec');

switch get(FO.overlayDisp, 'Value')
    case 1  %none
        if isempty(FO.overlayLines)
            return;
        else
            for i = 1:length(FO.overlayLines)
                delete(FO.overlayLines{i})
            end
            FO.overlayLines = {};
        end
    case 2  %Theta ratio
        if ~isempty(FO.overlayLines)
            for i = 1:length(FO.overlayLines)
                delete(FO.overlayLines{i})
            end
            FO.overlayLines = {};
        end
        
        maxF = FO.maxFreq;
        fo = FO.fo;
        for i = 1:length(FO.sax)
            m = mean(unsmoothedSpec{i}(:, fo >= 5 & fo <= 10), 2)./mean(unsmoothedSpec{i}(:, fo >= 0.5 & fo <= 4), 2);
            if FO.hanningW > 0
                m = convtrimIn(m, hanning(FO.hanningW));
            end
            m = m - prctile(m, 1);
            m = m./prctile(m, 99);
            range = maxF*(1/2);
            base = maxF*(1/2);
            m  = m*range;
            m = m + base;
            FO.overlayLines{i} = line(FO.binCenters, m, 'Parent', FO.sax{i}, 'Color', 'w', 'LineWidth', 2.5, 'HitTest', 'off');
        end
    case 3  %From SleepScoreMaster
        SleepState = loadSleepState(FO);
        
        maxF = FO.maxFreq;
        
        if isempty(SleepState) || ~isfield(SleepState,'detectorinfo') || ~isfield(SleepState.detectorinfo,'detectionparms') ...
                || ~isfield(SleepState.detectorinfo.detectionparms,'SleepScoreMetrics') || isempty(SleepState.detectorinfo.detectionparms.SleepScoreMetrics)
            disp('No SleepScoreMetrics to Overlay')
        else
            for i = 1:length(FO.overlayLines)
                delete(FO.overlayLines{i})
            end
            FO.overlayLines = {};broadbandSlowWave = SleepState.detectorinfo.detectionparms.SleepScoreMetrics.broadbandSlowWave;
            thratio = SleepState.detectorinfo.detectionparms.SleepScoreMetrics.thratio;
            over_timestamps = SleepState.detectorinfo.detectionparms.SleepScoreMetrics.t_clus;
            chans = FO.Chs;

            overlaychoicefig = figure('closerequestfcn',@OverlaySleepStateSelectCallback);
            setappdata(overlaychoicefig,'SleepScopeEditor',FO.fig);
            for cidx = 1:length(chans)
                   bg(cidx) = uibuttongroup(overlaychoicefig,...
                      'Position',[(cidx-1)/length(chans) 0 0.9/length(chans) 1],...
                      'Title',['Overlay for Ch' num2str(chans(cidx))]);

                    % Create radio buttons in the button group.
                    r1(cidx) = uicontrol(bg(cidx),'Style','radiobutton',...
                          'String','Broaband SlowWave Power',...
                          'Units','Normalized',....
                          'Position',[.05 .55 1 .1]);
                    r2(cidx) = uicontrol(bg(cidx),'Style','radiobutton',...
                          'String','Theta Ratio 5-10Hz/2-20Hz',...
                          'Units','Normalized',....
                          'Position',[.05 .1 1 .08]);

                    if chans(cidx) == SleepState.detectorinfo.detectionparms.SleepScoreMetrics.SWchanID+1 %SWchanID is numbered from 0
                        r1(cidx).Value = true;
                        r2(cidx).Value = false;
                    end
                    if chans(cidx) == SleepState.detectorinfo.detectionparms.SleepScoreMetrics.THchanID+1
                        r1(cidx).Value = false;
                        r2(cidx).Value = true;
                    end

            end            
            closebutt = uicontrol('style','pushbutton','units','normalized',... %lol butt. - Good Dan  - :D 
                'position',[.91 .05 .08 .1],'String','Finish',...
                'callback',@OverlaySleepStateSelectCallback);
            localguidata = struct('overlaychoicefig',overlaychoicefig,'bg',bg,'r1',r1,'r2',r2,'closebutt',closebutt);
            guidata(overlaychoicefig,localguidata)
            waitfor(overlaychoicefig)

            choices = get(FO.fig,'userdata');
            for cidx = 1:length(choices)%for each channel/choice (should be same)
                switch choices(cidx)
                    case 1
                        t = broadbandSlowWave;
                    case 2
                        t = thratio;
                end

                t = t';
                t = t - prctile(t, 1);
                t = t./prctile(t, 99);
                range = maxF*(1/2);
                base = maxF*(1/2);
                t  = t*range;
                t = t + base;

                FO.overlayLines{cidx} = line(over_timestamps, t, 'Parent', FO.sax{cidx}, 'Color', 'w', 'LineWidth', 2.5, 'HitTest', 'off');
            end
        end                        
  
        
    case 4  %From File
        helpdlg({['load a .mat with a single variable with n columns of time bins'],...
            ['(n = ', int2str(length(FO.to)),') and up to ', int2str(FO.nCh), ' rows. Successive rows of the'],...
            ['input will be displayed overlayed on on successive'],...
            ['spectrogram channels']});
        
        [name, path] = uigetfile('*mat', 'Choose overlay data to load:');
        
        maxF = FO.maxFreq;
        

        if name == 0
            guidata(FO.fig, FO); 
            set(FO.overlayDisp, 'Value', 1);
        else

            input1 = load([path, name]);

            if isstruct(input1) && ~isfield(input1,'timestamps')
                t = fieldnames(input1);
                input1 = input1.(t{1});
            end
            
            %Buzcode structure with timestamps and data - still needs
            %work....
            if isfield(input1,'timestamps')
                maxF = FO.maxFreq;
                
                [ m ] = ce.sleep.normToRange(input1.data,[0.5*maxF maxF]);
                for i = 1:length(FO.overlayLines)
                    delete(FO.overlayLines{i})
                end
                FO.overlayLines = {};
                FO.overlayLines{1} = line(input1.timestamps, m, 'Parent', FO.sax{1}, 'Color', 'w', 'LineWidth', 2.5, 'HitTest', 'off');
            else


                if size(input1, 2) ~= length(FO.to)
                    b = msgbox('Error: number of columns in input does not match the number of bins');
                    uiwait(b);

                    set(FO.overlayDisp, 'Value', 1);
                    guidata(FO.fig, FO); 
                    return;
                end

                if ~isempty(FO.overlayLines)
                    for i = 1:length(FO.overlayLines)
                        delete(FO.overlayLines{i})
                    end
                    FO.overlayLines = {};
                end

                m1 = min([FO.nCh; size(input1, 1)]);
                maxF = FO.maxFreq;
                for i = 1:m1
                    m = input1(i, :);
                    m = m - prctile(m, 1);
                    m = m./prctile(m, 99);
                    range = maxF*(1/2);
                    base = maxF*(1/2);
                    m  = m*range;
                    m = m + base;
                    FO.overlayLines{i} = line(FO.binCenters, m, 'Parent', FO.sax{i}, 'Color', 'w', 'LineWidth', 2.5, 'HitTest', 'off');
                end
            
            end
        end
                
end

guidata(FO.fig, FO); 
FO = UpdateGUI(FO);

end

function OverlaySleepStateSelectCallback(obj,ev)
f = ancestor(obj,'figure');
lgd = guidata(f);

for idx = 1:length(lgd.r1) %only BBSlowWave and ThetaRatio
    if lgd.r1(idx).Value
        out(idx) = 1;%if value1 is 1, save out as 1
    else
        out(idx) = 2;%else save as 2
    end
end
TSEFig = editorFigure;  
set(TSEFig,'userdata',out)
delete(f)

end


function [c] = convtrimIn(a,b)
% CONVTRIM trimmed convolution
% c = convtrim(a,b) convolves vectors A and B. The resulting
% vector is length LENGTH(a)
%
% this function is a wrapper for conv - the only difference is the trimming

if (length(a) <= length(b))
    error('convtrim: the length of vector a must be larger than vector b');
end

tempC = conv(a,b);
FrontTrim = floor(length(b)/2);

if (mod(length(b),2) ~= 0)
    BackTrim = floor(length(b)/2);
else
    BackTrim = floor(length(b)/2)-1;
end

c = tempC(FrontTrim+1:end-BackTrim);



end

function changeXlim(obj,~)
% 'Window Length (sec)': the width of the view, around its middle
FO = guidata(obj);
oldx = get(FO.sax{1}, 'XLim');
n2 = round(str2double(get(FO.xlimbox, 'String')));
if n2 > 0 && n2 <= diff(FO.lims)
    FO = setView(FO,mean(oldx) + n2*[-0.5 0.5]); %the active time stays where it is
end
FO = UpdateGUI(FO); %shows the width that is in effect
guidata(FO.fig, FO);
end


function FO = stepSecond(FO,direction)
% Moves the active time, and the LFP with it, one second later (1) or earlier
% (-1). The view of the spectrograms follows where the time would leave it.
view = get(FO.sax{1}, 'XLim');
time = mean(view);
if isfield(FO,'activeTime') && ~isempty(FO.activeTime)
    time = FO.activeTime;
end
target = min(max(time + direction,FO.lims(1)),FO.lims(2));
if target < view(1) || target > view(2)
    FO = setView(FO,target + diff(view)*[-0.5 0.5]);
end
FO.clickPoint = target;
if FO.EegUpdateBoolean
    FO = updateEEG(FO,target);
else
    FO = markTime(FO,target);
end
end


function FO = gotoStateChange(FO,direction)
% Centers the view on the next (1) or the previous (-1) time where the state
% changes, seen from the active time
times = FO.to(:);
changes = find(diff(FO.States(:)) ~= 0); %between two seconds
changes = (times(changes) + times(changes+1))/2;
from = mean(get(FO.sax{1}, 'XLim'));
if isfield(FO,'activeTime') && ~isempty(FO.activeTime)
    from = FO.activeTime;
end
if direction > 0
    target = changes(find(changes > from + 1e-6,1));
else
    target = changes(find(changes < from - 1e-6,1,'last'));
end
if isempty(target)
    words = {'before','after'};
    FO = setStatus(FO,sprintf('No change of state %s this time',words{(direction > 0) + 1}));
    return
end
FO = setView(FO,target + diff(get(FO.sax{1}, 'XLim'))*[-0.5 0.5]);
FO.clickPoint = target;
if FO.EegUpdateBoolean
    FO = updateEEG(FO,target);
else
    FO = markTime(FO,target);
end
states = [FO.States(find(times < target,1,'last')), FO.States(find(times > target,1))];
FO = setStatus(FO,sprintf('%s to %s at %s',stateName(states(1)),stateName(states(2)),clockText(target)));
end


function name = stateName(state)
% The name of a state of the editor (0: no state)
names = {'No state','Wake','Drowsy','NREM','MA','REM'};
name = names{min(max(round(state),0),5)+1};
end


function goToSecond(obj,~)
% 'Go To Second': centers the view on a time
FO = guidata(obj);
gotopoint = str2double(get(FO.gotosecondbox, 'String'));
if isnan(gotopoint)
    UpdateGUI(FO); %what is not a time: the time that is active is written again
    return
end
gotopoint = min(max(gotopoint,FO.lims(1)),FO.lims(2));
FO = setView(FO,gotopoint + diff(get(FO.sax{1}, 'XLim'))*[-0.5 0.5]);
FO.clickPoint = gotopoint;
if FO.EegUpdateBoolean
    FO = updateEEG(FO,gotopoint);
end
FO = UpdateGUI(FO);
guidata(FO.fig, FO);
end


function rightScreenOver(obj,~)
% '>': nearly a screen later
FO = guidata(obj);
FO = moveView(FO,0.9);
FO = UpdateGUI(FO);
guidata(FO.fig, FO);
end


function leftScreenOver(obj,~)
% '<': nearly a screen earlier
FO = guidata(obj);
FO = moveView(FO,-0.9);
FO = UpdateGUI(FO);
guidata(FO.fig, FO);
end


function FO = ChangeThisStateAssigmnent_Setup(FO,pointTo)
% A click in the state bar selects the epoch under it: the stretch of seconds
% with the same state. The next key (0-5) gives it its state.
states = FO.States(:)';
index = dsearchn(FO.to(:), pointTo);
first = index;
while first > 1 && states(first-1) == states(index)
    first = first - 1;
end
last = index;
while last < numel(states) && states(last+1) == states(index)
    last = last + 1;
end
FO.spanToReset = [first last];
FO.currAction = 'ResetState';
span = min(max([FO.to(first)-FO.binWidth/2, FO.to(last)+FO.binWidth/2],FO.lims(1)),FO.lims(2)); %a state is centred on its second
markSelectedEpoch(FO,span);
FO = setStatus(FO,sprintf('Epoch from %g to %g s selected',span(1),span(2)));
end


function markSelectedEpoch(FO,bounds)
% Shows which epoch is selected in the state bar: a line at each of its two
% bounds in every panel of the recording, and a band over it in the state bar.
% Without bounds the marks are taken away.
delete(findall(FO.fig,'Tag','selectedEpoch'));
if nargin < 2 || isempty(bounds)
    return
end
ink = [0.8 0.15 0.15];
panels = [{FO.lax}, FO.sax(:)', {FO.max}, FO.traceAxes(:)'];
for i = 1:numel(panels)
    for bound = bounds(:)'
        xline(panels{i},bound,'-','Color',ink,'LineWidth',2,'HitTest','off','Tag','selectedEpoch');
    end
end
height = get(FO.lax,'YLim');
patch(FO.lax,bounds([1 2 2 1]),height([1 1 2 2]),ink,'FaceAlpha',0.18,'EdgeColor','none','HitTest','off','Tag','selectedEpoch');
end


function EventNumber(obj,~)
% 'Event #': the kind of event that is shown, added and deleted
FO = guidata(obj);
FO.eventNum = get(FO.eventDisp, 'Value') - 1; %0: none
FO = updateEventLines(FO);
if FO.eventNum == 0 && any(strcmp(FO.currAction, {'AddEvent','DeleteEvent'}))
    FO = leaveMode(FO);
end
FO = UpdateGUI(FO);
guidata(FO.fig, FO);
end


function times = shownEvents(FO)
% Times of the events of the kind that is selected
if isempty(FO.Events) || FO.eventNum == 0
    times = zeros(0,1);
else
    times = FO.Events(FO.Events(:, 1) == FO.eventNum, 2);
end
end


function FO = addEvent(FO,location)
FO.Events = [FO.Events; FO.eventNum, location];
FO.madeChanges = 1;
FO = updateEventLines(FO);
FO = leaveMode(FO);
end


function FO = deleteEvent(FO,location,width)
% Deletes the shown event nearest to a click, if it is within 1 % of the width
% of the panel that was clicked
rows = find(FO.Events(:, 1) == FO.eventNum);
if isempty(rows)
    return
end
[distance,nearest] = min(abs(FO.Events(rows, 2) - location));
if distance/width < 0.01
    FO.Events(rows(nearest), :) = [];
    FO.madeChanges = 1;
    FO = updateEventLines(FO);
    FO = leaveMode(FO);
end
end


function FO = updateEventLines(FO,~)
% Draws the events of the selected kind in every panel, and their counts in
% the 'Event #' list
for i = 1:length(FO.CurrEventLines)
    if isgraphics(FO.CurrEventLines{i})
        delete(FO.CurrEventLines{i});
    end
end
FO.CurrEventLines = {};
times = shownEvents(FO);
panels = [FO.sax(:)', {FO.max}, FO.eax(:)'];
for i = 1:numel(panels)
    for k = 1:numel(times)
        FO.CurrEventLines{end + 1} = xline(panels{i}, times(k), ':m', 'LineWidth', 2, 'HitTest', 'off', 'Tag', 'event');
    end
end

entries = {'none'};
for i = 1:10
    if isempty(FO.Events)
        count = 0;
    else
        count = sum(FO.Events(:, 1) == i);
    end
    entries{end + 1} = sprintf('%d (%d events)',i,count); %#ok<AGROW>
end
set(FO.eventDisp, 'String', entries, 'Value', FO.eventNum + 1);
end


function FO = gotoEvent(FO,direction)
% Centers the view on the next (1) or the previous (-1) event: of the events of
% the session that are 'Active' in their table, otherwise of those marked here
if ~isempty(FO.activeEvents)
    trace = cachedTrace(FO,FO.activeEvents);
    times = sort(trace.marks(:));
else
    times = sort(shownEvents(FO));
end
if isempty(times)
    FO = setStatus(FO,'No events of the selected kind');
    return
end
view = get(FO.sax{1}, 'XLim');
middle = mean(view);
tolerance = diff(view)*1e-6;
if direction > 0
    target = times(find(times > middle + tolerance, 1, 'first'));
else
    target = times(find(times < middle - tolerance, 1, 'last'));
end
if isempty(target)
    FO = setStatus(FO,'No further events in that direction');
    return
end
FO = setView(FO,target + diff(view)*[-0.5 0.5]);
FO.clickPoint = target;
if FO.EegUpdateBoolean
    FO = updateEEG(FO,target);
end
FO = setStatus(FO,sprintf('Event at %g s',target));
end


function skullCursor(fig)
skull = [NaN   NaN   NaN     2     1     1     1     1     1     1     1     2   NaN   NaN   NaN   NaN
    NaN     2     1     1     1     1   NaN     1     1     1     1     1     1     2   NaN   NaN
    2     1     1     1     1   NaN   NaN   NaN     1     1     1     1     1     1     2   NaN
    2     1     1     1     1     1   NaN     1     1     1     1     1     1     1     2   NaN
    2     1     1     1     1     1     1     1     1     1     1     1     1     1     2   NaN
    2     1     1     2     2     2     1     1     1     2     2     2     1     1     2   NaN
    2     1     1     2     2     2     1     1     1     2     2     2     1     1     2   NaN
    2     1     1     1     2     1     1     1     1     1     2     1     1     1     2   NaN
    NaN     2     1     1     1     1     1     2     1     1     1     1     1     2   NaN   NaN
    NaN     2     1     1     1     1     2     2     2     1     1     1     1     2   NaN   NaN
    NaN   NaN     2     1     1     1     1     1     1     1     1     1     2   NaN   NaN   NaN
    NaN   NaN     2     1     2     1     1     1     1     1     2     1     2   NaN   NaN   NaN
    NaN   NaN     2     1     1     2     1     1     1     2     1     1     2   NaN   NaN   NaN
    NaN   NaN   NaN     2     1     1     2     2     2     1     1     2   NaN   NaN   NaN   NaN
    NaN   NaN   NaN   NaN     2     1     1     1     1     1     2   NaN   NaN   NaN   NaN   NaN
    NaN   NaN   NaN   NaN   NaN     2     1     1     1     2   NaN   NaN   NaN   NaN   NaN   NaN];
set(fig, 'PointerShapeCData', skull );
set(fig, 'Pointer', 'custom');
end


function FO = ViewAutoScoreThresholds(obj,~)
% The window of the thresholds: histograms of the three signals of the scoring
% with their thresholds, and the two planes in which the states are told apart.
% A threshold is moved by dragging its line, by a click in its histogram, or by
% typing it; the states are then scored again at once, which U in the main
% window undoes. The same thresholds are the dashed lines of the traces of the
% scoring in the main window, where they can be dragged as well.
FO = guidata(obj);
if isfield(FO,'AutoClusterFig') && isgraphics(FO.AutoClusterFig.fig)
    figure(FO.AutoClusterFig.fig); %already open
    return
end

% Without signals of a scoring there is nothing to set thresholds for
if isempty(FO.scoring)
    answer = questdlg({'The states of this session were not scored by scoreSleepStates: there are no thresholds to set.', ...
        'Score the session now? This replaces the states of the file.'},'SleepScope','Yes','No','No');
    if ~strcmp(answer,'Yes')
        return
    end
    FO = setStatus(FO,'Scoring the session...');
    drawnow
    scoreSleepStates(FO.session,'ignoreManual',true);
    [states,SleepState] = statesFromFile(FO,FO.to);
    FO.scoring = scoringSignals(SleepState);
    FO = showStates(FO,1,reshape(states,size(FO.States)),false); %the new scoring
    FO.stateHistory = {}; %what could be undone belonged to the states that were replaced
    FO.newStates = {};
    FO.stateHistoryNum = 0;
    if isempty(FO.scoring)
        FO = setStatus(FO,'The scoring left no signals to set thresholds for');
        return
    end
    FO = setStatus(FO,'The session was scored');
end

screen = get(groot,'ScreenSize');
extent = [min(1000,screen(3)-80), min(740,screen(4)-140)];
window = figure('Position',[screen(3)-extent(1)-40, 70, extent],'NumberTitle','off','Name',['Thresholds: ', FO.baseName], ...
    'MenuBar','none','ToolBar','none','Tag','SleepScopeThresholds','Units','normalized');
setappdata(window,'SleepScopeEditor',FO.fig);
setappdata(window,'drag',[]);
set(window,'WindowButtonDownFcn',@thresholdPress,'WindowButtonMotionFcn',@thresholdMove,'WindowButtonUpFcn',@thresholdRelease);
T.fig = window;
uicontrol('Parent',window,'Style','text','Units','normalized','Position',[0.02 0.95 0.96 0.04],'FontWeight','bold', ...
    'String','Drag a red line, click in a histogram or type a threshold: the states are scored again at once. U in the main window undoes it.');

% Histograms: slow wave, EMG and theta from the top, each with its controls
red = [0.85 0.1 0.1];
labels = {'Slow wave: NREM is above the threshold','Theta: REM is above it, where slow wave and EMG are low','EMG: active wake is above the threshold'};
stickyTip = ['Sticky: the signal counts as high from where it passes the upper dotted line until it falls under the lower one, ', ...
    'which keeps a signal that hovers at the threshold from flickering between states'];
kinds = [1 3 2];
for row = 1:3
    kind = kinds(row);
    bottom = 0.715 - (row-1)*0.295;
    ax = axes('Parent',window,'Position',[0.53 bottom 0.29 0.185]);
    hold(ax,'on');
    T.bars(kind) = bar(ax,1:50,zeros(1,50),1,'FaceColor',[0.55 0.65 0.8],'EdgeColor','none','HitTest','off');
    T.stickyLines(kind,1) = xline(ax,0,':','Color',red,'LineWidth',1,'HitTest','off','Tag','sticky');
    T.stickyLines(kind,2) = xline(ax,0,':','Color',red,'LineWidth',1,'HitTest','off','Tag','sticky');
    T.lines(kind) = xline(ax,0,'-','Color',red,'LineWidth',1.5,'HitTest','off','Tag','threshold');
    xlabel(ax,labels{kind});
    ylabel(ax,'Seconds');
    set(ax,'Box','off','TickDir','out');
    T.histAxes(kind) = ax;
    uicontrol('Parent',window,'Style','text','Units','normalized','Position',[0.84 bottom+0.14 0.075 0.035], ...
        'String','Threshold','HorizontalAlignment','left');
    T.boxes(kind) = uicontrol('Parent',window,'Style','edit','Units','normalized','Position',[0.915 bottom+0.14 0.07 0.042], ...
        'Tooltip','The threshold: type a value to set it','Callback',@(box,~) thresholdTyped(box,kind));
    T.stickyBoxes(kind) = uicontrol('Parent',window,'Style','checkbox','Units','normalized','Position',[0.84 bottom+0.095 0.145 0.04], ...
        'String','Sticky','Tooltip',stickyTip,'Callback',@(box,~) thresholdSticky(box,kind));
    uicontrol('Parent',window,'Style','pushbutton','Units','normalized','Position',[0.84 bottom+0.046 0.145 0.043], ...
        'String','Automatic','Tooltip','The threshold that scoreSleepStates found','Callback',@(~,~) thresholdReset(window,kind,'automatic'));
    uicontrol('Parent',window,'Style','pushbutton','Units','normalized','Position',[0.84 bottom 0.145 0.043], ...
        'String','Saved','Tooltip','The threshold of the file, as it was when the session was opened','Callback',@(~,~) thresholdReset(window,kind,'thresholds'));
end

% The two planes in which the states are told apart, a point for each second
names = {'NREM is at the right of the slow wave threshold','REM is at the right of the theta threshold, under that of the EMG'};
across = {'Slow wave','Theta'};
values = {FO.scoring.slowWave,FO.scoring.theta};
for plane = 1:2
    ax = axes('Parent',window,'Position',[0.07 0.6 - (plane-1)*0.475, 0.37 0.29]);
    hold(ax,'on');
    T.density(plane) = imagesc(ax,[0 1],[0 1],zeros(2),'Visible','off','HitTest','off');
    colormap(ax,flipud(gray(256)));
    for state = 1:5
        T.points(plane,state) = plot(ax,NaN,NaN,'.','Color',FO.colors.states{state},'MarkerSize',4,'HitTest','off');
    end
    set(ax,'XLim',paddedRange(values{plane}),'YLim',paddedRange(FO.scoring.motion),'Box','off','TickDir','out');
    xlabel(ax,across{plane});
    ylabel(ax,'EMG');
    title(ax,names{plane},'FontWeight','normal');
    T.planes(plane) = ax;
end
T.planeLines(1) = plot(T.planes(1),[0 0],[0 0],'-','Color',red,'LineWidth',1.5,'HitTest','off'); %slow wave
T.planeLines(2) = plot(T.planes(1),[0 0],[0 0],'-','Color',red,'LineWidth',1.5,'HitTest','off'); %EMG, where slow wave is low
T.planeLines(3) = plot(T.planes(2),[0 0],[0 0],'-','Color',red,'LineWidth',1.5,'HitTest','off'); %theta, where the EMG is low
T.planeLines(4) = plot(T.planes(2),[0 0],[0 0],'-','Color',red,'LineWidth',1.5,'HitTest','off'); %EMG
T.message = uicontrol('Parent',window,'Style','text','Units','normalized','Position',[0.02 0.005 0.96 0.035],'String','', ...
    'HorizontalAlignment','left');
T.densityBox = uicontrol('Parent',window,'Style','checkbox','Units','normalized','Position',[0.07 0.905 0.37 0.035],'String','Density', ...
    'Tooltip','Show how many seconds lie where, in place of a point for each: darker is more. Clusters and the gaps between them show better','Value',0, ...
    'Callback',@(~,~) refreshThresholdsWindow(guidata(editorFigure)));

FO.AutoClusterFig = T;
refreshThresholdsWindow(FO);
end


function word = onOff(condition)
% 'on' or 'off', for a property
word = 'off';
if condition
    word = 'on';
end
end


function [counts,xCenters,yCenters] = densityImage(x,y,xRange,yRange)
% How many points lie in each of 100 by 100 bins of a plane, as an image (rows
% upwards, columns across) on a logarithmic scale, which shows sparse and dense
% regions together
xEdges = linspace(xRange(1),xRange(2),101);
yEdges = linspace(yRange(1),yRange(2),101);
finite = isfinite(x) & isfinite(y);
counts = log10(1 + histcounts2(x(finite),y(finite),xEdges,yEdges)');
xCenters = (xEdges(1:end-1) + xEdges(2:end))/2;
yCenters = (yEdges(1:end-1) + yEdges(2:end))/2;
end


function range = paddedRange(values)
% The range of values with a little room on either side
values = values(isfinite(values));
range = [min(values), max(values)];
if isempty(values) || range(2) <= range(1)
    range = [0 1];
end
range = range + 0.02*diff(range)*[-1 1];
end


function refreshThresholdsWindow(FO,preview)
% Shows the thresholds in use, and the states as they are, in the window of
% the thresholds when it is open. With preview, [kind value], that threshold is
% drawn at that value while it is dragged; nothing else changes.
if ~isfield(FO,'AutoClusterFig') || ~isfield(FO.AutoClusterFig,'fig') || ~isgraphics(FO.AutoClusterFig.fig)
    return
end
T = FO.AutoClusterFig;
scoring = FO.scoring;
thresholds = currentThresholds(FO);
values = [double(thresholds.swthresh), double(thresholds.THthresh), double(thresholds.MotionThresh)]; %one by one: joined with a single they would all be rounded to singles
previewing = nargin > 1;
if previewing
    values(preview(1)) = preview(2);
end
for kind = 1:3
    set(T.lines(kind),'Value',values(kind));
    set(T.boxes(kind),'String',num2str(values(kind),4));
end
% In the planes a threshold is drawn where it decides: the EMG at the left of
% the slow wave threshold, theta under that of the EMG
swRange = get(T.planes(1),'XLim'); thRange = get(T.planes(2),'XLim'); emgRange = get(T.planes(1),'YLim');
set(T.planeLines(1),'XData',values(1)*[1 1],'YData',emgRange);
set(T.planeLines(2),'XData',[swRange(1) values(1)],'YData',values(3)*[1 1]);
set(T.planeLines(3),'XData',values(2)*[1 1],'YData',[emgRange(1) values(3)]);
set(T.planeLines(4),'XData',thRange,'YData',values(3)*[1 1]);
if previewing
    return
end

% Histograms of 50 bins. That of theta is of the time without NREM-like slow
% waves and without movement, where its threshold is used.
signals = {scoring.slowWave,scoring.theta,scoring.motion};
moving = scoring.slowWave < values(1) & scoring.motion > values(3);
subsets = {true(size(scoring.slowWave)),~moving,true(size(scoring.motion))};
sticky = [thresholds.stickySW, thresholds.stickyTH, thresholds.stickyMotion];
levels = ce.sleep.stickyLevels(scoring.metrics,thresholds);
for kind = 1:3
    range = paddedRange(signals{kind});
    edges = linspace(range(1),range(2),51);
    counts = histcounts(signals{kind}(subsets{kind}),edges);
    set(T.bars(kind),'XData',(edges(1:end-1) + edges(2:end))/2,'YData',counts);
    set(T.histAxes(kind),'XLim',range,'YLim',[0 max(max(counts),1)*1.05]);
    set(T.stickyBoxes(kind),'Value',sticky(kind));
    for side = 1:2 %the two levels of a sticky threshold
        if sticky(kind) && isfinite(levels(kind,side))
            set(T.stickyLines(kind,side),'Value',levels(kind,side),'Visible','on');
        else
            set(T.stickyLines(kind,side),'Visible','off');
        end
    end
end

% A point for each second, in the colour of its state: all of them over slow
% wave, those that are not NREM over theta
states = interp1(double(FO.to(:)),double(FO.States(:)),scoring.t,'nearest','extrap');
dense = get(T.densityBox,'Value') == 1;
across = {scoring.slowWave,scoring.theta};
shown = {true(size(states)),states ~= 3};
for plane = 1:2
    if dense %how many seconds lie where
        [counts,xCenters,yCenters] = densityImage(across{plane}(shown{plane}),scoring.motion(shown{plane}), ...
            get(T.planes(plane),'XLim'),get(T.planes(plane),'YLim'));
        set(T.density(plane),'XData',xCenters,'YData',yCenters,'CData',counts,'Visible','on');
    else
        set(T.density(plane),'Visible','off');
    end
    for state = 1:5
        these = states == state & shown{plane};
        set(T.points(plane,state),'XData',across{plane}(these),'YData',scoring.motion(these),'Visible',onOff(~dense));
    end
end
set(T.message,'String',FO.status);
end


function [kind,value] = thresholdAtPointer(FO,window,drag)
% The threshold that a press at the pointer takes hold of, and the value that
% the pointer gives it: in a histogram that of the histogram, in a plane the
% nearer of its two lines. With drag, the value for the threshold being dragged.
T = FO.AutoClusterFig;
point = get(window,'CurrentPoint');
kind = 0;
value = NaN;
if nargin > 2 %dragged: the pointer may leave the plot
    [x,y] = pointInAxes(drag.axes,point);
    kind = drag.kind;
    value = x;
    if drag.upwards
        value = y;
    end
    return
end
for candidate = 1:3
    [x,~,inside] = pointInAxes(T.histAxes(candidate),point);
    if inside
        kind = candidate;
        value = x;
        return
    end
end
thresholds = currentThresholds(FO);
across = [double(thresholds.swthresh), double(thresholds.THthresh)];
for plane = 1:2
    [x,y,inside] = pointInAxes(T.planes(plane),point);
    if ~inside
        continue
    end
    toAcross = abs(x - across(plane))/diff(get(T.planes(plane),'XLim'));
    toEmg = abs(y - double(thresholds.MotionThresh))/diff(get(T.planes(plane),'YLim'));
    if toEmg < toAcross
        kind = 3;
        value = y;
    else
        kind = plane;
        value = x;
    end
    return
end
end


function [x,y,inside] = pointInAxes(ax,point)
% Where a point of the window (0 to 1 both ways) is in the units of an axes,
% kept within its limits, and whether the point is inside the axes
place = get(ax,'Position');
fromLeft = (point(1) - place(1))/place(3);
fromBottom = (point(2) - place(2))/place(4);
inside = fromLeft >= 0 && fromLeft <= 1 && fromBottom >= 0 && fromBottom <= 1;
xRange = get(ax,'XLim');
yRange = get(ax,'YLim');
x = xRange(1) + min(max(fromLeft,0),1)*diff(xRange);
y = yRange(1) + min(max(fromBottom,0),1)*diff(yRange);
end


function thresholdPress(window,~)
% The button goes down in the window of the thresholds: on a threshold
FO = guidata(editorFigure);
[kind,value] = thresholdAtPointer(FO,window);
if kind == 0
    return
end
T = FO.AutoClusterFig;
point = get(window,'CurrentPoint');
axesList = [T.histAxes, T.planes];
for ax = axesList
    place = get(ax,'Position');
    if point(1) >= place(1) && point(1) <= place(1)+place(3) && point(2) >= place(2) && point(2) <= place(2)+place(4)
        setappdata(window,'drag',struct('kind',kind,'axes',ax,'upwards',kind == 3 && any(ax == T.planes)));
        break
    end
end
refreshThresholdsWindow(FO,[kind value]);
end


function thresholdMove(window,~)
% The pointer moves with the button down: the threshold follows
drag = getappdata(window,'drag');
if isempty(drag)
    return
end
FO = guidata(editorFigure);
[kind,value] = thresholdAtPointer(FO,window,drag);
refreshThresholdsWindow(FO,[kind value]);
end


function thresholdRelease(window,~)
% The button comes up: the threshold is where it was let go, and the states
% are scored again
drag = getappdata(window,'drag');
if isempty(drag)
    return
end
setappdata(window,'drag',[]);
editor = editorFigure;
FO = guidata(editor);
[kind,value] = thresholdAtPointer(FO,window,drag);
FO = setThreshold(FO,kind,value);
FO = UpdateGUI(FO);
guidata(editor,FO);
end


function thresholdTyped(box,kind)
% A threshold typed into its box
editor = editorFigure;
FO = guidata(editor);
value = str2double(get(box,'String'));
if isnan(value)
    refreshThresholdsWindow(FO); %not a number: the threshold stays
    return
end
FO = setThreshold(FO,kind,value);
FO = UpdateGUI(FO);
guidata(editor,FO);
end


function thresholdSticky(box,kind)
% 'Sticky' of a threshold
editor = editorFigure;
FO = guidata(editor);
names = {'stickySW','stickyTH','stickyMotion'};
labels = {'Slow wave','Theta','EMG'};
words = {'not sticky','sticky'};
thresholds = currentThresholds(FO);
thresholds.(names{kind}) = logical(get(box,'Value'));
FO = rescoreStates(FO,thresholds,sprintf('%s threshold %s',labels{kind},words{thresholds.(names{kind}) + 1}));
FO = UpdateGUI(FO);
guidata(editor,FO);
end


function thresholdReset(~,kind,which)
% 'Automatic' and 'Saved': a threshold as scoreSleepStates found it, or as the
% file had it when the session was opened
editor = editorFigure;
FO = guidata(editor);
names = {'swthresh','THthresh','MotionThresh'};
FO = setThreshold(FO,kind,double(FO.scoring.(which).(names{kind})));
FO = UpdateGUI(FO);
guidata(editor,FO);
end


function histsandthreshs = SSHistogramsAndThresholds_In(FO)
% Histograms and thresholds of the scoring signals, from the SleepState file.
% They are computed again from the saved LFP and muscle tone when the file does
% not hold them.

[SleepState,filename] = loadSleepState(FO);
if isempty(SleepState) %If there is no saved SleepState already. 
    error('SleepScope:noStates','No SleepState.states.mat detected');
end

dp = struct();
if isfield(SleepState,'detectorinfo')%handing different historical versions - for back compatibility
    dp = SleepState.detectorinfo.detectionparms;%current version
elseif isfield(SleepState,'detectorparams')
    dp = SleepState.detectorparams;%old version
end

histsandthreshsOK = 0;
if isfield(dp,'histsandthreshs')
    histsandthreshs = dp.histsandthreshs;
    histsandthreshsOK = 1;
elseif isfield(dp,'SleepScoreMetrics')
    if isfield(dp.SleepScoreMetrics,'histsandthreshs')
        histsandthreshs = dp.SleepScoreMetrics.histsandthreshs;
        histsandthreshsOK = 1;
    end
end

if ~histsandthreshsOK
    warning('SleepScope:noThresholds','No histograms and thresholds in the SleepState file. Calculating them again...')
    lfpFile = sessionFile(FO,'.SleepScoreLFP.LFP.mat');
    emgFile = sessionFile(FO,'.EMGFromLFP.LFP.mat');
    if ~exist(lfpFile,'file') || ~exist(emgFile,'file')
        answer = questdlg({'No histograms and thresholds, and no SleepScoreLFP.LFP.mat or EMGFromLFP.LFP.mat to calculate them from. Would you like to run scoreSleepStates?', ...
            'WARNING: Will lose current states!!!'},'AutoScore?');
        switch answer
            case 'Yes'
                scoreSleepStates(FO.session,'ignoreManual',true);
                SleepState = loadSleepState(FO);
            otherwise
                histsandthreshs = [];
                return
        end
    end
    s = load(lfpFile);
    e = load(emgFile);
    [SleepScoreMetrics,StatePlotMaterials] = ce.sleep.stateMetrics(FO.session,s.SleepScoreLFP,e.EMGFromLFP);
    histsandthreshs = SleepScoreMetrics.histsandthreshs;
    
    SleepState.detectorinfo.detectionparms.SleepScoreMetrics = SleepScoreMetrics;
    SleepState.detectorinfo.StatePlotMaterials = StatePlotMaterials;
    save(filename,'SleepState','-v7.3');
end

end


function space = stateSpaceFeatures(FO)
% Signals that tell the states apart, one value for each second of the
% spectrograms: the three signals of the scoring (when the session was scored),
% the motion signal, delta power and the theta/delta ratio of the first
% spectrogram, and the first four principal components of that spectrogram
% (smoothed over 10 s, on a logarithmic scale, up to 40 Hz).
%   .names, .values [seconds x signals]
%   .kinds        1, 2, 3 for the signals of the scoring (which have a threshold)
%   .sets         the groups of signals that the clustering can use
%   .role         the signals that say motion, slow waves and theta, for
%                 suggesting the states of clusters
seconds = double(FO.to(:));
space = struct('names',{{}},'values',zeros(numel(seconds),0),'kinds',[],'sets',struct('name',{},'columns',{}));
role = struct('motion',[],'slow',[],'theta',[]);
    function column = add(name,values,kind)
        space.names{end+1} = name;
        space.values(:,end+1) = double(values(:));
        space.kinds(end+1) = kind;
        column = numel(space.names);
    end
if isfield(FO,'scoring') && ~isempty(FO.scoring)
    fields = {'slowWave','theta','motion'};
    labels = {'Slow wave (scoring)','Theta (scoring)','EMG (scoring)'};
    scored = interp1(FO.scoring.t,FO.scoring.t,seconds,'nearest','extrap');
    for kind = 1:3
        values = interp1(FO.scoring.t,FO.scoring.(fields{kind}),seconds,'nearest','extrap');
        values(abs(scored - seconds) > 1.5) = NaN; %time that was left out of the scoring
        add(labels{kind},values,kind);
    end
    role = struct('motion',3,'slow',1,'theta',2);
    space.sets(end+1) = struct('name','Slow wave, theta and EMG of the scoring','columns',1:3);
end
if isfield(FO,'Mplot') && isgraphics(FO.Mplot) && numel(get(FO.Mplot,'YData')) == numel(seconds)
    column = add('Motion',get(FO.Mplot,'YData'),0);
    if isempty(role.motion)
        role.motion = column;
    end
end
unsmoothed = getappdata(FO.fig,'unsmoothedSpec');
power = movmean(double(unsmoothed{1}),10,1);
frequencies = FO.fo(:)';
delta = mean(power(:,frequencies >= 0.5 & frequencies <= 4),2);
theta = mean(power(:,frequencies >= 5 & frequencies <= 10),2);
column = add(sprintf('Delta power, ch %d',FO.Chs(1)),log10(delta),0);
if isempty(role.slow)
    role.slow = column;
end
column = add(sprintf('Theta/delta ratio, ch %d',FO.Chs(1)),log10(theta./delta),0);
if isempty(role.theta)
    role.theta = column;
end
spectrum = log10(power(:,frequencies <= 40));
spectrum(~isfinite(spectrum)) = NaN;
[~,scores] = pca(spectrum,'NumComponents',4,'Rows','complete');
components = zeros(1,size(scores,2));
for k = 1:size(scores,2)
    components(k) = add(sprintf('Spectrogram component %d, ch %d',k,FO.Chs(1)),scores(:,k),0);
end
space.sets(end+1) = struct('name','Spectrogram components and motion','columns',[components, role.motion]);
space.sets(end+1) = struct('name','The two signals shown','columns',[]);
space.role = role;
space.values(~isfinite(space.values)) = NaN;
end


function FO = openStateSpace(fig)
% The state space: every second of the recording as a point in the plane of
% two signals, in the colour of its state. States are given there in two ways
% that need no thresholds: by drawing a polygon around points, and by
% clustering, after which each cluster is given a state. Both are one change
% in the main window that Undo takes back.
FO = guidata(fig);
if isfield(FO,'stateSpaceFig') && isgraphics(FO.stateSpaceFig)
    figure(FO.stateSpaceFig); %already open
    return
end
FO = setStatus(FO,'Preparing the state space...');
drawnow
S.features = stateSpaceFeatures(FO);
S.editor = FO.fig;
screen = get(groot,'ScreenSize');
extent = [min(1080,screen(3)-80), min(740,screen(4)-140)];
window = figure('Position',[60, 70, extent],'NumberTitle','off','Name',['State space: ', FO.baseName], ...
    'MenuBar','none','ToolBar','none','Tag','SleepScopeStateSpace','Units','normalized');
setappdata(window,'SleepScopeEditor',FO.fig);
set(window,'WindowButtonDownFcn',@(w,~) stateSpacePress(w),'KeyPressFcn',@(w,e) stateSpaceKey(w,e));
webFigure = false;
try %#ok<TRYNC>  not in older MATLAB versions, which have no web figures
    webFigure = matlab.ui.internal.isUIFigure(window);
end
S.webFigure = webFigure;

% The plane
S.axes = axes('Parent',window,'Position',[0.07 0.11 0.56 0.8]);
hold(S.axes,'on');
set(S.axes,'Box','off','TickDir','out');
S.density = imagesc(S.axes,[0 1],[0 1],zeros(2),'Visible','off','HitTest','off');
colormap(S.axes,flipud(gray(256)));
inks = [{[0.75 0.75 0.75]}, cellfun(@(c) reshape(c,1,3),FO.colors.states,'UniformOutput',false)]; %no state, then the five states
for index = 1:6
    S.points(index) = plot(S.axes,NaN,NaN,'.','Color',inks{index},'MarkerSize',5,'HitTest','off','Tag','states');
end
for index = 1:9
    S.clusterPoints(index) = plot(S.axes,NaN,NaN,'.','Color',rowColor(index),'MarkerSize',5,'HitTest','off','Tag','clusters','Visible','off');
end
red = [0.85 0.1 0.1];
S.thresholdX = xline(S.axes,0,'--','Color',red,'LineWidth',1,'HitTest','off','Visible','off','Tag','threshold');
S.thresholdY = yline(S.axes,0,'--','Color',red,'LineWidth',1,'HitTest','off','Visible','off','Tag','threshold');
S.outline = plot(S.axes,NaN,NaN,'-o','Color',red,'LineWidth',1.5,'MarkerSize',4,'MarkerFaceColor',red,'HitTest','off','Tag','polygon');

% The controls, in a column at the right
left = 0.67; width = 0.31;
label = @(y,text,varargin) uicontrol('Parent',window,'Style','text','Units','normalized','Position',[left y width 0.035], ...
    'String',text,'HorizontalAlignment','left',varargin{:});
named = @(y,text) uicontrol('Parent',window,'Style','text','Units','normalized','Position',[left y-0.004 0.085 0.035], ...
    'String',text,'HorizontalAlignment','left');
list = @(y,entries,value,tip) uicontrol('Parent',window,'Style','popupmenu','Units','normalized','Position',[left+0.085 y width-0.085 0.04], ...
    'String',entries,'Value',value,'Tooltip',tip,'Callback',@(~,~) refreshStateSpace(guidata(S.editor)));
role = S.features.role;
across = role.slow;
upwards = role.motion;
if isempty(upwards)
    upwards = role.theta;
end
named(0.94,'Across');
S.xList = list(0.94,S.features.names,across,'The signal from left to right');
named(0.89,'Upwards');
S.yList = list(0.89,S.features.names,upwards,'The signal from bottom to top');
named(0.84,'Show');
S.showList = list(0.84,{'States','Density','Clusters'},1, ...
    'A point for each second in the colour of its state; how many seconds lie where (darker is more); or the clusters that were found');

label(0.785,'Polygon','FontWeight','bold');
label(0.75,'Press a state, click the corners; a double click closes it.');
names = {'Wake','Drowsy','NREM','MA','REM','No state'};
states = [1 2 3 4 5 0];
for index = 1:6
    S.stateButtons(index) = uicontrol('Parent',window,'Style','togglebutton','Units','normalized', ...
        'Position',[left + mod(index-1,3)*width/3, 0.70 - floor((index-1)/3)*0.05, width/3 - 0.005, 0.045],'String',names{index}, ...
        'Tooltip',sprintf('Give %s to the seconds inside a polygon: click its corners, close it with a double click or Enter, cancel with Esc',lower(names{index})), ...
        'Callback',@(button,~) stateSpaceArm(window,states(index),button));
    if states(index) > 0 %in the colour of its state, as in the main window
        colorStateButton(S.stateButtons(index),FO.colors.states{states(index)},webFigure);
    end
end

label(0.595,'Automatic clustering','FontWeight','bold');
named(0.55,'Of');
S.setList = uicontrol('Parent',window,'Style','popupmenu','Units','normalized','Position',[left+0.085 0.55 width-0.085 0.04], ...
    'String',{S.features.sets.name},'Value',1,'Tooltip','The signals that the seconds are clustered by');
named(0.50,'Method');
S.methodList = uicontrol('Parent',window,'Style','popupmenu','Units','normalized','Position',[left+0.085 0.50 width-0.085 0.04], ...
    'String',{'Gaussian mixture','k-means'},'Value',1,'Tooltip','A mixture of Gaussians lets clusters differ in size and shape; k-means makes them alike');
named(0.45,'Clusters');
S.countBox = uicontrol('Parent',window,'Style','edit','Units','normalized','Position',[left+0.085 0.45 0.06 0.042],'String','3', ...
    'Tooltip','How many clusters to find, 2 to 8');
uicontrol('Parent',window,'Style','text','Units','normalized','Position',[left+0.16 0.446 0.085 0.035],'String','Smooth (s)','HorizontalAlignment','left');
S.smoothBox = uicontrol('Parent',window,'Style','edit','Units','normalized','Position',[left+0.245 0.45 0.065 0.042],'String','10', ...
    'Tooltip','Each second takes the cluster that most seconds around it have, over this many seconds; 0 for none');
S.wakeFirstBox = uicontrol('Parent',window,'Style','checkbox','Units','normalized','Position',[left 0.405 width 0.04], ...
    'String','Set seconds with high motion aside as wake first','Value',~isempty(role.motion),'Enable',onOff(~isempty(role.motion)), ...
    'Tooltip',['The seconds where the motion signal is above its threshold are wake; only the others are clustered. ', ...
    'A state that takes little of the recording, such as REM, is found more easily among them']);
uicontrol('Parent',window,'Style','pushbutton','Units','normalized','Position',[left 0.355 width 0.045],'String','Find clusters', ...
    'Tooltip','Cluster the seconds, and suggest a state for each cluster','Callback',@(~,~) stateSpaceCluster(window));
S.choices = {'Wake','Drowsy','NREM','MA','REM','No state','Leave as is'};
S.table = uitable('Parent',window,'Units','normalized','Position',[left 0.145 width 0.2],'RowName',[], ...
    'ColumnName',{'','Cluster','Seconds','State'},'ColumnFormat',{'char','char','numeric',S.choices}, ...
    'ColumnEditable',[false false false true],'ColumnWidth',{14 105 75 120},'Data',cell(0,4), ...
    'Tooltip','The state that each cluster gets: change it where the suggestion is wrong','CellEditCallback',@(~,~) stateSpaceAssign(window));
uicontrol('Parent',window,'Style','pushbutton','Units','normalized','Position',[left 0.09 width 0.045],'String','Give these states to the recording', ...
    'Tooltip','Each second takes the state of its cluster, as one change that Undo (U) in the main window takes back', ...
    'Callback',@(~,~) stateSpaceApply(window));
S.message = uicontrol('Parent',window,'Style','text','Units','normalized','Position',[0.02 0.005 0.96 0.04],'String','', ...
    'HorizontalAlignment','left');

S.polygonState = [];
S.vertices = zeros(0,2);
S.labels = [];
S.assigned = [];
setappdata(window,'space',S);
set(window,'SizeChangedFcn',@(w,~) paintStateButtons(S.stateButtons,webFigure)); %their colours fill them at any size
FO.stateSpaceFig = window;
FO = setStatus(FO,'');
refreshStateSpace(FO);
end


function refreshStateSpace(FO)
% Draws the state space as the lists of its window say, with the states as
% they are now
if ~isfield(FO,'stateSpaceFig') || ~isgraphics(FO.stateSpaceFig)
    return
end
S = getappdata(FO.stateSpaceFig,'space');
columns = [get(S.xList,'Value'), get(S.yList,'Value')];
x = S.features.values(:,columns(1));
y = S.features.values(:,columns(2));
there = isfinite(x) & isfinite(y);
set(S.axes,'XLim',paddedRange(x),'YLim',paddedRange(y));
xlabel(S.axes,S.features.names{columns(1)});
ylabel(S.axes,S.features.names{columns(2)});
show = get(S.showList,'Value');
states = double(FO.States(:));
for index = 1:6 %no state, then the five states
    these = there & states == index-1 & show == 1;
    set(S.points(index),'XData',x(these),'YData',y(these),'Visible',onOff(show == 1));
end
for index = 1:9
    these = there & show == 3 & ~isempty(S.labels);
    if any(these)
        these = these & S.labels == index;
    end
    set(S.clusterPoints(index),'XData',x(these),'YData',y(these),'Visible',onOff(show == 3));
end
if show == 3 && isempty(S.labels)
    set(S.message,'String','No clusters yet: press Find clusters');
end
if show == 2
    [counts,xCenters,yCenters] = densityImage(x,y,get(S.axes,'XLim'),get(S.axes,'YLim'));
    set(S.density,'XData',xCenters,'YData',yCenters,'CData',counts,'Visible','on');
else
    set(S.density,'Visible','off');
end
% The thresholds of the scoring, where a signal of the scoring is shown
lines = [S.thresholdX, S.thresholdY];
names = {'swthresh','THthresh','MotionThresh'};
for index = 1:2
    kind = S.features.kinds(columns(index));
    if kind > 0
        thresholds = currentThresholds(FO);
        set(lines(index),'Value',double(thresholds.(names{kind})),'Visible','on');
    else
        set(lines(index),'Visible','off');
    end
end
end


function stateSpaceMessage(window,text)
% A message at the bottom of the state space
S = getappdata(window,'space');
set(S.message,'String',text);
end


function stateSpaceArm(window,state,button)
% A state button of the state space: the next polygon gives this state.
% Pressed again, it is let go.
S = getappdata(window,'space');
set(S.stateButtons(S.stateButtons ~= button),'Value',0);
paintStateButtons(S.stateButtons,S.webFigure);
S.vertices = zeros(0,2);
set(S.outline,'XData',NaN,'YData',NaN);
if get(button,'Value') == 1
    S.polygonState = state;
    set(S.message,'String',sprintf('%s: click the corners of a polygon around its seconds. A double click or Enter closes it, Esc cancels.',get(button,'String')));
else
    S.polygonState = [];
    set(S.message,'String','');
end
setappdata(window,'space',S);
end


function stateSpacePress(window)
% A click in the state space while a state is chosen: a corner of the polygon.
% A double click closes it.
S = getappdata(window,'space');
if isempty(S.polygonState)
    return
end
point = get(window,'CurrentPoint');
place = get(S.axes,'Position');
across = (point(1) - place(1))/place(3);
up = (point(2) - place(2))/place(4);
if across < 0 || across > 1 || up < 0 || up > 1
    return
end
if strcmp(get(window,'SelectionType'),'open') && size(S.vertices,1) >= 3
    stateSpaceClose(window);
    return
end
xRange = get(S.axes,'XLim'); yRange = get(S.axes,'YLim');
S.vertices(end+1,:) = [xRange(1) + across*diff(xRange), yRange(1) + up*diff(yRange)];
set(S.outline,'XData',S.vertices([1:end 1],1),'YData',S.vertices([1:end 1],2));
setappdata(window,'space',S);
end


function stateSpaceKey(window,event)
% Enter closes the polygon that is being drawn, Esc cancels it
S = getappdata(window,'space');
if isempty(S.polygonState)
    return
end
switch event.Key
    case 'return'
        stateSpaceClose(window);
    case 'escape'
        S.polygonState = [];
        S.vertices = zeros(0,2);
        set(S.stateButtons,'Value',0);
        paintStateButtons(S.stateButtons,S.webFigure);
        set(S.outline,'XData',NaN,'YData',NaN);
        set(S.message,'String','');
        setappdata(window,'space',S);
end
end


function stateSpaceClose(window)
% The polygon is closed: the seconds inside it get the state that was chosen
S = getappdata(window,'space');
if size(S.vertices,1) < 3
    set(S.message,'String','A polygon needs three corners at least');
    return
end
FO = guidata(S.editor);
x = S.features.values(:,get(S.xList,'Value'));
y = S.features.values(:,get(S.yList,'Value'));
inside = isfinite(x) & isfinite(y) & inpolygon(x,y,S.vertices(:,1),S.vertices(:,2));
states = FO.States;
states(inside) = S.polygonState;
what = sprintf('Polygon, %s (%d s inside)',stateName(S.polygonState),nnz(inside));
S.polygonState = [];
S.vertices = zeros(0,2);
set(S.stateButtons,'Value',0);
paintStateButtons(S.stateButtons,S.webFigure);
set(S.outline,'XData',NaN,'YData',NaN);
setappdata(window,'space',S);
FO = replaceStates(FO,states,what,true);
FO = UpdateGUI(FO);
guidata(S.editor,FO);
stateSpaceMessage(window,FO.status);
end


function stateSpaceCluster(window)
% 'Find clusters': clusters the seconds by the signals chosen, and suggests a
% state for each cluster
S = getappdata(window,'space');
chosen = S.features.sets(get(S.setList,'Value'));
columns = chosen.columns;
if isempty(columns) %the two signals shown
    columns = unique([get(S.xList,'Value'), get(S.yList,'Value')],'stable');
end
count = round(str2double(get(S.countBox,'String')));
if ~(count >= 2 && count <= 8)
    set(S.message,'String','Give a number of clusters from 2 to 8');
    return
end
smoothing = str2double(get(S.smoothBox,'String'));
if ~(smoothing >= 0)
    smoothing = 0;
end
methods = {'gmm','kmeans'};
set(S.message,'String','Clustering...');
set(window,'Pointer','watch');
drawnow
values = S.features.values(:,columns);
% Wake first: the seconds with high motion are set aside, and the others are
% clustered among themselves
moving = false(size(values,1),1);
if get(S.wakeFirstBox,'Value') == 1 && ~isempty(S.features.role.motion)
    moving = S.features.values(:,S.features.role.motion) > motionThreshold(guidata(S.editor),S.features);
    values(moving,:) = NaN;
end
try
    labels = ce.sleep.clusterStates(values,count,'method',methods{get(S.methodList,'Value')},'smooth',smoothing);
catch problem
    set(window,'Pointer','arrow');
    set(S.message,'String',['No clusters: ',problem.message]);
    return
end
set(window,'Pointer','arrow');
S.assigned = suggestClusterStates(S.features,labels,count);
names = arrayfun(@(cluster) sprintf('Cluster %d',cluster),1:count,'UniformOutput',false);
if any(moving) %the seconds set aside are a group of their own, after the clusters
    labels(moving) = count + 1;
    S.assigned(end+1) = 1;
    names{end+1} = 'High motion';
end
S.labels = labels;
rows = cell(numel(names),4);
for cluster = 1:numel(names)
    rows(cluster,:) = {'',names{cluster},nnz(labels == cluster),S.choices{stateChoice(S.assigned(cluster))}};
end
fillTraceTable(S.table,rows,S.webFigure);
set(S.showList,'Value',3);
set(S.message,'String',sprintf(['%d clusters by: %s. Check the state of each in the table, ', ...
    'then give the states to the recording.'],count,chosen.name));
setappdata(window,'space',S);
refreshStateSpace(guidata(S.editor));
end


function threshold = motionThreshold(FO,features)
% The level of the motion signal above which a second counts as moving: the
% EMG threshold of the scoring where that is the motion signal, otherwise
% halfway between the two groups that the signal falls into
column = features.role.motion;
if features.kinds(column) == 3
    thresholds = currentThresholds(FO);
    threshold = double(thresholds.MotionThresh);
    return
end
motion = features.values(:,column);
[~,model] = ce.sleep.clusterStates(motion,2,'method','kmeans');
threshold = mean(model.centers);
end


function choice = stateChoice(state)
% The entry of the list of states of a cluster: Wake, Drowsy, NREM, MA, REM,
% No state, Leave as is (NaN)
order = [1 2 3 4 5 0];
choice = 7;
if ~isnan(state)
    choice = find(order == state);
end
end


function states = suggestClusterStates(features,labels,count)
% A state for each cluster, from where it lies: wake where the motion signal
% is above its mean, NREM where the slow waves are, REM where theta is high
% without either, wake otherwise. It is a suggestion to be checked.
values = features.values;
average = mean(values,1,'omitnan');
spread = std(values,0,1,'omitnan');
spread(~(spread > 0)) = 1;
states = nan(count,1);
role = features.role;
for cluster = 1:count
    center = (mean(values(labels == cluster,:),1,'omitnan') - average)./spread;
    if ~isempty(role.motion) && center(role.motion) > 0
        states(cluster) = 1;
    elseif center(role.slow) > 0
        states(cluster) = 3;
    elseif center(role.theta) > 0
        states(cluster) = 5;
    else
        states(cluster) = 1;
    end
end
end


function stateSpaceAssign(window)
% A state was chosen for a cluster in the table
S = getappdata(window,'space');
data = get(S.table,'Data');
order = [1 2 3 4 5 0 NaN];
for cluster = 1:size(data,1)
    S.assigned(cluster) = order(strcmp(S.choices,data{cluster,4}));
end
setappdata(window,'space',S);
end


function stateSpaceApply(window)
% 'Give these states to the recording': each second takes the state of its
% cluster
S = getappdata(window,'space');
if isempty(S.labels)
    set(S.message,'String','No clusters yet: press Find clusters');
    return
end
FO = guidata(S.editor);
states = FO.States;
for cluster = 1:numel(S.assigned)
    if ~isnan(S.assigned(cluster))
        states(S.labels == cluster) = S.assigned(cluster);
    end
end
FO = replaceStates(FO,states,'Clusters',false);
FO = UpdateGUI(FO);
guidata(S.editor,FO);
stateSpaceMessage(window,FO.status);
end


function newvals = ResampleTolerant_IN(vals,length1,length2)
% Wrapper around the resample function that allows it to work even if
% the product of the lengths are long enough to overwhelm the resample.m 
% limit of 2^31
% Works by finding a rational number approximation of the requested length
% ratio... to within a particular tolerance.
% INPUTS
% vals = vector of values to be resampled
% length1 = desired length
% length2 = initial length (often equals length(vals))
%
% Dan Levenstein code made into a function by Brendon Watson
% August 2016


if length1*length2 < 2^31 % if no need to change factors don't
    newvals = resample(vals,length1,length2);
else
    newvals = [1 1];
    
    resamplefact = length1/length2;
    tol = 0.0001;
    while length(newvals(:,1)) ~= length1
        [P,Q] = rat(resamplefact,tol);
        if P==0
            tol = tol/10;
            continue
        end
        if P*Q >=2^20 || tol<1e-300  %Avoid crashing resample...
            vals([1,end],:) = [];
            length2 = length2-2;
            resamplefact = length1/length2;
            tol = 0.0001;
            continue
        end
        newvals = resample(vals,P,Q);
        tol = tol/10;
    end
end

end

function colorStateButton(button,color,webFigure)
% Gives a button the colour of its state, with its name in white or black. In a
% Java figure a button keeps the look of the system and takes no colour: there
% the colour is a picture as large as the button, under its name, with a frame
% while the button is pressed (the picture covers the pressed look of the button).
color = reshape(color,1,3);
setappdata(button,'stateColor',color);
ink = [1 1 1];
if mean(color) > 0.6
    ink = [0 0 0];
end
if webFigure
    set(button,'BackgroundColor',color,'ForegroundColor',ink,'FontWeight','bold');
    return
end
place = getpixelposition(button);
extent = max(round(place([4 3])),[8 20]);
pressed = get(button,'Value') == 1;
if isequal(getappdata(button,'statePicture'),[extent pressed])
    return %it has this picture already
end
picture = repmat(reshape(color,1,1,3),extent(1),extent(2));
if pressed
    for plane = 1:3
        picture([1:3 end-2:end],:,plane) = ink(plane);
        picture(:,[1:3 end-2:end],plane) = ink(plane);
    end
end
set(button,'CData',picture,'ForegroundColor',ink,'FontWeight','bold');
setappdata(button,'statePicture',[extent pressed]);
end


function paintStateButtons(buttons,webFigure)
% Gives the state buttons their colours anew: after a button was pressed or let
% go, and after the window changed its size
for index = 1:numel(buttons)
    if isgraphics(buttons(index)) && isappdata(buttons(index),'stateColor')
        colorStateButton(buttons(index),getappdata(buttons(index),'stateColor'),webFigure);
    end
end
end


function FO = buildControls(FO)
% The panel on the left, as in NeuroScope2: groups of buttons, boxes, lists and
% tables. A button does what its key does (see DefKey); the buttons
% of a mode stay pressed while the mode is on. Under the plots a bar has the
% time, the lengths of the two views and a scrollbar.
fig = FO.fig;
key = @(k) @(~,~) DefKey(fig,struct('Key',k));
nViews = FO.nCh;
width = FO.controlWidth;

% The groups, from the top. A height in pixels, a negative number for a group
% that shares what is left of the height of the window, or 0 for a group that
% is left out (see placePanels)
groups = gobjects(0);
heights = [];
    function panel = newGroup(title,height)
        panel = uipanel('Parent',FO.leftPanel,'Title',title,'Units','pixels','Position',[3 1 width-6 max(abs(height),20)]);
        if height == 0 %a group with nothing to show is left out
            set(panel,'Visible','off');
        end
        groups(end+1) = panel;
        heights(end+1) = height;
    end
% A place in a group: row 'r' of 'rows' from the top, from x to x+w (0 to 1)
place = @(r,rows,x,w) [x+0.01, 1-r/rows+0.06/rows, w-0.02, 0.88/rows];
button = @(parent,position,text,tip,k) uicontrol('Parent',parent,'Style','pushbutton','Units','normalized', ...
    'Position',position,'String',text,'Tooltip',tip,'Callback',key(k),'KeyReleaseFcn',@(~,e) DefKey(fig,e));
toggle = @(parent,position,text,tip,k) uicontrol('Parent',parent,'Style','togglebutton','Units','normalized', ...
    'Position',position,'String',text,'Tooltip',tip,'Callback',key(k),'KeyReleaseFcn',@(~,e) DefKey(fig,e));
label = @(parent,position,text) uicontrol('Parent',parent,'Style','text','Units','normalized', ...
    'Position',position-[0 0.03 0 0],'String',text,'HorizontalAlignment','left');

%% Navigation, File, States, Events

panel = newGroup('Navigation',72);
FO.leftScreenOver = uicontrol('Parent',panel,'Style','pushbutton','Units','normalized','Position',place(1,2,0,1/6), ...
    'String','<<','Tooltip','A screen earlier','Callback',{@leftScreenOver},'KeyReleaseFcn',@(~,e) DefKey(fig,e));
button(panel,place(1,2,1/6,1/6),'<','Move the view left (left arrow)','leftarrow');
button(panel,place(1,2,2/6,1/6),'-1 s','The active time one second earlier (Shift + left arrow)','stepleft');
button(panel,place(1,2,3/6,1/6),'+1 s','The active time one second later (Shift + right arrow)','stepright');
button(panel,place(1,2,4/6,1/6),'>','Move the view right (right arrow)','rightarrow');
FO.rightScreenOver = uicontrol('Parent',panel,'Style','pushbutton','Units','normalized','Position',place(1,2,5/6,1/6), ...
    'String','>>','Tooltip','A screen later','Callback',{@rightScreenOver},'KeyReleaseFcn',@(~,e) DefKey(fig,e));
button(panel,place(2,2,0,1/3),'All','Show the whole recording (R)','r');
button(panel,place(2,2,1/3,1/3),'< State','Go to the previous change of state (,)','comma');
button(panel,place(2,2,2/3,1/3),'State >','Go to the next change of state (.)','period');

panel = newGroup('File',72);
button(panel,place(1,2,0,1/3),'Save','Save the states and events (S)','s');
button(panel,place(1,2,1/3,1/3),'Load','Load states from another file (L)','l');
button(panel,place(1,2,2/3,1/3),'Help','Mouse and keys (H)','h');
button(panel,place(2,2,0,1/2),'Thresholds','Thresholds of the automatic scoring (A)','a');
button(panel,place(2,2,1/2,1/2),'State space','The seconds in the plane of two signals: give states with a polygon, or by clustering (K)','k');

panel = newGroup('States',128);
names = {'1 Wake','2 Drowsy','3 NREM','4 MA','5 REM','0 Erase'};
tips = {'Add state 1, Wake: click its two bounds (1)','Add state 2, Drowsy/Light: click its two bounds (2)', ...
    'Add state 3, NREM: click its two bounds (3)','Add state 4, Microarousal: click its two bounds (4)', ...
    'Add state 5, REM: click its two bounds (5)','Remove states: click the two bounds (0)'};
webFigure = false;
try %#ok<TRYNC>  not in older MATLAB versions, which have no web figures
    webFigure = matlab.ui.internal.isUIFigure(fig);
end
for index = 1:6
    state = mod(index,6); %1 to 5, then 0
    controls.states(index) = toggle(panel,place(ceil(index/3),4,mod(index-1,3)/3,1/3),names{index},tips{index},int2str(state));
    if state > 0
        colorStateButton(controls.states(index),FO.colors.states{state},webFigure);
    end
end
button(panel,place(3,4,0,1/3),'Undo','Undo the last change of states (U)','u');
button(panel,place(3,4,1/3,1/3),'Redo','Redo (Y)','y');
button(panel,place(3,4,2/3,1/3),'Cancel','Cancel the current action (C or Esc)','c');
FO.stateAxisActiveCheckbox = uicontrol('Parent',panel,'Style','checkbox','Units','normalized','Position',place(4,4,0,1), ...
    'String','Clickable State Display','Value',FO.stateAxisToggleModeBool, ...
    'Tooltip','A click in the state bar selects the epoch under it; a key or button 0-5 then gives it its state', ...
    'KeyReleaseFcn',@(~,e) DefKey(fig,e));

panel = newGroup('Events',72);
label(panel,place(1,2,0,0.32),'Event #');
FO.eventDisp = uicontrol('Parent',panel,'Style','popupmenu','Units','normalized','Position',place(1,2,0.32,0.68), ...
    'String',{'none'},'Callback',{@EventNumber},'Value',1);
FO.eventNum = 1;
controls.eventAdd = toggle(panel,place(2,2,0.00,0.22),'Add','Add an event of the selected number: click its time (E)','e');
controls.eventDelete = toggle(panel,place(2,2,0.22,0.26),'Delete','Delete an event of the selected number: click it (D)','d');
button(panel,place(2,2,0.48,0.30),'Previous','Go to the previous event (P)','p');
button(panel,place(2,2,0.78,0.22),'Next','Go to the next event (N)','n');

%% Spectrograms, and one group per spectrogram

panel = newGroup('Spectrograms',116);
Woptions =  [0, 5, 10, 15, 20, 30, 45, 60];
FO.Woptions = Woptions;
label(panel,place(1,4,0,0.32),'Smoothing');
FO.hanningWDisp = uicontrol('Parent',panel,'Style','popupmenu','Units','normalized','Position',place(1,4,0.32,0.68), ...
    'String',arrayfun(@(seconds) sprintf('%d secs',seconds),Woptions,'UniformOutput',false), ...
    'Callback',{@ChangeSmoothingWindow},'Value',find(Woptions == FO.hanningW));
label(panel,place(2,4,0,0.32),'Overlay');
FO.overlayDisp = uicontrol('Parent',panel,'Style','popupmenu','Units','normalized','Position',place(2,4,0.32,0.68), ...
    'String',{'none','(5-10Hz)/(0.5-4Hz)','From scoreSleepStates','Choose from file'},'Callback',{@OverlayDisplay},'Value',1);
label(panel,place(3,4,0.00,0.32),'Frequencies');
button(panel,place(3,4,0.32,0.34),'Fewer','Show fewer frequencies (F, then down arrow)','freqdown');
button(panel,place(3,4,0.66,0.34),'More','Show higher frequencies (F, then up arrow)','frequp');
label(panel,place(4,4,0.00,0.32),'Colours');
maps = {'jet','parula'};
if exist('turbo','file')
    maps = {'jet','turbo','parula'};
end
FO.colormapDisp = uicontrol('Parent',panel,'Style','popupmenu','Units','normalized','Position',place(4,4,0.32,0.68), ...
    'String',maps,'Value',1,'Tooltip','Colours of the spectrograms','Callback',@(list,~) changeColormap(list));

% One group for each spectrogram: whether it is shown, its channel, its colours
for view = 1:nViews
    panel = newGroup(sprintf('Spectrogram %d',view),72);
    FO.viewBox{view} = uicontrol('Parent',panel,'Style','checkbox','Units','normalized','Position',place(1,2,0.00,0.27), ...
        'String','Show','Value',1,'Tooltip','Show this spectrogram and its LFP','Callback',@(box,~) toggleView(box,view), ...
        'KeyReleaseFcn',@(~,e) DefKey(fig,e));
    label(panel,place(1,2,0.28,0.24),'Channel');
    FO.channelBox{view} = uicontrol('Parent',panel,'Style','edit','Units','normalized','Position',place(1,2,0.52,0.18), ...
        'String',int2str(FO.Chs(view)),'Tooltip','The channel shown: type another to change it', ...
        'Callback',@(box,~) changeChannel(box,view));
    uicontrol('Parent',panel,'Style','pushbutton','Units','normalized','Position',place(1,2,0.72,0.28),'String','Pick...', ...
        'Tooltip','Delta power, theta power and spectrum slope of every channel, to pick a channel from', ...
        'Callback',@(~,~) channelOverview(fig,view),'KeyReleaseFcn',@(~,e) DefKey(fig,e));
    label(panel,place(2,2,0.00,0.28),'Colour scale');
    uicontrol('Parent',panel,'Style','pushbutton','Units','normalized','Position',place(2,2,0.28,0.24),'String','Darker', ...
        'Tooltip',sprintf('Darker spectrogram %d',view),'Callback',@(~,~) brightenView(fig,view,0.1),'KeyReleaseFcn',@(~,e) DefKey(fig,e));
    uicontrol('Parent',panel,'Style','pushbutton','Units','normalized','Position',place(2,2,0.52,0.24),'String','Brighter', ...
        'Tooltip',sprintf('Brighter spectrogram %d',view),'Callback',@(~,~) brightenView(fig,view,-0.1),'KeyReleaseFcn',@(~,e) DefKey(fig,e));
    uicontrol('Parent',panel,'Style','pushbutton','Units','normalized','Position',place(2,2,0.76,0.24),'String','Auto', ...
        'Tooltip',sprintf('Colour scale of spectrogram %d from its values',view),'Callback',@(~,~) brightenView(fig,view,NaN),'KeyReleaseFcn',@(~,e) DefKey(fig,e));
end

% The LFP panels
panel = newGroup('LFP',44);
FO.updateEegOnClickCheckbox = uicontrol('Parent',panel,'Style','checkbox','Units','normalized','Position',place(1,1,0,1), ...
    'String','Show the LFP around the active time','Value',FO.EegUpdateBoolean, ...
    'Tooltip','Show the LFP panels; without them the other plots take their room. Their length is set under the plots (- and =)', ...
    'Callback',{@ToggleUpdateEeg},'KeyReleaseFcn',@(~,e) DefKey(fig,e));

%% Other data of the session, shown under the motion signal. These tables share
% the height that the groups above leave; a table without rows is left out
items = availableTraces(FO);
table = @(panel,tag,columns,formats,editable,widths,tip) uitable('Parent',panel,'Units','normalized','Position',[0 0 1 1], ...
    'Tag',tag,'ColumnName',columns,'ColumnFormat',formats,'ColumnEditable',editable,'ColumnWidth',widths, ...
    'RowName',[],'Tooltip',tip,'CellEditCallback',@traceTableEdited);
if webFigure %the names of the columns are bold there
    widths = {{14 70 48 88 68},{14 110 52 56 54},{14 220 52}};
else %with room for the scrollbar of the table
    widths = {{14 78 40 74 54},{14 104 44 50 48},{14 196 50}};
end

panel = newGroup('Time series (*.timeseries.mat)',-1*~isempty(items.timeseries));
FO.tsTable = table(panel,'timeseries',{'','Name','Show','Range','Custom'}, ...
    {'char','char','logical',{'Full trace','Window','Custom'},'char'},[false false true true true],widths{1}, ...
    sprintf(['Show: the trace in a panel under the motion signal.\nRange: its limits from the whole trace, from what the ', ...
    'window shows, or as typed under Custom (for example 0 40).']));
rows = cell(numel(items.timeseries),5);
for row = 1:numel(items.timeseries)
    rows(row,:) = {'',items.timeseries{row},false,'Full trace',''};
end
fillTraceTable(FO.tsTable,rows,webFigure);

panel = newGroup('Events (*.events.mat)',-1.3*~isempty(items.events));
FO.evTable = table(panel,'events',{'','Name','Show','Active','Below'}, ...
    {'char','char','logical','logical','logical'},[false false true true true],widths{2}, ...
    sprintf(['Show: a line over the spectrograms at each event.\nActive: Next and Previous (N and P) step through these ', ...
    'events.\nBelow: a panel under the motion signal with the events and their rate.']));
rows = cell(numel(items.events),5);
for row = 1:numel(items.events)
    rows(row,:) = {'',items.events{row},false,false,false};
end
fillTraceTable(FO.evTable,rows,webFigure);

panel = newGroup('Other traces',-1.1);
FO.otherTable = table(panel,'other',{'','Name','Show'},{'char','char','logical'},[false false true],widths{3}, ...
    'Show: the trace in a panel under the motion signal.');
rows = cell(numel(items.other),3);
for row = 1:numel(items.other)
    rows(row,:) = {'',items.other{row},false};
end
fillTraceTable(FO.otherTable,rows,webFigure);

%% The bar under the plots: the time, the lengths of the two views, and a scrollbar
bar = FO.bottomBar;
barText = @(x,w,string,varargin) uicontrol('Parent',bar,'Style','text','Units','pixels','Position',[x 3 w 17], ...
    'String',string,'HorizontalAlignment','left',varargin{:});
barText(8,32,'Time');
FO.timeDisp = barText(42,68,'','FontWeight','bold','Tooltip','The active time: the last click, where the LFP is shown');
FO.gotosecondbox = uicontrol('Parent',bar,'Style','edit','Units','pixels','Position',[112 2 76 22], ...
    'Tooltip','The active time in seconds: type a time to go there','Callback',@goToSecond);
barText(200,66,'Window (s)');
FO.xlimbox = uicontrol('Parent',bar,'Style','edit','Units','pixels','Position',[266 2 60 22], ...
    'Tooltip','Seconds shown in the spectrograms','Callback',{@changeXlim},'String',int2str(round(diff(FO.lims))));
barText(346,56,'LFP (s)');
FO.eegDisplayWidthBox = uicontrol('Parent',bar,'Style','edit','Units','pixels','Position',[406 2 46 22], ...
    'Tooltip','Seconds shown in the LFP panels (- and =)','String',num2str(FO.eegDisplaySeconds),'Callback',{@changeEEGDisplaySeconds});
FO.viewSlider = uicontrol('Parent',bar,'Style','slider','Units','pixels','Position',[464 3 200 20], ...
    'Min',0,'Max',1,'Value',0,'Enable','off','Tooltip','Where the view is in the recording: drag to move it', ...
    'Callback',@(slider,~) moveSlider(slider));
% What is under the pointer; what is being done, and messages
FO.pointerDisp = barText(680,150,'','Tooltip','Under the pointer: the time, the frequency in a spectrogram, and the state');
FO.actionDisp = barText(840,300,'','Tooltip','The last message');
% The groups are scrolled when the window is too low for them
scroller = uicontrol('Parent',FO.leftPanel,'Style','slider','Units','pixels','Position',[width-13 1 14 100],'Visible','off', ...
    'Min',0,'Max',1,'Value',1,'Tooltip','Scroll the controls','Callback',@(slider,~) scrollSidebar(fig,get(slider,'Max')-get(slider,'Value')));

FO.controls = controls;
FO.webFigure = webFigure;
panels = getappdata(fig,'SleepScopePanels');
panels.slider = FO.viewSlider;
panels.status = FO.actionDisp;
panels.pointer = FO.pointerDisp;
panels.scroller = scroller;
panels.scroll = 0; %pixels that the groups are moved up by
panels.groups = groups;
panels.heights = heights;
panels.tables = [FO.tsTable, FO.evTable, FO.otherTable];
panels.tableWidths = get(panels.tables,'ColumnWidth'); %at the width that the panel starts with
panels.startWidth = FO.controlWidth;
setappdata(fig,'SleepScopePanels',panels);
placePanels(fig);
end


function placePanels(fig,~)
% The panel of controls is on the left, its groups from the top. Its width is
% changed by dragging the strip at its right. The plots take the rest of the
% window, with a strip above them that says what the mouse does, and the bar
% under them.
panels = getappdata(fig,'SleepScopePanels');
if isempty(panels) || ~isgraphics(panels.left)
    return
end
window = getpixelposition(fig);
barHeight = 26;
topHeight = 26;
plotsLeft = panels.width + panels.dividerWidth;
plotsWidth = max(window(3)-plotsLeft,10);
set(panels.left,'Position',[1 1 panels.width window(4)]);
set(panels.divider,'Position',[panels.width+1 1 panels.dividerWidth window(4)]);
set(panels.plots,'Position',[plotsLeft+1 barHeight+1 plotsWidth max(window(4)-barHeight-topHeight,10)]);
set(panels.bar,'Position',[plotsLeft+1 1 plotsWidth barHeight]);
set(panels.top,'Position',[plotsLeft+1 max(window(4)-topHeight,1)+1 plotsWidth topHeight]);
set(panels.mode,'Position',[0.06*plotsWidth 3 0.915*plotsWidth 20]); %as wide as the plots
% In a window of another height the plots are placed anew: the state bar keeps its height
FO = guidata(fig);
if isstruct(FO) && isfield(FO,'timeLines') && (~isfield(panels,'plotsHeight') || panels.plotsHeight ~= window(4))
    panels.plotsHeight = window(4);
    setappdata(fig,'SleepScopePanels',panels);
    FO = applyLayout(FO);
    guidata(fig,FO);
end
if isfield(panels,'groups')
    % The scrollbar takes what the other things leave: what is under the pointer
    % and the message are at the right
    pointerWidth = 150;
    statusWidth = min(420,max(plotsWidth-464-60-pointerWidth-24,60));
    set(panels.slider,'Position',[464 3 max(plotsWidth-464-statusWidth-pointerWidth-24,20) 20]);
    set(panels.pointer,'Position',[plotsWidth-statusWidth-pointerWidth-12 3 pointerWidth 17]);
    set(panels.status,'Position',[plotsWidth-statusWidth-4 3 statusWidth 17]);
    % The groups from the top: those of a set height, and the others share the
    % rest. In a window too low for them they are scrolled.
    heights = panels.heights;
    flexible = heights < 0;
    smallest = 60; %of a group that shares the rest
    overflow = max(sum(heights(~flexible)) + smallest*nnz(flexible) + 4 - window(4), 0);
    barWidth = 0;
    if overflow > 0
        barWidth = 14;
        panels.scroll = min(max(panels.scroll,0),overflow);
        step = min(40/overflow,1);
        set(panels.scroller,'Visible','on','Position',[panels.width-barWidth+1 1 barWidth window(4)], ...
            'Min',0,'Max',overflow,'Value',overflow-panels.scroll,'SliderStep',[step max(step,min(window(4)/overflow,1))]);
    else
        panels.scroll = 0;
        set(panels.scroller,'Visible','off');
    end
    setappdata(fig,'SleepScopePanels',panels);
    rest = max(window(4) - 4 - sum(heights(~flexible)), smallest*nnz(flexible));
    heights(flexible) = rest*heights(flexible)/sum(heights(flexible));
    top = window(4) - 2 + panels.scroll;
    for index = 1:numel(panels.groups)
        if heights(index) == 0
            continue
        end
        set(panels.groups(index),'Position',[3 top-heights(index)+1 panels.width-6-barWidth heights(index)-2]);
        top = top - heights(index);
    end
    % The state buttons may have another width: their colours fill them
    FO = guidata(fig);
    if isstruct(FO) && isfield(FO,'controls') && isfield(FO,'webFigure')
        paintStateButtons(FO.controls.states,FO.webFigure);
    end
    % The names in the tables take what a wider panel gives
    for index = 1:numel(panels.tables)
        widths = panels.tableWidths{index};
        widths{2} = max(widths{2} + panels.width - panels.startWidth - barWidth, 40);
        if ~isequal(get(panels.tables(index),'ColumnWidth'),widths)
            set(panels.tables(index),'ColumnWidth',widths);
        end
    end
end
end


function scrollSidebar(fig,offset)
% Moves the groups of controls up by a number of pixels, as far as they go
panels = getappdata(fig,'SleepScopePanels');
panels.scroll = offset;
setappdata(fig,'SleepScopePanels',panels);
placePanels(fig);
end


function moveSlider(slider)
% The scrollbar under the plots: its value is the start of the view
FO = guidata(slider);
view = get(FO.sax{1}, 'XLim');
FO = setView(FO,get(slider,'Value') + [0 diff(view)]); %the active time stays where it is
FO = UpdateGUI(FO);
guidata(FO.fig, FO);
end


function clock = clockText(seconds)
% A time as h:mm:ss
whole = floor(seconds);
clock = sprintf('%d:%02d:%02d',floor(whole/3600),floor(mod(whole,3600)/60),mod(whole,60));
end


function c = pointerInPlots(FO)
% Where the pointer is in the panel of the plots: 0 to 1 from left to right and
% from bottom to top
window = getpixelposition(FO.fig);
plots = getpixelposition(FO.plotPanel);
c = get(FO.fig, 'CurrentPoint').*window(3:4); %the window has normalized units
c = (c - plots(1:2))./plots(3:4);
end


function updateControls(FO)
% The buttons of a mode are pressed while their mode is on
if ~isfield(FO,'controls')
    return
end
adding = strcmp(FO.currAction,'Add');
for index = 1:6
    set(FO.controls.states(index),'Value',adding && FO.currentState == mod(index,6));
end
set(FO.controls.eventAdd,'Value',strcmp(FO.currAction,'AddEvent'));
set(FO.controls.eventDelete,'Value',strcmp(FO.currAction,'DeleteEvent'));
paintStateButtons(FO.controls.states,FO.webFigure);
end



function showHelp(FO)
% The help window. It stays open beside the editor.
helpFig = findall(groot,'Type','figure','Tag','SleepScopeHelp');
if ~isempty(helpFig)
    figure(helpFig(1));
    return
end
helpFig = figure('Position', [300    30   600   860], 'MenuBar', 'none', 'ToolBar', 'none', 'NumberTitle', 'off', ...
    'Name', 'SleepScope help', 'Tag', 'SleepScopeHelp');
setappdata(helpFig,'SleepScopeEditor',FO.fig);
a = annotation(helpFig,'textbox', 'Units', 'normalized');
set(a, 'Position', [0.025 0.02 0.95 0.97], 'EdgeColor', 'none');
set(a, 'String', {'\fontsize{14}\bfSleepScope\fontsize{10}\rm'...
    ' '...
    'Every key below also has a button in the panel on the left. The strip above the plots says what'...
    'the mouse does now; messages are written at the right of the bar under the plots.'...
    ' '...
    '\bfMouse\rm'...
    '''\bfClick\rm''-- Center the view on the click.'...
    '''\bfDouble click\rm''-- Show the whole recording again.'...
    '''\bfClick-and-hold\rm''-- Drag the view (the spectrograms or the LFP, whichever is under the'...
    '        pointer).'...
    '''\bfScroll wheel\rm''-- Zoom in or out; the time under the pointer stays where it is. Over the LFP:'...
    '        show more or less time.'...
    '''\bfClick in the state bar\rm''-- Select the epoch under the pointer; then press 0-5 to give it'...
    '        that state (with ''Clickable State Display'' checked).'...
    '''\bfDrag the strip beside the controls\rm''-- Make the panel of controls wider or narrower.'...
    ' '...
    '\bfStates\rm'...
    '\bf''1'', ''2'', ''3'', ''4'' or ''5''\rm-- Add a state: the first click sets one bound, the second click'...
    '        the other, or drag over it. 1 Wake, 2 Drowsy/Light, 3 NREM, 4 Microarousal, 5 REM.'...
    '\bf''0''\rm-- Remove states in the same way.'...
    '\bf''C''\rm or \bfEsc\rm-- Cancel what was started.'...
    '\bf''U''\rm-- Undo.   \bf''Y''\rm-- Redo.'...
    ' '...
    '\bfView\rm'...
    '\bfLeft\rm and \bfright arrow\rm-- Move the view. With \bfShift\rm: the active time, one second.'...
    'Moving or zooming the view leaves the active time where it is: it changes when a time is'...
    'pointed at (a click, a step of a second, the time box, a change of state, an event).'...
    '\bf''R''\rm-- Show the whole recording.'...
    '\bf'',''\rm and \bf''.''\rm-- Go to the previous and the next change of state.'...
    '\bfUp\rm and \bfdown arrow\rm-- Brighter and darker spectrograms.'...
    '\bf''F''\rm-- Frequency range on and off: up and down arrow then show more or fewer frequencies.'...
    '\bf''-''\rm and \bf''=''\rm-- Less and more time in the LFP panels.'...
    ' '...
    '\bfEvents\rm (of the number chosen under ''Event #'')'...
    '\bf''E''\rm-- Add an event: click its time.'...
    '\bf''D''\rm-- Delete an event: click it.'...
    '\bf''N''\rm and \bf''P''\rm-- Go to the next and the previous event.'...
    ' '...
    '\bfFiles\rm'...
    '\bf''S''\rm-- Save the states and the events to basename.SleepState.states.mat. The summary'...
    '        figures of the scoring are made when the window is closed.'...
    '\bf''L''\rm-- Load states from another file.'...
    '\bf''K''\rm-- State space: the seconds as points in the plane of two signals. Give states by drawing'...
    '        a polygon around points, or by clustering; both are undone with U.'...
    '\bf''A''\rm-- Thresholds of the automatic scoring. Drag a red line there, click in a histogram or'...
    '        type a value: the states are scored again at once, and U undoes it. The dashed line of a'...
    '        scoring trace in this window is the same threshold, and can be dragged as well.'...
    ' '...
    '\bfOther things\rm'...
    'Under the pointer: its time, the frequency in a spectrogram and the state are written in the bar.'...
    'Each spectrogram has a group in the panel: show or hide it, type another channel or pick one'...
    'from the delta power, theta power and spectrum slope of all channels, and set its colour scale.'...
    'The tables at the bottom of the panel show other data of the session under the motion signal:'...
    'time series (Range: limits from the whole trace, from the window, or typed under Custom as'...
    '''0 40''), events (Show: lines over the spectrograms; Active: N and P step through them; Below:'...
    'their rate in a panel), and the theta/delta ratio, firing rate, behaviour, states and manipulations.'...
    'The bar under the plots sets the time, the length of the window and of the LFP, and its scrollbar'...
    'moves the view through the recording. Untick the box of the LFP group to hide the LFP panels.'...
    'What the window shows is remembered for the next time the session is opened.'
    });
end



function fig = editorFigure(newEditor)
% The SleepScope window that the running callback belongs to. Callbacks of the
% windows it opens (thresholds, overlay choice, load) lead back to it through
% their 'SleepScopeEditor' application data. Outside a callback it is the editor
% that was opened last.
persistent latest
if nargin
    latest = newEditor;
end
fig = gcbf;
if ~isempty(fig) && isappdata(fig,'SleepScopeEditor')
    fig = getappdata(fig,'SleepScopeEditor');
end
if isempty(fig) || ~isgraphics(fig) || ~strcmp(get(fig,'Tag'),'StateEditorMaster')
    fig = latest;
end
if isempty(fig) || ~isgraphics(fig)
    fig = findobj(groot,'Type','figure','Tag','StateEditorMaster');
    if numel(fig) > 1
        fig = fig(1);
    end
end
end
