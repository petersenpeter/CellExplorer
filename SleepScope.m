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
%
% FILES
%   basename.SleepState.states.mat  the states: read at start, written on save
%   basename.eegstates.mat          spectrograms, motion signal and channels shown
%   basename.RawEEG.eegstates.mat   the LFP shown, when exported from the window
%
% Channels are numbered from 1, as in the session struct. basename.eegstates.mat
% also keeps them numbered from 0 (field Chs), as Buzcode's TheStateEditor
% wrote and reads them.
%
% From Buzcode, where this is TheStateEditor: created by Andres Grosmark at
% Gyuri Buzsaki's lab, 12/2012, with improvements by Brendon Watson and Dan
% Levenstein. Adapted to CellExplorer and its session metadata.

%% Inputs
args = varargin;
session = [];
basepath = '';
optionNames = {'session','basepath','basename','channels','motion','motionchannels','lfp','portable','showgui'};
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
if exist(statesInfoFile,'file')
    stored = load(statesInfoFile);
    StateInfo = stored.StateInfo;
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
        save(statesInfoFile, 'StateInfo');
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
states = statesFromFile(FO,StateInfo.fspec{1}.to);

if eegFS>FO.downsampleGoal
    FO.downsample = round(eegFS/FO.downsampleGoal);
else
    FO.downsample = 1;
end
FO.Chs = channels(:);
FO.Events = eventsFromFile(FO);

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


function states = statesFromFile(FO,timevector,filename)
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
FO.eegFS = eegFS;
FO.overlayLines = {};
FO.madeChanges = 0;
FO.spanToReset = [];
FO.CurrEventLines = {};
FO.Transitions = [];
FO.viewShown = true(1,nCh); %a spectrogram and its LFP can be hidden
FO.traceAxes = {}; %panels of more signals of the session, see drawTraces
FO.tracesShown = {};
if ~isfield(FO,'Events') %events saved with the states are handed in
    FO.Events = zeros(0,2);
end

%% The window
posvar = get(0,'Screensize');
posvar(1) = 20;
posvar(2) = 20;
posvar(3) = posvar(3)-100;
posvar(4) = posvar(4)-100;
FO.fig = figure('KeyReleaseFcn', @DefKey, 'Position', posvar, 'MenuBar', 'none', 'ToolBar', 'none');
set(FO.fig, 'numbertitle', 'off', 'name', ['States: ', FO.baseName]);
set(FO.fig,'WindowButtonDownFcn', {@MouseClick}, 'WindowButtonUpFcn', {@unMouseClick}, 'Units', 'normalized');
%With a motion function the pointer position is kept up to date while dragging
set(FO.fig, 'WindowButtonMotionFcn', @(~,~) [], 'WindowScrollWheelFcn', {@MouseScroll});
setappdata(FO.fig,'isClicking',false);
set(FO.fig, 'CloseRequestFcn', {@CloseDialog});
set(FO.fig, 'Tag', 'StateEditorMaster');
editorFigure(FO.fig);
%The controls are in a panel on the left, as in NeuroScope2; the plots fill the rest
FO.controlWidth = 270;
FO.leftPanel = uipanel('Parent',FO.fig,'Units','pixels','BorderType','none');
FO.plotPanel = uipanel('Parent',FO.fig,'Units','pixels','BorderType','none');
FO.bottomBar = uipanel('Parent',FO.fig,'Units','pixels','BorderType','none'); %time, window and a scrollbar, under the plots
setappdata(FO.fig,'SleepScopePanels',struct('left',FO.leftPanel,'plots',FO.plotPanel,'bar',FO.bottomBar,'width',FO.controlWidth));
placePanels(FO.fig);
set(FO.fig,'SizeChangedFcn',@placePanels);

%% The spectrograms as they are shown: fewer frequency bins, smoothed over time
FO.resolution = 0.5;
FO.specBin = round(sum(f{1}.fo >= 2 & f{1}.fo <= 4)/(2./FO.resolution));
FO.originalFO = f{1}.fo;
FO.to = f{1}.to;
FO.lims = [min(FO.to), max(FO.to)];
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
colors.states{4} = reshape([19, 166, 50], [1, 1, 3])/255;%green/Intermediate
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
ylabel('State');
set(FO.ilab, 'HitTest', 'off');
set(FO.lax, 'YTick', [1, 2, 3, 4, 5], 'YTickLabel', (1:5), 'XTick', []);

% Spectrograms, with a line at the time that the LFP shows
for i = 1:nCh
    FO.sax{i} = axes('Parent', FO.plotPanel);
    FO.iSpec{i} = imagesc(FO.to, FO.fo(FO.fo <= FO.maxFreq), FO.spec{i}(:, FO.fo <= FO.maxFreq)');
    colormap(FO.sax{i},'jet');
    ylabel('Freq. (Hz)');
    set(FO.iSpec{i}, 'HitTest', 'off');
    set(FO.sax{i}, 'YDir', 'normal', 'XTick', [],'xticklabels',[]);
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

% LFP of each channel, with its channel at the right
for i = 1:nCh
    eegX = (1:length(FO.eeg{i}))/(FO.eegFS/FO.downsample);
    FO.eax{i} = axes('Parent', FO.plotPanel);
    FO.Eplot{i} = plot(eegX(eegX >= 0 & eegX <= 120), FO.eeg{i}(eegX >= 0 & eegX <= 120), 'y');
    set(FO.Eplot{i}, 'HitTest', 'off');
    set(FO.eax{i}, 'Color', [0 0 0], 'XColor', 'b');
    ylabel('LFP');
    FO.eegChLabel{i} = text(FO.eax{i}, 0.995, 0.93, sprintf('Ch %d',FO.Chs(i)), 'Units', 'normalized', 'Color', 'r', ...
        'FontWeight', 'bold', 'HorizontalAlignment', 'right', 'VerticalAlignment', 'top', 'HitTest', 'off');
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
FO.timeLabelLine = FO.timeLines(end); %the one in the motion panel says the time
set(FO.timeLabelLine, 'LabelOrientation', 'horizontal', 'LabelVerticalAlignment', 'top', 'FontWeight', 'bold');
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
guidata(FO.fig, FO);

end


function position = plotPositions(nShown,nTraces)
% Places of the plots in their panel (0 to 1), for a number of spectrograms
% shown and a number of traces under the motion signal
left = 0.06; width = 0.915;
position.lax = [left 0.945 width 0.045];
% LFP panels at the bottom
gap = 0.004; top = 0.185; bottom = 0.04;
height = (top - bottom - gap*(nShown-1))/nShown;
for q = 1:nShown
    position.eax{q} = [left, top - q*height - (q-1)*gap, width, height];
end
% Above them the traces, and above those the motion signal
gap = 0.006; bottom = 0.215;
height = min(0.07, (0.36 - gap*nTraces)/(nTraces+1));
for q = 1:nTraces
    position.traces{q} = [left, bottom + (nTraces-q)*(height+gap), width, height];
end
if nTraces == 0
    position.traces = {};
end
position.MP = [left, bottom + nTraces*(height+gap), width, height];
% The spectrograms take the rest
gap = 0.006; top = 0.935; bottom = position.MP(2) + height + 0.015;
height = (top - bottom - gap*(nShown-1))/nShown;
for q = 1:nShown
    position.sax{q} = [left, top - q*height - (q-1)*gap, width, height];
end
end


function FO = applyLayout(FO)
% Places the plots. The spectrograms and LFP panels that are shown share the
% room; those that are hidden are moved out of sight.
shown = find(FO.viewShown);
nTraces = numel(FO.traceAxes);
position = plotPositions(numel(shown),nTraces);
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
FO.yplotLFPLims = cell2mat(cellfun(edges,position.eax(:),'UniformOutput',false));
end


function names = availableTraces(FO)
% What can be shown as a trace: the theta/delta ratio of the spectrograms, and
% the other data of the session that CellExplorer keeps in its folder (found
% as NeuroScope2 finds it)
names = {'Theta/delta ratio'};
found = struct();
try %#ok<TRYNC>  a folder that cannot be listed has no traces
    found = detectCellExplorerFiles(FO.basePath,FO.baseName);
end
if ~isstruct(found)
    found = struct();
end
kinds = {'timeseries','events','states','manipulation'};
for k = 1:numel(kinds)
    if isfield(found,kinds{k})
        list = cellstr(found.(kinds{k}));
        list = setdiff(list(:)',{'SleepState','SleepStateEpisodes'},'stable'); %shown in the state bar
        names = [names, strcat(kinds{k},{': '},list)]; %#ok<AGROW>
    end
end
if exist(sessionFile(FO,'.spikes.cellinfo.mat'),'file')
    names{end+1} = 'Population firing rate';
end
end


function trace = loadTrace(FO,name)
% The data of a trace, at the seconds of the spectrograms.
%   .label      text beside its panel
%   .y          [seconds x lines] values, for lines
%   .marks      times to mark with a tick (events)
%   .intervals  for states: a struct array with .name and .times [n x 2]
edges = [FO.to(:); FO.to(end)+1];
trace = struct('name',name,'label',name,'y',[],'marks',[],'intervals',[],'lineNames',{{}});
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


function selectTraces(list)
% The list of traces: those selected are shown, each in a panel of its own
FO = guidata(list);
names = get(list,'String');
wanted = names(get(list,'Value'));
cache = getappdata(FO.fig,'traceData');
if isempty(cache)
    cache = struct('name',{},'trace',{});
end
kept = {};
for k = 1:numel(wanted)
    if ~strcmp(wanted{k},'Theta/delta ratio') && ~any(strcmp({cache.name},wanted{k}))
        FO = setStatus(FO,['Loading ',wanted{k},'...']);
        set(FO.fig,'Pointer','watch');
        drawnow
        try
            cache(end+1) = struct('name',wanted{k},'trace',loadTrace(FO,wanted{k})); %#ok<AGROW>
        catch problem
            FO = setStatus(FO,['Not shown: ',problem.message]);
            continue
        end
        FO = setStatus(FO,'');
    end
    kept{end+1} = wanted{k}; %#ok<AGROW>
end
setappdata(FO.fig,'traceData',cache);
set(list,'Value',find(ismember(names,kept)));
FO.tracesShown = names(ismember(names,kept))'; %in the order of the list
FO = drawTraces(FO);
FO = UpdateGUI(FO);
guidata(FO.fig, FO);
end


function FO = drawTraces(FO)
% Draws the panels of the traces that are shown, anew
view = get(FO.sax{1}, 'XLim');
for q = 1:numel(FO.traceAxes)
    FO.timeLines(ismember(FO.timeLines,findall(FO.traceAxes{q}))) = [];
    delete(FO.traceAxes{q});
end
FO.traceAxes = {};
cache = getappdata(FO.fig,'traceData');
colours = lines(7);
for q = 1:numel(FO.tracesShown)
    name = FO.tracesShown{q};
    if strcmp(name,'Theta/delta ratio')
        trace = loadTrace(FO,name); %follows the channels and the smoothing
    else
        trace = cache(strcmp({cache.name},name)).trace;
    end
    ax = axes('Parent', FO.plotPanel, 'XTick', []);
    hold(ax,'on');
    if ~isempty(trace.intervals) %bars, one row for each kind of interval
        for k = 1:numel(trace.intervals)
            times = trace.intervals(k).times;
            x = [times, nan(size(times,1),1)]';
            plot(ax, x(:), k*ones(numel(x),1), '-', 'Color', colours(mod(k-1,7)+1,:), 'LineWidth', 5, 'HitTest', 'off');
        end
        set(ax, 'YLim', [0.4 numel(trace.intervals)+0.6], 'YDir', 'reverse', 'YTick', 1:numel(trace.intervals), ...
            'YTickLabel', strrep({trace.intervals.name},'_',' '));
    else
        for k = 1:size(trace.y,2)
            plot(ax, FO.to(:), trace.y(:,k), '-', 'Color', colours(mod(k-1,7)+1,:), 'HitTest', 'off');
            if numel(trace.lineNames) >= k
                text(ax, 0.005+0.05*(k-1), 0.93, trace.lineNames{k}, 'Units', 'normalized', 'Color', colours(mod(k-1,7)+1,:), ...
                    'FontWeight', 'bold', 'VerticalAlignment', 'top', 'HitTest', 'off');
            end
        end
        limits = [min(trace.y(:)), max(trace.y(:))];
        if all(isfinite(limits)) && limits(2) > limits(1)
            if ~isempty(trace.marks) %a tick above the rate for each event
                top = limits(2) + 0.12*diff(limits);
                plot(ax, trace.marks, top*ones(size(trace.marks)), '|', 'Color', [0.85 0.1 0.85], 'MarkerSize', 5, 'HitTest', 'off');
                limits(2) = limits(2) + 0.2*diff(limits);
            end
            set(ax, 'YLim', limits, 'YTick', limits(1) + [0.2 0.8]*diff(limits)); %two numbers, clear of the panels above and below
            try %#ok<TRYNC>
                ytickformat(ax,'%.3g');
            end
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
FO = setView(FO,view);
if isfield(FO,'activeTime')
    FO = markTime(FO,FO.activeTime);
end
end


function [binned,fo] = binSpectrogram(FO,fspec)
% Averages neighbouring frequencies of a spectrogram: FO.specBin of them a bin
binned = [];
fo = [];
for i = 1:FO.specBin:(size(fspec.spec, 2) - FO.specBin)
    binned = [binned, mean(fspec.spec(:, i:(i + FO.specBin - 1), :), 2)]; %#ok<AGROW>
    fo = [fo; mean(fspec.fo(i:(i + FO.specBin - 1)))]; %#ok<AGROW>
end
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
caxis(FO.sax{view}, caxis(FO.sax{view}) + delta);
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
    save(file,'StateInfo');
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
set(FO.eegChLabel{view},'String',sprintf('Ch %d',channel));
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
% 'Pick' of a spectrogram: delta power, theta power and the slope of the power
% spectrum of every channel, to choose a channel from. A click on a channel
% shows it in that spectrogram.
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
nChannels = numel(spectra.channels);
order = [];
groupEnds = [];
try %#ok<TRYNC>  a session without electrode groups: in the order of the file
    groups = FO.session.extracellular.electrodeGroups.channels;
    for g = 1:numel(groups)
        order = [order, groups{g}(:)']; %#ok<AGROW>
        groupEnds(end+1) = numel(order); %#ok<AGROW>
    end
end
order = order(ismember(order,spectra.channels));
[~,first] = unique(order,'stable');
order = order(sort(first));
order = [order, setdiff(spectra.channels,order,'stable')];
[~,column] = ismember(order,spectra.channels);
bad = ismember(order,get_bad_channels(FO.session));

window = findall(groot,'Type','figure','Tag','SleepScopeChannels');
if isempty(window)
    window = figure('Tag','SleepScopeChannels','NumberTitle','off','MenuBar','none','ToolBar','none', ...
        'Position',[120 120 900 620]);
else
    window = window(1);
    clf(window);
    figure(window);
end
set(window,'Name',['Channels: ', FO.baseName]);
setappdata(window,'SleepScopeEditor',fig);

values = {10*log10(spectra.delta(column)), 10*log10(spectra.theta(column)), spectra.slope(column)};
labels = {'Delta power, 1-4 Hz (dB)','Theta power, 5-10 Hz (dB)','Slope of the spectrum, 4-90 Hz'};
step = max(1,round(nChannels/32));
for row = 1:3
    ax = subplot(3,1,row,'Parent',window);
    hold(ax,'on');
    plot(ax,1:nChannels,values{row},'.-k','MarkerSize',10,'HitTest','off');
    if any(bad)
        plot(ax,find(bad),values{row}(bad),'x','Color',[0.6 0.6 0.6],'MarkerSize',9,'LineWidth',1.5,'HitTest','off');
    end
    for g = 1:numel(groupEnds)-1 %between electrode groups
        xline(ax,groupEnds(g)+0.5,':','Color',[0.6 0.6 0.6],'HitTest','off');
    end
    for shown = 1:FO.nCh %the channels of the spectrograms
        at = find(order == FO.Chs(shown),1);
        if ~isempty(at)
            ink = [0.8 0.1 0.1];
            if shown ~= view
                ink = [0.2 0.4 0.8];
            end
            xline(ax,at,'-',sprintf('%d',shown),'Color',ink,'LineWidth',1.5,'HitTest','off','LabelOrientation','horizontal');
        end
    end
    set(ax,'XLim',[0.5 nChannels+0.5],'XTick',1:step:nChannels,'XTickLabel',order(1:step:nChannels),'Box','off', ...
        'ButtonDownFcn',@(~,~) pickFromOverview(ax,fig,view,order));
    ylabel(ax,labels{row});
    if row == 1
        title(ax,sprintf('Click a channel to show it in spectrogram %d (red). Channels in the order of their electrode groups',view),'FontWeight','normal');
    elseif row == 3
        xlabel(ax,'Channel');
    end
end
end


function pickFromOverview(ax,fig,view,order)
% A click in the overview of the channels
point = get(ax,'CurrentPoint');
index = min(max(round(point(1,1)),1),numel(order));
showChannel(fig,view,order(index));
if isgraphics(ax)
    channelOverview(fig,view); %marks the new channel
end
end


function showChannel(fig,view,channel)
% Shows a channel in a spectrogram, as when typed into its box
FO = guidata(fig);
set(FO.channelBox{view},'String',int2str(channel));
changeChannel(FO.channelBox{view},view);
end


function FO = markTime(FO,time)
% Marks the active time in every panel and says it in the motion panel
set(FO.timeLines, 'Value', time);
set(FO.timeLabelLine, 'Label', timeText(time));
FO.activeTime = time;
end


function text = timeText(seconds)
% A time as seconds and as h:mm:ss
whole = floor(seconds);
text = sprintf('%s s  (%s)',num2str(seconds,7),clockText(whole));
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
        FO = moveView(FO,0.15);
    case 'leftarrow'
        FO = moveView(FO,-0.15);
    case 'r'
        FO = setView(FO,FO.lims);
    case 'z'
        if strcmpi(FO.currAction, 'Zoom')
            FO = leaveMode(FO);
        else
            FO.currAction = 'Zoom';
        end
    case 'f'
        if strcmpi(FO.currAction, 'FreqResize')
            FO = leaveMode(FO);
        else
            FO.currAction = 'FreqResize';
        end
    case {'0','1','2','3','4','5'}
        FO.currentState = str2double(key);
        FO.currAction = 'Add';
        FO = setStatus(FO,['Add State ',key]);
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
% Back from zooming, frequency scaling or an event mode: to adding a state
% when its first bound is set, otherwise to browsing
if isempty(FO.startLocation)
    FO.currAction = 'Browse';
else
    FO.currAction = 'Add';
end
end


function FO = setStatus(FO,text)
% A short message in the title of the window; it does not have to be answered
name = ['States: ', FO.baseName];
if ~isempty(text)
    name = [name, ' - ', text];
end
set(FO.fig, 'Name', name);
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
end


function FO = moveView(FO,fraction)
% Moves the view by a fraction of its width, with the LFP when that is shown
xl = get(FO.sax{1}, 'XLim');
FO = setView(FO,xl + fraction*diff(xl));
if FO.EegUpdateBoolean
    FO = updateEEG(FO);
end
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
% Draws the LFP around a time (default: the middle of the view)
eeg = getappdata(FO.fig,'eeg');
eegX = (1:length(eeg{1}))/(FO.eegFS/FO.downsample);
if isempty(varargin)
    pos = mean(get(FO.sax{1}, 'XLim'));
else
    pos = varargin{1};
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


function busy = alreadyHandling()
% True when a mouse action of the editor is still being handled: a click that
% arrives while the previous one is followed is left out
st = dbstack;
busy = nnz(strcmp({st.name},'MouseClick') | strcmp({st.name},'MouseScroll')) > 1;
end


function MouseClick(obj, ~)
% A click (shorter than a quarter of a second) acts at the time under the
% pointer; a longer press drags the view.
if alreadyHandling()
    return
end
FO = guidata(obj);
button = get(FO.fig, 'SelectionType');
pressed = pointerInPlots(FO);
setappdata(FO.fig,'isClicking',true);
pause(0.25);
if ~isgraphics(obj)
    return
end
held = getappdata(FO.fig,'isClicking');
FO = guidata(obj); %a key may have been handled meanwhile

region = pointerRegion(FO,pressed);
if isempty(region)
    return
end
fraction = (pressed(1) - FO.xplotLims(1))./diff(FO.xplotLims);
mainView = get(FO.sax{1}, 'XLim');

switch region
    case 'states'
        xl = get(FO.lax, 'XLim');
        pointTo = xl(1) + diff(xl)*fraction;
        FO = ChangeThisStateAssigmnent_Setup(FO,pointTo);
        
    case 'main'
        pointTo = mainView(1) + diff(mainView)*fraction;
        if held
            FO = dragView(FO,pressed,'main');
            pointTo = mean(get(FO.sax{1}, 'XLim'));
        else
            switch FO.currAction
                case 'Add'
                    FO = addStateLine(FO,pointTo);
                case 'AddEvent'
                    FO = addEvent(FO,pointTo);
                case 'DeleteEvent'
                    FO = deleteEvent(FO,pointTo,diff(mainView));
                case 'Zoom'
                    if strcmp(button,'alt') %right click: out
                        FO = setView(FO,pointTo + 1.25*diff(mainView)*[-0.5 0.5]);
                    else
                        FO = setView(FO,pointTo + 0.75*diff(mainView)*[-0.5 0.5]);
                    end
                otherwise %center the view on the click
                    FO = setView(FO,pointTo + diff(mainView)*[-0.5 0.5]);
            end
        end
        if FO.EegUpdateBoolean
            FO = updateEEG(FO,pointTo);
        end
        
    case 'lfp'
        xl = get(FO.eax{1}, 'XLim');
        pointTo = xl(1) + diff(xl)*fraction;
        if held
            FO = dragView(FO,pressed,'lfp');
            pointTo = mean(get(FO.eax{1}, 'XLim'));
            FO = setView(FO,pointTo + diff(mainView)*[-0.5 0.5]);
        else
            switch FO.currAction
                case 'Add'
                    FO = addStateLine(FO,pointTo);
                case 'AddEvent'
                    FO = addEvent(FO,pointTo);
                case 'DeleteEvent'
                    FO = deleteEvent(FO,pointTo,diff(xl));
                otherwise %center the LFP and the view on the click
                    FO = setView(FO,pointTo + diff(mainView)*[-0.5 0.5]);
                    if FO.EegUpdateBoolean
                        FO = updateEEG(FO,pointTo);
                    end
            end
        end
end

FO.clickPoint = pointTo;
FO = UpdateGUI(FO);
guidata(FO.fig, FO);
end


function FO = dragView(FO,pressed,panel)
% Moves the view ('main') or the LFP ('lfp') with the pointer until the button
% is released
set(FO.fig, 'Pointer', 'fleur');
if strcmp(panel,'lfp')
    origin = get(FO.eax{1}, 'XLim');
else
    origin = get(FO.sax{1}, 'XLim');
end
while isgraphics(FO.fig) && getappdata(FO.fig,'isClicking')
    c = pointerInPlots(FO);
    delta = (pressed(1) - c(1))./diff(FO.xplotLims)*diff(origin);
    if strcmp(panel,'lfp')
        first = max(FO.lims(1), min(origin(1) + delta, FO.lims(2) - diff(origin)));
        for i = 1:FO.nCh
            set(FO.eax{i}, 'XLim', [first, first + diff(origin)]);
        end
    else
        FO = setView(FO,origin + delta);
    end
    pause(0.025);
end
end


function unMouseClick(obj, ~)
setappdata(obj,'isClicking',false);
end


function MouseScroll(obj, src)
% The wheel zooms the view around the pointer; over the LFP it changes the time
% shown there
if alreadyHandling()
    return
end
FO = guidata(obj);
c = pointerInPlots(FO);
region = pointerRegion(FO,c);
switch region
    case {'main','states'}
        fraction = (c(1) - FO.xplotLims(1))./diff(FO.xplotLims);
        xl = get(FO.sax{1}, 'XLim');
        pointTo = xl(1) + diff(xl)*fraction;
        if src.VerticalScrollCount > 0
            factor = 1.25;
        else
            factor = 0.75;
        end
        FO = setView(FO,pointTo + factor*diff(xl)*[-0.5 0.5]);
        FO.clickPoint = pointTo;
        if FO.EegUpdateBoolean
            FO = updateEEG(FO,pointTo);
        end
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
    FO = setStatus(FO,['History rewound to ', int2str(FO.stateHistoryNum), ' of ', int2str(length(FO.stateHistory))]);
else
    FO = setStatus(FO,'There are no changes to undo');
end
end


function FO = redoChange(FO)
if length(FO.newStates) > FO.stateHistoryNum
    FO.stateHistoryNum = FO.stateHistoryNum + 1;
    entry = FO.newStates{FO.stateHistoryNum};
    FO = showStates(FO,entry.location,entry.state,true);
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


function saveRawEEG(obj,~)
% Saves the LFP that is shown, so that the session can be opened without its
% LFP file
FO = guidata(obj);
RawEegData.data = getappdata(FO.fig,'eeg');
for eix = 1:length(RawEegData.data)
    RawEegData.data{eix} = int16(RawEegData.data{eix});
end
RawEegData.channels = FO.Chs(:)-1; %numbered from 0, as in the eegstates file
RawEegData.eegFS = FO.eegFS/FO.downsample;
save(sessionFile(FO,'.RawEEG.eegstates.mat'), 'RawEegData');
setStatus(FO,['LFP saved as ', FO.baseName, '.RawEEG.eegstates.mat']);
end


function ToggleUpdateEeg(obj,~)
% The LFP is drawn only while its box is checked
FO = guidata(obj);
FO.EegUpdateBoolean = logical(get(FO.updateEegOnClickCheckbox,'Value'));
if FO.EegUpdateBoolean
    FO = updateEEG(FO);
else
    for i = 1:FO.nCh%blank out plots
        set(FO.Eplot{i}, 'XData', [], 'YData', []);
    end
end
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
names = {'WAKE','DROWSY','NREM','INTERMEDIATE','REM'};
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
            SleepState.detectorinfo.detectionparms.SleepScoreMetrics.histsandthreshs = histsandthreshs;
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


%Make a new figure
try
    ce.sleep.summaryFigures(SleepState,FO.session);
    disp('Figures Saved to StateScoreFigures')
catch
    disp('Figure making error')
end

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
%function out = convWith(sp, win1) - win1 convtrimmed with collumns of sp

out = [];
for I = 1:size(sp, 2)
    
    out = [out, convtrimIn(sp(:, I), win1)/sum(win1)];
end
end

function FO = UpdateGUI(FO)
% Shows the current action, the pointer that goes with it, and where the last
% click was
if ~exist('FO','var')
    obj = editorFigure;  FO = guidata(obj);
end
ink = [0 0 0];
switch FO.currAction
    case 'Browse'
        text = 'Browse';
        set(FO.fig,'Pointer','hand');
    case 'Add'
        if FO.currentState == 0
            text = 'Remove states: click the two bounds';
        else
            text = sprintf('Add state %d: click its two bounds',FO.currentState);
            ink = reshape(FO.colors.states{FO.currentState},1,3)*0.8;
        end
        set(FO.fig,'Pointer','arrow');
    case 'AddEvent'
        text = sprintf('Add event %d: click its time',FO.eventNum);
        set(FO.fig,'Pointer','crosshair');
    case 'DeleteEvent'
        text = sprintf('Delete event %d: click it',FO.eventNum);
        skullCursor(FO.fig);
    case 'Zoom'
        text = 'Zoom: left click in, right click out';
        set(FO.fig,'Pointer','cross');
    case 'FreqResize'
        text = 'Frequencies: up and down arrow';
        set(FO.fig,'Pointer','hand');
    case 'ResetState'
        text = 'Epoch selected: choose its state (0-5)';
        ink = [0.8 0 0];
        set(FO.fig,'Pointer','arrow');
    otherwise
        text = FO.currAction;
end
set(FO.actionDisp, 'String', text, 'ForegroundColor', ink);
updateControls(FO);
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


function CloseDialog(e, src)
FO = guidata(e);
if isempty(FO)
    delete(e);
    return;
end
if FO.madeChanges == 0
    warning('on', 'MATLAB:hg:default_child_strategy:IllegalPermutation')
    delete(e);
else
    choice = questdlg(['Save all your hard work before closing?']);
    switch choice
        case 'Yes'
            saved = saveStates;
            if saved == 1
                warning('on', 'MATLAB:hg:default_child_strategy:IllegalPermutation')
                delete(e);
            else
                return;
            end
        case 'No'
            warning('on', 'MATLAB:hg:default_child_strategy:IllegalPermutation')
            delete(e);
        case 'Cancel'
            return;
    end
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
            FO.overlayLines{i} = line(FO.to, m, 'Parent', FO.sax{i}, 'Color', 'w', 'LineWidth', 2.5, 'HitTest', 'off');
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
                    FO.overlayLines{i} = line(FO.to, m, 'Parent', FO.sax{i}, 'Color', 'w', 'LineWidth', 2.5, 'HitTest', 'off');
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
    FO = setView(FO,mean(oldx) + n2*[-0.5 0.5]);
    if FO.EegUpdateBoolean
        FO = updateEEG(FO);
    end
end
FO = UpdateGUI(FO); %shows the width that is in effect
guidata(FO.fig, FO);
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
FO = setStatus(FO,sprintf('Seconds %g to %g selected',FO.to(first),FO.to(last)+1));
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
% Centers the view on the next (1) or the previous (-1) shown event
times = sort(shownEvents(FO));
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


function FO = ViewAutoScoreThresholds(obj,event)
%Pull up window for user to look at where auto-scoring thresholds were and 
%also allow them to change them
FO = guidata(obj);
if isfield(FO,'AutoClusterFig') && isgraphics(FO.AutoClusterFig.fig)
    figure(FO.AutoClusterFig.fig); %already open
    return
end

% auto-load DetectionParameters, if they exist.  Save for later
SleepState = loadSleepState(FO);

paramsAvailBool = 0;
detectnameAvailBool = 0;
if isempty(SleepState)
    answer = questdlg({'No SleepState.states.mat. Would you like to run scoreSleepStates?', 'WARNING: will lose current states!!!'},...
        'AutoScore?');
    switch answer
        case 'Yes'
            %answer = questdlg('Use Loaded Channels?','Yes','No, Auto select channgels for scoring');
            scoreSleepStates(FO.session,'ignoreManual',true);
            SleepState = loadSleepState(FO);
            FO = showStates(FO,1,reshape(statesFromFile(FO,FO.to),size(FO.States)),false); %the new scoring
        case {'No','Cancel'}
            return
    end
elseif isfield(SleepState,'detectorinfo')
    if isfield(SleepState.detectorinfo,'detectorname')
        detectorname = SleepState.detectorinfo.detectorname;
        detectnameAvailBool = 1;
    end
    if isfield(SleepState.detectorinfo,'detectionparms')
        detectionparms = SleepState.detectorinfo.detectionparms;
        paramsAvailBool = 1;
    end
elseif isfield(SleepState,'detectorname') %old version of data
    detectorname = SleepState.detectorname;
    detectnameAvailBool = 1;
    if isfield(SleepState,'detectorparms')
        detectionparms = SleepState.detectorparms;
        paramsAvailBool = 1;
    end
end

if detectnameAvailBool
    switch detectorname
        case {'TheStateEditor','SleepScope'}
            answer = questdlg({'States manually detected. Would you like to run scoreSleepStates?',...
                'WARNING: will lose current states!!!'},...
                'AutoScore?');
            switch answer
                case 'Yes'
                    scoreSleepStates(FO.session,'ignoreManual',true);
                    SleepState = loadSleepState(FO);
                    FO = showStates(FO,1,reshape(statesFromFile(FO,FO.to),size(FO.States)),false); %the new scoring
                case {'No','Cancel'}
                    return
            end
    end
else
    disp('No Detector name recorded or found')
end

if paramsAvailBool 
    %DL: this seems weird to me... 
    %why do we assume the detectionparms in SleepState are auto?
    FO.AutoScore.detectionparms =  detectionparms;
else
    FO.AutoScore.detectionparms = [];
end


% get histograms and thresholds that were used to determine states
HistAndThreshAlready_Bool = 0;
if isfield(FO,'AutoScore')
    if isfield(FO.AutoScore,'histsandthreshs')
        HistAndThreshAlready_Bool = 1;
    end
end
if HistAndThreshAlready_Bool
    histsandthreshs = FO.AutoScore.histsandthreshs;
else
    histsandthreshs = SSHistogramsAndThresholds_In(FO);
    if isempty(histsandthreshs)
        disp('Exiting, no HistsAndThreshs')
        return
    end
end
if ~isfield(histsandthreshs,'stickySW'); histsandthreshs.stickySW = false; end
if ~isfield(histsandthreshs,'stickyTH'); histsandthreshs.stickyTH = false; end
if ~isfield(histsandthreshs,'stickyMotion');histsandthreshs.stickyMotion = false; end
FO.AutoScore.histsandthreshs = histsandthreshs;

% get histograms and thresholds of original detection
HistAndThreshOrigAlready_Bool = 0;
if isfield(SleepState,'detectorinfo')
    if isfield(SleepState.detectorinfo,'detectionparms')
        if isfield(SleepState.detectorinfo.detectionparms,'SleepScoreMetrics')
            if isfield(SleepState.detectorinfo.detectionparms.SleepScoreMetrics,'histsandthreshs_orig')
                HistAndThreshOrigAlready_Bool = 1;
            end
        end
    end
end
if HistAndThreshOrigAlready_Bool
    histsandthreshs_orig = SleepState.detectorinfo.detectionparms.SleepScoreMetrics.histsandthreshs_orig;
else
    histsandthreshs_orig = histsandthreshs;
end
FO.AutoScore.histsandthreshs_orig = histsandthreshs_orig;



% start figure
screen = get(groot,'ScreenSize');
windowSize = [min(960,screen(3)-80), min(720,screen(4)-140)];
h = figure('position',[screen(3)-windowSize(1)-40, 70, windowSize], 'NumberTitle', 'off', 'Name', ['Thresholds: ', FO.baseName]);
setappdata(h,'SleepScopeEditor',FO.fig);
set(h, 'MenuBar', 'none');
set(h, 'ToolBar', 'none');

%top plot: Slow wave power
ax1 = subplot(3,2,2,'ButtonDownFcn',@ClickSetsLineXIn);hold on;
bar(histsandthreshs.swhistbins,histsandthreshs.swhist,'HitTest','off') %a click on a bar reaches the axes
swline = plot(ax1,[histsandthreshs.swthresh histsandthreshs.swthresh],ylim(ax1),'r','tag','bw','HitTest','off');
xlabel('SWS Band Power (NREM vs other)')
ylabel('Counts (sec)')
ResetToInitButton_sw = uicontrol('style', 'pushbutton', 'String', 'Init', 'Units', 'normalized', 'Position',  [0.92, 0.87, 0.08, 0.05]);
set(ResetToInitButton_sw,'Callback',@ResetToInitSw);
ResetToOrigButton_sw = uicontrol('style', 'pushbutton', 'String', 'Orig', 'Units', 'normalized', 'Position',  [0.92, 0.82, 0.08, 0.05]);
set(ResetToOrigButton_sw,'Callback',@ResetToOrigSw);

SetThreshText_sw = uicontrol('style','text','String','Set Thresh','Units','normalized','Position',[0.92, 0.76, 0.08, 0.05]);
SetThreshEditBox_sw = uicontrol('style','edit','Units','normalized','Position',[0.92, 0.74, 0.08, 0.04]);
set(SetThreshEditBox_sw,'Callback',@TextEditSw);

StickyThreshCheck_sw = uicontrol('style', 'checkbox', 'String', 'Sticky', 'Units', 'normalized', 'Position',  [0.92, 0.69, 0.08, 0.05],...
    'Value',histsandthreshs.stickySW);
%set(StickyThreshCheck_sw,'Callback',@SetStickySw);

title({'Click in plots to reset X value of thresholds',...
    'Setting thresholds to ''Sticky'' will reduce noise'})

%middle plot: EMG amplitude
ax2 = subplot(3,2,4,'ButtonDownFcn',@ClickSetsLineXIn);hold on;
bar(histsandthreshs.MotionHistBins,histsandthreshs.MotionHist,'HitTest','off')
EMGline = plot(ax2,[histsandthreshs.MotionThresh histsandthreshs.MotionThresh],ylim(ax2),'r','tag','bw','HitTest','off');
xlabel('EMG/Accel/Motion, active WAKE vs REM/inactive)')
ylabel('Counts (sec)')
ResetToInitButton_EMG = uicontrol('style', 'pushbutton', 'String', 'Init', 'Units', 'normalized', 'Position',  [0.92, 0.58, 0.08, 0.05]);
set(ResetToInitButton_EMG,'Callback',@ResetToInitEMG);
ResetToOrigButton_EMG = uicontrol('style', 'pushbutton', 'String', 'Orig', 'Units', 'normalized', 'Position',  [0.92, 0.53, 0.08, 0.05]);
set(ResetToOrigButton_EMG,'Callback',@ResetToOrigEMG);

SetThreshText_EMG = uicontrol('style','text','String','Set Thresh','Units','normalized','Position',[0.92, 0.47, 0.08, 0.05]);
SetThreshEditBox_EMG = uicontrol('style','edit','Units','normalized','Position',[0.92, 0.45, 0.08, 0.04]);
set(SetThreshEditBox_EMG,'Callback',@TextEditEMG);

StickyThreshCheck_EMG = uicontrol('style', 'checkbox', 'String', 'Sticky', 'Units', 'normalized', 'Position',  [0.92, 0.40, 0.08, 0.05],...
    'Value',histsandthreshs.stickyMotion);
%set(StickyThreshCheck_EMG,'Callback',@SetStickyEMG);

%bottom plot: Theta power
ax3 = subplot(3,2,6,'ButtonDownFcn',@ClickSetsLineXIn);hold on;
bar(histsandthreshs.THhistbins,histsandthreshs.THhist,'HitTest','off')
THline = plot(ax3,[histsandthreshs.THthresh histsandthreshs.THthresh],ylim(ax3),'r','tag','bw','HitTest','off');
xlabel('Theta ratio (5-10Hz/2-15Hz, REM vs inactive WAKE)')
ylabel('Counts (sec)')
ResetToInitButton_TH = uicontrol('style', 'pushbutton', 'String', 'Init', 'Units', 'normalized', 'Position',  [0.92, 0.28, 0.08, 0.05]);
set(ResetToInitButton_TH,'Callback',@ResetToInitTH);
ResetToOrigButton_TH = uicontrol('style', 'pushbutton', 'String', 'Orig', 'Units', 'normalized', 'Position',  [0.92, 0.23, 0.08, 0.05]);
set(ResetToOrigButton_TH,'Callback',@ResetToOrigTH);

SetThreshText_TH = uicontrol('style','text','String','Set Thresh','Units','normalized','Position',[0.92, 0.17, 0.08, 0.05]);
SetThreshEditBox_TH = uicontrol('style','edit','Units','normalized','Position',[0.92, 0.15, 0.08, 0.04]);
set(SetThreshEditBox_TH,'Callback',@TextEditTH);

StickyThreshCheck_TH = uicontrol('style', 'checkbox', 'String', 'Sticky', 'Units', 'normalized', 'Position',  [0.92, 0.10, 0.08, 0.05],...
    'Value',histsandthreshs.stickyTH);
%set(StickyThreshCheck_TH,'Callback',@SetStickyTH);

%For 2d cluster plots
broadbandSlowWave = SleepState.detectorinfo.detectionparms.SleepScoreMetrics.broadbandSlowWave;
thratio = SleepState.detectorinfo.detectionparms.SleepScoreMetrics.thratio;
Motion = SleepState.detectorinfo.detectionparms.SleepScoreMetrics.motiondata;
plotstates = interp1(FO.to,FO.States,SleepState.detectorinfo.detectionparms.SleepScoreMetrics.t_clus,'nearest');
%right plot
ax4 = subplot(2,2,1);hold on;
    for ss = 1:5
        plot(ax4,broadbandSlowWave(plotstates==ss),Motion(plotstates==ss),'.','color',FO.colors.states{ss},'markersize',1)
    end
    swline2 = plot(histsandthreshs.swthresh*[1 1],ylim(ax4),'r','LineWidth',1);
    EMGline2 = plot(histsandthreshs.swthresh*[0 1],histsandthreshs.MotionThresh*[1 1],'r','LineWidth',1);
    xlabel('Broadband SW');ylabel('Motion')
    title('Isolate NREM')
    
    
ax5 = subplot(2,2,3);hold on;
    for ss = [1 2 4 5]
        plot(ax5,thratio(plotstates==ss),Motion(plotstates==ss),'.','color',FO.colors.states{ss},'markersize',1)
    end
    xlabel('Narrowband Theta');ylabel('Motion')
    thline2 = plot(histsandthreshs.THthresh*[1 1],histsandthreshs.MotionThresh*[0 1],'r','LineWidth',1);
    EMGline3 = plot([0 1],histsandthreshs.MotionThresh*[1 1],'r','LineWidth',1);
    title('Isolate REM from WAKE')

%RESCORE!
ReScoreButton = uicontrol('style', 'pushbutton', 'String', 'Re-Score', 'Units', 'normalized', 'Position',  [0.4, 0.01, 0.2, 0.05]);
set(ReScoreButton,'Callback',@ReClusterStates_In);


AutoClusterFig.fig = h;
AutoClusterFig.ax1 = ax1;
AutoClusterFig.ax2 = ax2;
AutoClusterFig.ax3 = ax3;
AutoClusterFig.ax4 = ax4;
AutoClusterFig.ax5 = ax5;
AutoClusterFig.swline = swline;
AutoClusterFig.EMGline = EMGline;
AutoClusterFig.THline = THline;
AutoClusterFig.swline2 = swline2;
AutoClusterFig.EMGline2 = EMGline2;
AutoClusterFig.thline2 = thline2;
AutoClusterFig.EMGline3 = EMGline3;
AutoClusterFig.stickySWbox = StickyThreshCheck_sw;
AutoClusterFig.stickyEMGbox = StickyThreshCheck_EMG;
AutoClusterFig.stickyTHbox = StickyThreshCheck_TH;
AutoClusterFig.histsandthreshs_init = histsandthreshs;%store first value

FO.AutoClusterFig = AutoClusterFig;
FO.AutoScore.histsandthreshs = histsandthreshs;

bool = 0;
if isfield(FO,'AutoScore')
    if isfield(FO.AutoScore,'histsandthreshs_orig')
        bool = 1;
    end
end
if ~bool
    FO.AutoScore.histsandthreshs_orig = histsandthreshs;
end

% guidata update is done after output
guidata(AutoClusterFig.fig,AutoClusterFig)

end


function ClickSetsLineXIn(obj,ev)
%For Autoscore fig (a push), lets a click set the location of a thresh line
cp = get(obj,'CurrentPoint');
newx = cp(1);
lo = findobj('parent',obj,'type','line','tag','bw');
set(lo,'XData',[newx newx])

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


function [states] = ReClusterStates_In(obj,ev)
% Wrapper around functions ClusterStates_DetermineStates and
% StatesToEpisodes.  Note only the more raw (but not totally raw) 
% SleepState output from StatesToEpisodes is used... not the Episodes.
% One could consider excluding the refining step of StatesToEpidodes,
% but I think Dan Levenstein would not stand by that approach as
% appropriate and vetted
%

obj = editorFigure;
FO = guidata(obj(end));
baseName = FO.baseName;
basePath = FO.basePath;

% load detectionparameters if not loaded when user pressed "a" in ViewAutoScoreThresholds
if isfield(FO,'AutoScore')
    if isfield(FO.AutoScore,'detectionparms')
        dp = FO.AutoScore.detectionparms;
    end
end
if ~exist('dp','var')
    SleepState = loadSleepState(FO);
    dp = SleepState.detectorinfo.detectionparms;
end

% grab user-entered thresholds from GUI, for final input to DetermineStates
swthresh = get(FO.AutoClusterFig.swline,'XData');
swthresh = swthresh(1,1);
MotionThresh = get(FO.AutoClusterFig.EMGline,'XData');
MotionThresh = MotionThresh(1,1);
THthresh = get(FO.AutoClusterFig.THline,'XData');
THthresh = THthresh(1,1);
FO.AutoScore.histsandthreshs.swthresh = swthresh;
FO.AutoScore.histsandthreshs.MotionThresh = MotionThresh;
FO.AutoScore.histsandthreshs.THthresh = THthresh;

FO.AutoScore.histsandthreshs.stickySW = FO.AutoClusterFig.stickySWbox.Value;
FO.AutoScore.histsandthreshs.stickyTH = FO.AutoClusterFig.stickyTHbox.Value;
FO.AutoScore.histsandthreshs.stickyMotion = FO.AutoClusterFig.stickyEMGbox.Value;


if ~isfield(dp,'MinTimeWindowParms')
    disp('No MinTimeWindowParms found... using defaults')
    dp.MinTimeWindowParms = [];
end

% Execute scoring - USE SleepScore toolbox functions
[stateintervals,stateidx,~] = ce.sleep.determineStates(...
                                           dp.SleepScoreMetrics,dp.MinTimeWindowParms,FO.AutoScore.histsandthreshs);

plotstates = interp1(stateidx.timestamps,stateidx.states,dp.SleepScoreMetrics.t_clus,'nearest');
%Redraw 2d cluster plots
cla(FO.AutoClusterFig.ax4)
    for ss = 1:5
        plot(FO.AutoClusterFig.ax4,dp.SleepScoreMetrics.broadbandSlowWave(plotstates==ss),...
            dp.SleepScoreMetrics.motiondata(plotstates==ss),'.','color',FO.colors.states{ss},'markersize',1)
    end
    plot(FO.AutoClusterFig.ax4,swthresh.*[1 1],ylim(FO.AutoClusterFig.ax4),'r','LineWidth',1);
    plot(FO.AutoClusterFig.ax4,[0 swthresh],MotionThresh.*[1 1],'r','LineWidth',1);
    
cla(FO.AutoClusterFig.ax5)
    for ss = [1 2 4 5]
        plot(FO.AutoClusterFig.ax5,dp.SleepScoreMetrics.thratio(plotstates==ss),...
            dp.SleepScoreMetrics.motiondata(plotstates==ss),'.','color',FO.colors.states{ss},'markersize',1)
    end
    plot(FO.AutoClusterFig.ax5,THthresh.*[1 1],[0 MotionThresh],'r','LineWidth',1);
    plot(FO.AutoClusterFig.ax5,[0 1],MotionThresh.*[1 1],'r','LineWidth',1); 

%Interpolate to match fspec{1}.to
states = interp1(stateidx.timestamps,stateidx.states,FO.to,'nearest');
states(isnan(states)) = 0; %Bug fix DL - FO.to starts at time 0....    
    
FO = showStates(FO,1,reshape(states,size(FO.States)),false);
%What could be undone belonged to the scoring that was replaced
FO.stateHistory = {};
FO.newStates = {};
FO.stateHistoryNum = 0;
guidata(FO.fig,FO);

end


function ResetToOrigSw(obj,ev)
obj = editorFigure;
FO = guidata(obj(end));
baseName = FO.baseName;
y = [0 max(FO.AutoScore.histsandthreshs_orig.swhist)];
x = [FO.AutoScore.histsandthreshs_orig.swthresh FO.AutoScore.histsandthreshs_orig.swthresh];
set(FO.AutoClusterFig.swline,'XData',x);
end

function ResetToOrigEMG(obj,ev)
obj = editorFigure;
FO = guidata(obj(end));
baseName = FO.baseName;
y = [0 max(FO.AutoScore.histsandthreshs_orig.MotionHist)];
x = [FO.AutoScore.histsandthreshs_orig.MotionThresh FO.AutoScore.histsandthreshs_orig.MotionThresh];
set(FO.AutoClusterFig.EMGline,'XData',x);
end

function ResetToOrigTH(obj,ev)
obj = editorFigure;
FO = guidata(obj(end));
baseName = FO.baseName;
y = [0 max(FO.AutoScore.histsandthreshs_orig.THhist)];
x = [FO.AutoScore.histsandthreshs_orig.THthresh FO.AutoScore.histsandthreshs_orig.THthresh];
set(FO.AutoClusterFig.THline,'XData',x);
end

function ResetToInitSw(obj,ev)
obj = editorFigure;
FO = guidata(obj(end));
baseName = FO.baseName;
y = [0 max(FO.AutoClusterFig.histsandthreshs_init.swhist)];
x = [FO.AutoClusterFig.histsandthreshs_init.swthresh FO.AutoClusterFig.histsandthreshs_init.swthresh];
set(FO.AutoClusterFig.swline,'XData',x);
end

function ResetToInitEMG(obj,ev)
obj = editorFigure;
FO = guidata(obj(end));
baseName = FO.baseName;
y = [0 max(FO.AutoClusterFig.histsandthreshs_init.MotionHist)];
x = [FO.AutoClusterFig.histsandthreshs_init.MotionThresh FO.AutoClusterFig.histsandthreshs_init.MotionThresh];
set(FO.AutoClusterFig.EMGline,'XData',x);
end

function ResetToInitTH(obj,ev)
obj = editorFigure;
FO = guidata(obj(end));
baseName = FO.baseName;
y = [0 max(FO.AutoClusterFig.histsandthreshs_init.THhist)];
x = [FO.AutoClusterFig.histsandthreshs_init.THthresh FO.AutoClusterFig.histsandthreshs_init.THthresh];
set(FO.AutoClusterFig.THline,'XData',x);
end

function TextEditSw(obj,ev)
newx = str2double(get(obj,'string'));
set(obj,'String','')
if isnan(newx)
    return %not a number: the threshold stays
end
g = guidata(obj);
set(g.swline,'XData',[newx newx])
end

function TextEditEMG(obj,ev)
newx = str2double(get(obj,'string'));
set(obj,'String','')
if isnan(newx)
    return %not a number: the threshold stays
end
g = guidata(obj);
set(g.EMGline,'XData',[newx newx])
end

function TextEditTH(obj,ev)
newx = str2double(get(obj,'string'));
set(obj,'String','')
if isnan(newx)
    return %not a number: the threshold stays
end
g = guidata(obj);
set(g.THline,'XData',[newx newx])
end

% function SetStickySw(obj,ev)
% obj = editorFigure;
% FO = guidata(obj(end));
% 
% set(FO.AutoClusterFig.swline,'XData',x);
% end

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

function FO = buildControls(FO)
% The panel on the left, as in NeuroScope2: two tabs with groups of buttons,
% boxes and lists. A button does what its key does (see DefKey); the buttons
% of a mode stay pressed while the mode is on. Under the plots a bar has the
% time, the lengths of the two views and a scrollbar.
fig = FO.fig;
key = @(k) @(~,~) DefKey(fig,struct('Key',k));
nViews = FO.nCh;
width = FO.controlWidth;

tabs = uitabgroup('Parent',FO.leftPanel,'Units','pixels','Position',[1 1 width 100]);
scoringTab = uitab(tabs,'Title','Scoring');
displayTab = uitab(tabs,'Title','Display');

% A column of groups in a tab: heights in pixels, from the top
    function [column,group] = columnOf(tab,heights)
        column = uipanel('Parent',tab,'Units','pixels','BorderType','none','Position',[1 1 width-6 sum(heights)]);
        tops = sum(heights) - cumsum(heights);
        group = @(index,title) uipanel('Parent',column,'Title',title,'Units','pixels', ...
            'Position',[2 tops(index)+1 width-10 heights(index)-2]);
    end
% A place in a group: row 'r' of 'rows' from the top, from x to x+w (0 to 1)
place = @(r,rows,x,w) [x+0.01, 1-r/rows+0.06/rows, w-0.02, 0.88/rows];
button = @(parent,position,text,tip,k) uicontrol('Parent',parent,'Style','pushbutton','Units','normalized', ...
    'Position',position,'String',text,'Tooltip',tip,'Callback',key(k),'KeyReleaseFcn',@(~,e) DefKey(fig,e));
toggle = @(parent,position,text,tip,k) uicontrol('Parent',parent,'Style','togglebutton','Units','normalized', ...
    'Position',position,'String',text,'Tooltip',tip,'Callback',key(k),'KeyReleaseFcn',@(~,e) DefKey(fig,e));
label = @(parent,position,text) uicontrol('Parent',parent,'Style','text','Units','normalized', ...
    'Position',position-[0 0.03 0 0],'String',text,'HorizontalAlignment','left');

%% Tab 'Scoring': Navigation, File, States, Events
[scoringColumn,group] = columnOf(scoringTab,[56 48 176 84]);

panel = group(1,'Navigation');
FO.leftScreenOver = uicontrol('Parent',panel,'Style','pushbutton','Units','normalized','Position',place(1,1,0,1/6), ...
    'String','<<','Tooltip','A screen earlier','Callback',{@leftScreenOver},'KeyReleaseFcn',@(~,e) DefKey(fig,e));
button(panel,place(1,1,1/6,1/6),'<','Move the view left (left arrow)','leftarrow');
button(panel,place(1,1,2/6,1/6),'>','Move the view right (right arrow)','rightarrow');
FO.rightScreenOver = uicontrol('Parent',panel,'Style','pushbutton','Units','normalized','Position',place(1,1,3/6,1/6), ...
    'String','>>','Tooltip','A screen later','Callback',{@rightScreenOver},'KeyReleaseFcn',@(~,e) DefKey(fig,e));
button(panel,place(1,1,4/6,1/6),'All','Show the whole recording (R)','r');
controls.zoom = toggle(panel,place(1,1,5/6,1/6),'Zoom','Zoom: a left click zooms in, a right click zooms out (Z)','z');

panel = group(2,'File');
button(panel,place(1,1,0.00,0.22),'Save','Save the states and events (S)','s');
button(panel,place(1,1,0.22,0.22),'Load','Load states from another file (L)','l');
button(panel,place(1,1,0.44,0.34),'Thresholds','Thresholds of the automatic scoring (A)','a');
button(panel,place(1,1,0.78,0.22),'Help','Mouse and keys (H)','h');

panel = group(3,'States');
names = {'1 Wake','2 Drowsy','3 NREM','4 Interm.','5 REM','0 Erase'};
tips = {'Add state 1, Wake: click its two bounds (1)','Add state 2, Drowsy/Light: click its two bounds (2)', ...
    'Add state 3, NREM: click its two bounds (3)','Add state 4, Intermediate: click its two bounds (4)', ...
    'Add state 5, REM: click its two bounds (5)','Remove states: click the two bounds (0)'};
webFigure = false;
try %#ok<TRYNC>  not in older MATLAB versions, which have no web figures
    webFigure = matlab.ui.internal.isUIFigure(fig);
end
for index = 1:6
    state = mod(index,6); %1 to 5, then 0
    controls.states(index) = toggle(panel,place(ceil(index/3),5,mod(index-1,3)/3,1/3),names{index},tips{index},int2str(state));
    if state > 0
        color = reshape(FO.colors.states{state},1,3);
        ink = [1 1 1];
        if mean(color) > 0.6
            ink = [0 0 0];
        end
        if webFigure %a button in the colour of its state
            set(controls.states(index),'BackgroundColor',color,'ForegroundColor',ink,'FontWeight','bold');
        else %here buttons keep the look of the system: the colour is a picture under the name
            set(controls.states(index),'CData',repmat(reshape(color,1,1,3),20,74),'ForegroundColor',ink,'FontWeight','bold');
        end
    end
end
button(panel,place(3,5,0,1/3),'Undo','Undo the last change of states (U)','u');
button(panel,place(3,5,1/3,1/3),'Redo','Redo (Y)','y');
button(panel,place(3,5,2/3,1/3),'Cancel','Cancel the current action (C or Esc)','c');
FO.stateAxisActiveCheckbox = uicontrol('Parent',panel,'Style','checkbox','Units','normalized','Position',place(4,5,0,1), ...
    'String','Clickable State Display','Value',FO.stateAxisToggleModeBool, ...
    'Tooltip','A click in the state bar selects the epoch under it; a key or button 0-5 then gives it its state', ...
    'KeyReleaseFcn',@(~,e) DefKey(fig,e));
FO.actionDisp = uicontrol('Parent',panel,'Style','text','Units','normalized','Position',place(5,5,0,1)-[0 0.03 0 0], ...
    'String','','HorizontalAlignment','left','FontWeight','bold');

panel = group(4,'Events');
label(panel,place(1,2,0,0.32),'Event #');
FO.eventDisp = uicontrol('Parent',panel,'Style','popupmenu','Units','normalized','Position',place(1,2,0.32,0.68), ...
    'String',{'none'},'Callback',{@EventNumber},'Value',1);
FO.eventNum = 1;
controls.eventAdd = toggle(panel,place(2,2,0.00,0.22),'Add','Add an event of the selected number: click its time (E)','e');
controls.eventDelete = toggle(panel,place(2,2,0.22,0.26),'Delete','Delete an event of the selected number: click it (D)','d');
button(panel,place(2,2,0.48,0.30),'Previous','Go to the previous event (P)','p');
button(panel,place(2,2,0.78,0.22),'Next','Go to the next event (N)','n');

%% Tab 'Display': Spectrograms, one group per spectrogram, Traces, LFP
[displayColumn,group] = columnOf(displayTab,[108 50*ones(1,nViews) 130 56]);

panel = group(1,'Spectrograms');
Woptions =  [0, 5, 10, 15, 20, 30, 45, 60];
FO.Woptions = Woptions;
label(panel,place(1,3,0,0.32),'Smoothing');
FO.hanningWDisp = uicontrol('Parent',panel,'Style','popupmenu','Units','normalized','Position',place(1,3,0.32,0.68), ...
    'String',arrayfun(@(seconds) sprintf('%d secs',seconds),Woptions,'UniformOutput',false), ...
    'Callback',{@ChangeSmoothingWindow},'Value',find(Woptions == FO.hanningW));
label(panel,place(2,3,0,0.32),'Overlay');
FO.overlayDisp = uicontrol('Parent',panel,'Style','popupmenu','Units','normalized','Position',place(2,3,0.32,0.68), ...
    'String',{'none','(5-10Hz)/(0.5-4Hz)','From scoreSleepStates','Choose from file'},'Callback',{@OverlayDisplay},'Value',1);
label(panel,place(3,3,0.00,0.32),'Frequencies');
button(panel,place(3,3,0.32,0.12),'-','Show fewer frequencies (F, then down arrow)','freqdown');
button(panel,place(3,3,0.44,0.12),'+','Show higher frequencies (F, then up arrow)','frequp');

% One group for each spectrogram: whether it is shown, its channel, its colours
for view = 1:nViews
    panel = group(1+view,sprintf('Spectrogram %d',view));
    FO.viewBox{view} = uicontrol('Parent',panel,'Style','checkbox','Units','normalized','Position',place(1,1,0.00,0.21), ...
        'String','Show','Value',1,'Tooltip','Show this spectrogram and its LFP','Callback',@(box,~) toggleView(box,view), ...
        'KeyReleaseFcn',@(~,e) DefKey(fig,e));
    label(panel,place(1,1,0.21,0.09),'Ch');
    FO.channelBox{view} = uicontrol('Parent',panel,'Style','edit','Units','normalized','Position',place(1,1,0.29,0.16), ...
        'String',int2str(FO.Chs(view)),'Tooltip','The channel shown: type another to change it', ...
        'Callback',@(box,~) changeChannel(box,view));
    uicontrol('Parent',panel,'Style','pushbutton','Units','normalized','Position',place(1,1,0.45,0.17),'String','Pick', ...
        'Tooltip','Delta power, theta power and spectrum slope of every channel, to pick a channel from', ...
        'Callback',@(~,~) channelOverview(fig,view),'KeyReleaseFcn',@(~,e) DefKey(fig,e));
    label(panel,place(1,1,0.63,0.17),'Colour');
    uicontrol('Parent',panel,'Style','pushbutton','Units','normalized','Position',place(1,1,0.80,0.10),'String','-', ...
        'Tooltip',sprintf('Darker spectrogram %d',view),'Callback',@(~,~) brightenView(fig,view,0.1),'KeyReleaseFcn',@(~,e) DefKey(fig,e));
    uicontrol('Parent',panel,'Style','pushbutton','Units','normalized','Position',place(1,1,0.90,0.10),'String','+', ...
        'Tooltip',sprintf('Brighter spectrogram %d',view),'Callback',@(~,~) brightenView(fig,view,-0.1),'KeyReleaseFcn',@(~,e) DefKey(fig,e));
end

% Traces: more signals of the session, each in a panel of its own under the motion
panel = group(2+nViews,'Traces');
FO.traceNames = availableTraces(FO);
FO.traceList = uicontrol('Parent',panel,'Style','listbox','Units','normalized','Position',[0.02 0.03 0.96 0.94], ...
    'String',FO.traceNames,'Min',0,'Max',2,'Value',[], ...
    'Tooltip','Select the traces to show (several with Cmd or Ctrl): each gets a panel under the motion signal', ...
    'Callback',@(list,~) selectTraces(list));

panel = group(3+nViews,'LFP');
FO.updateEegOnClickCheckbox = uicontrol('Parent',panel,'Style','checkbox','Units','normalized','Position',place(1,1,0,0.42), ...
    'String','Show LFP','Value',FO.EegUpdateBoolean,'Tooltip','Show the LFP around the last click (- and = change the time shown)', ...
    'Callback',{@ToggleUpdateEeg},'KeyReleaseFcn',@(~,e) DefKey(fig,e));
FO.saveEEGButton = uicontrol('Parent',panel,'Style','pushbutton','Units','normalized','Position',place(1,1,0.42,0.58), ...
    'String','Export Raw EEG','Tooltip','Save the LFP shown, to open the session without its LFP file', ...
    'Callback',{@saveRawEEG},'KeyReleaseFcn',@(~,e) DefKey(fig,e));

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
barText(338,46,'LFP (s)');
FO.eegDisplayWidthBox = uicontrol('Parent',bar,'Style','edit','Units','pixels','Position',[384 2 46 22], ...
    'Tooltip','Seconds shown in the LFP panels (- and =)','String',num2str(FO.eegDisplaySeconds),'Callback',{@changeEEGDisplaySeconds});
FO.viewSlider = uicontrol('Parent',bar,'Style','slider','Units','pixels','Position',[444 3 200 20], ...
    'Min',0,'Max',1,'Value',0,'Enable','off','Tooltip','Where the view is in the recording: drag to move it', ...
    'Callback',@(slider,~) moveSlider(slider));

FO.controls = controls;
panels = getappdata(fig,'SleepScopePanels');
panels.slider = FO.viewSlider;
panels.tabs = tabs;
panels.columns = [scoringColumn displayColumn];
setappdata(fig,'SleepScopePanels',panels);
placePanels(fig);
end


function placePanels(fig,~)
% The panel of controls keeps its width on the left: the time at its top, the
% tabs below, and in each tab its controls at the top. The plots take the rest
% of the window.
panels = getappdata(fig,'SleepScopePanels');
if isempty(panels) || ~isgraphics(panels.left)
    return
end
window = getpixelposition(fig);
barHeight = 26;
plotsWidth = max(window(3)-panels.width,10);
set(panels.left,'Position',[1 1 panels.width window(4)]);
set(panels.plots,'Position',[panels.width+1 barHeight+1 plotsWidth max(window(4)-barHeight,10)]);
set(panels.bar,'Position',[panels.width+1 1 plotsWidth barHeight]);
if isfield(panels,'tabs') && isgraphics(panels.tabs)
    set(panels.slider,'Position',[444 3 max(plotsWidth-464,20) 20]); %the scrollbar takes the rest of the bar
    tabsHeight = window(4);
    set(panels.tabs,'Position',[1 1 panels.width tabsHeight]);
    drawnow limitrate nocallbacks
    for column = panels.columns
        % The height of a tab below its title: MATLAB versions differ in whether
        % the size of a tab includes the strip of titles
        inner = getpixelposition(get(column,'Parent'));
        innerHeight = min(inner(4),tabsHeight-30);
        size = get(column,'Position');
        set(column,'Position',[1 innerHeight-size(4)-2 size(3) size(4)]);
    end
end
end


function moveSlider(slider)
% The scrollbar under the plots: its value is the start of the view
FO = guidata(slider);
view = get(FO.sax{1}, 'XLim');
FO = setView(FO,get(slider,'Value') + [0 diff(view)]);
if FO.EegUpdateBoolean
    FO = updateEEG(FO);
end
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
set(FO.controls.zoom,'Value',strcmp(FO.currAction,'Zoom'));
set(FO.controls.eventAdd,'Value',strcmp(FO.currAction,'AddEvent'));
set(FO.controls.eventDelete,'Value',strcmp(FO.currAction,'DeleteEvent'));
end



function showHelp(FO)
% The help window. It stays open beside the editor.
helpFig = findall(groot,'Type','figure','Tag','SleepScopeHelp');
if ~isempty(helpFig)
    figure(helpFig(1));
    return
end
helpFig = figure('Position', [300    50   560   760], 'MenuBar', 'none', 'ToolBar', 'none', 'NumberTitle', 'off', ...
    'Name', 'SleepScope help', 'Tag', 'SleepScopeHelp');
setappdata(helpFig,'SleepScopeEditor',FO.fig);
a = annotation(helpFig,'textbox', 'Units', 'normalized');
set(a, 'Position', [0.025 0.02 0.95 0.97], 'EdgeColor', 'none');
set(a, 'String', {'\fontsize{14}\bfSleepScope\fontsize{10}\rm'...
    ' '...
    'Every key below also has a button in the panel on the left.'...
    ' '...
    '\bfMouse\rm'...
    '''\bfClick\rm''-- Center the view on the click.'...
    '''\bfClick-and-hold\rm''-- Drag the view (the spectrograms or the LFP, whichever is under the'...
    '        pointer).'...
    '''\bfScroll wheel\rm''-- Zoom in or out around the pointer. Over the LFP: show more or less time.'...
    '''\bfClick in the state bar\rm''-- Select the epoch under the pointer; then press 0-5 to give it'...
    '        that state (with ''Clickable State Display'' checked).'...
    ' '...
    '\bfStates\rm'...
    '\bf''1'', ''2'', ''3'', ''4'' or ''5''\rm-- Add a state: the first click sets one bound, the second click'...
    '        the other. 1 Wake, 2 Drowsy/Light, 3 NREM, 4 Intermediate, 5 REM.'...
    '\bf''0''\rm-- Remove states in the same way.'...
    '\bf''C''\rm or \bfEsc\rm-- Cancel what was started.'...
    '\bf''U''\rm-- Undo.   \bf''Y''\rm-- Redo.'...
    ' '...
    '\bfView\rm'...
    '\bfLeft\rm and \bfright arrow\rm-- Move the view.'...
    '\bf''R''\rm-- Show the whole recording.'...
    '\bf''Z''\rm-- Zoom on and off: a left click zooms in, a right click zooms out.'...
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
    '\bf''S''\rm-- Save the states and the events to basename.SleepState.states.mat.'...
    '\bf''L''\rm-- Load states from another file.'...
    '\bf''A''\rm-- Thresholds of the automatic scoring: look at them, move them and score again.'...
    ' '...
    'The fields and lists on the right set the window length, a time to go to, the smoothing of the'...
    'spectrograms, an overlay and the event number.'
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
