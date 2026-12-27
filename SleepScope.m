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
FO.EegUpdateBoolean = false;
FO.stateAxisToggleModeBool = true;

%FO.lax - handle for state label axes
%FO.ilab - handle for state label plot
%FO.sax{1:nCh} - handles for the spectrogram axes
%FO.iSpec{1:nCh} - handles for the spectrogram objects
%FO.max - handle for motion axes
%FO.Mplot - handle for motion plot
%FO.eax{1:nCh} - handles for eeg axes
%FO.Eplot{1:nCh} - handles for eeg plots
%FO.sMiddline{1:nCh} - handles for spectrogram center of view line objects
%FO.mMidline - handle for motion center of view line object
%FO.eMidline{1:nCh} - handle for eeg center of view line objects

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
        weeg = ce.lfp.whiten(rawEeg{i},eegFS*2000,1);
        [fspec{i}.spec, fspec{i}.fo, fspec{i}.to] = ce.lfp.multitaperSpectrogram(weeg, 3072, eegFS, eegFS, 0, [], [], [], [0 200]);
        fspec{i}.spec = single(fspec{i}.spec);
        fspec{i}.info.Ch = channels(i)-1; %numbered from 0, as Buzcode stores it
        fspec{i}.info.channel = channels(i);
        fspec{i}.info.FileInfo.name = FO.baseName;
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

if ~iscell(f)
    a = f; e = rawEeg;
    f = {}; rawEeg = {};
    f{1} = a; rawEeg{1} = e;
    a = []; e =[];
end
nCh = length(f);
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
    %     FO.eeg{i} = (eeg{i}(1:FO.downsample:end)/2150)/1000;%why was this division?? To convert to volts in some old system?  
    end
end

FO.clickPoint = [];
FO.startLine = {};
FO.States = States;
FO.stateHistory = {};
FO.stateHistoryNum = 0;
FO.newStates = {};
FO.currAction = 'Browse';
FO.eegFS = eegFS;


FO.overlayLines = {};

posvar = get(0,'Screensize');
posvar(1) = 20;
posvar(2) = 20;
posvar(3) = posvar(3)-100;
posvar(4) = posvar(4)-100;
FO.fig = figure('KeyReleaseFcn', {@DefKey}, 'Position', posvar);
set(FO.fig, 'numbertitle', 'off', 'name', ['States: ', FO.baseName]);
set(FO.fig,'WindowButtonDownFcn', {@MouseClick}, 'WindowButtonUpFcn', {@unMouseClick}, 'Units', 'normalized');
set(FO.fig, 'WindowButtonMotionFcn', {@Nothing}, 'WindowScrollWheelFcn', {@MouseScroll});
set(FO.fig, 'CloseRequestFcn', {@CloseDialog});
set(FO.fig, 'Tag', 'StateEditorMaster');
editorFigure(FO.fig);
FO.madeChanges = 0;
FO.startLocation = [];

%%%%%%%%%%%%%%Axes Positions%%%%%%%%%%%%%%%%%%
positions = [];
switch nCh
    case 1
        position.lax = [0.0500    0.940    0.8000    0.0500];
        position.sax{1} = [0.0500    0.3100    0.8000    0.6200];
        position.MP = [0.0500    0.170    0.8000    0.1000];
        position.eax{1} = [0.0500    0.04    0.8000    0.1000];
        position.eegCh{1} =   [0.8100    0.0350    0.1000    0.1000];
        
        a = annotation('textbox', 'Units', 'Normalized', 'EdgeColor', 'none');
        if iscell(FO.Chs)
            set(a, 'String', ['\bf\color{black}\fontsize{11}Ch ', FO.Chs{1}], 'Position', [-0.0050    0.7800    0.1000    0.1000]);
        else
            set(a, 'String', ['\bf\color{black}\fontsize{11}Ch', int2str(FO.Chs(1))], 'Position', [-0.0050    0.7800    0.1000    0.1000]);
        end
%         annotation('textarrow',[0.02 0.02],[0.14 0.14],'string','\fontsize{10} EEG (m.V.)', ...
%             'HeadStyle','none','LineStyle', 'none', 'TextRotation',90);
        
        position.eegWidth = [0.05, 0.0350, 0.1, 0.1];
    case 2
        position.lax = [0.0500    0.940    0.8000    0.0500];
        position.sax{1} = [0.05         0.62          0.8         0.31];
        position.sax{2} = [0.05         0.3          0.8         0.31];
        position.MP =     [0.05         0.195          0.8          0.07];
        position.eax{1} =  [0.05         0.105         0.8          0.06];
        position.eax{2} =  [0.05         0.04          0.8          0.06];
        position.eegCh{1} =    [0.81, 0.069, 0.1, 0.1];
        position.eegCh{2} = [0.81, 0.004, 0.1, 0.1];
        position.eegWidth = [0.05, 0.069, 0.1, 0.1];
        a = annotation('textbox', 'Units', 'Normalized', 'EdgeColor', 'none');
        if iscell(FO.Chs)
            set(a, 'String', ['\bf\color{black}\fontsize{11}Ch ', FO.Chs{1}], 'Position', [-0.005, 0.79, 0.1, 0.1]);
        else
            set(a, 'String', ['\bf\color{black}\fontsize{11}Ch', int2str(FO.Chs(1))], 'Position', [-0.005, 0.79, 0.1, 0.1]);
        end
        
        a = annotation('textbox', 'Units', 'Normalized', 'EdgeColor', 'none');
        
        if iscell(FO.Chs)
            set(a, 'String', ['\bf\color{black}\fontsize{11}Ch', FO.Chs{2}], 'Position', [-0.005, 0.49, 0.1, 0.1]);
        else
            set(a, 'String', ['\bf\color{black}\fontsize{11}Ch', int2str(FO.Chs(2))], 'Position', [-0.005, 0.49, 0.1, 0.1]);
        end
        annotation('textarrow',[0.02 0.02],[0.14 0.14],'string','\fontsize{10} EEG (m.V.)', ...
            'HeadStyle','none','LineStyle', 'none', 'TextRotation',90);
    case 3
        position.lax = [0.0500    0.945    0.8000    0.0475];
        position.sax{1} = [0.0500    0.730    0.8000    0.21];
        position.sax{2} = [0.0500    0.515    0.8000    0.21];
        position.sax{3} = [0.0500    0.3100    0.8000    0.20];
        position.MP = [0.05        0.23          0.8         0.07];
        position.eax{1} = [0.05         0.15          0.8          0.05];
        position.eax{2} = [0.05         0.095          0.8          0.05];
        position.eax{3} = [0.05         0.04          0.8          0.05];
        position.eegWidth = [0.05, 0.105, 0.1, 0.1];
        
        position.eegCh{1} =   [0.8100    0.095    0.1000    0.1000];
        position.eegCh{2} = [0.8100    0.0400    0.100    0.1000];
        position.eegCh{3} = [0.8100    -0.015    0.1000    0.1000];
        a1 = annotation('textbox', 'Units', 'Normalized', 'EdgeColor', 'none');
        a2 = annotation('textbox', 'Units', 'Normalized', 'EdgeColor', 'none');
        a3 = annotation('textbox', 'Units', 'Normalized', 'EdgeColor', 'none');
        
        if iscell(FO.Chs)
            set(a1, 'String', ['\bf\color{black}\fontsize{11}Ch',FO.Chs{1}], 'Position', [-0.0050    0.8200    0.1000    0.1000]);
            set(a2, 'String', ['\bf\color{black}\fontsize{11}Ch', FO.Chs{2}], 'Position', [-0.0050    0.6150    0.1000    0.1000]);
            set(a3, 'String', ['\bf\color{black}\fontsize{11}Ch', FO.Chs{3}], 'Position', [-0.0050    0.410    0.1000    0.1000]);
        else
            set(a1, 'String', ['\bf\color{black}\fontsize{11}Ch', int2str(FO.Chs(1))], 'Position', [-0.0050    0.8200    0.1000    0.1000]);
            set(a2, 'String', ['\bf\color{black}\fontsize{11}Ch', int2str(FO.Chs(2))], 'Position', [-0.0050    0.6150    0.1000    0.1000]);
            set(a3, 'String', ['\bf\color{black}\fontsize{11}Ch', int2str(FO.Chs(3))], 'Position', [-0.0050    0.410    0.1000    0.1000]);
        end
        %         annotation('textarrow',[0.02 0.02],[0.14 0.14],'string','\fontsize{10} EEG (m.V.)', ...
        %             'HeadStyle','none','LineStyle', 'none', 'TextRotation',90);
    case {4 5 6}  
        saxtotalht = 0.67;
        saxspace = 0.005;
        saxht = (saxtotalht-saxspace*(nCh-1))/nCh;
        saxtop = 0.95;
        saxbottom = saxtop-(nCh*saxht+[nCh-1]*saxspace);
        
        position.lax = [0.0500    0.955    0.8000    0.045];
        
        for q = 1:nCh
            position.sax{q} = [0.0500    saxtop-[(q*saxht)+((q-1)*saxspace)] 0.8000    saxht];
        end
        
%         position.sax{1} = [0.0500    saxtop-saxht      0.8000    saxht];
%         position.sax{2} = [0.0500    saxtop-(2*saxht+saxspace)    0.8000    saxht];
%         position.sax{3} = [0.0500    saxtop-(3*saxht+2*saxspace)    0.8000    saxht];
%         position.sax{4} = [0.0500    saxtop-(4*saxht+3*saxspace)    0.8000    saxht];
        
        motionheight = 0.05;
        motionbottom = saxbottom-saxspace-motionheight;
        position.MP = [0.05  motionbottom   0.8  motionheight];
        
        eegtop = motionbottom-0.015;
        eegbottom = 0.012;%hardcode so text can fit.
        eegheight = (eegtop-eegbottom-saxspace*(nCh-1))/nCh;
        
        for q = 1:nCh
            position.eax{q} = [0.05  eegtop-eegheight*q-saxspace*(q-1)  0.8  eegheight];
        end
%         position.eax{1} = [0.05  eegtop-eegheight               0.8  eegheight];%eeg voltage plots
%         position.eax{2} = [0.05  eegtop-eegheight*2-saxspace    0.8  eegheight];
%         position.eax{3} = [0.05  eegtop-eegheight*3-saxspace*2  0.8  eegheight];
%         position.eax{4} = [0.05  eegtop-eegheight*4-saxspace*3  0.8  eegheight];
        position.eegWidth = [0.05, eegtop-eegheight/4, 0.05, 0.01];%text stating eeg width
        
        for q=1:nCh
            position.eegCh{q} = [0.8200    eegtop-eegheight*(q-0.25)-saxspace*(q-1)   0.01    0.01];
        end
%         position.eegCh{1} = [0.8200    eegtop-eegheight*.75                0.01    0.01];%eeg channel numbers on rights of eeg plots 
%         position.eegCh{2} = [0.8200    eegtop-eegheight*1.75-saxspace     0.01    0.01];
%         position.eegCh{3} = [0.8200    eegtop-eegheight*2.75-saxspace*2   0.01    0.01];
%         position.eegCh{4} = [0.8200    eegtop-eegheight*3.75-saxspace*3   0.01    0.01];
        for q = 1:nCh
            ta = annotation('textbox', 'Units', 'Normalized', 'EdgeColor', 'none');
            eval(['a' num2str(q) '=ta;'])
        end
%         a1 = annotation('textbox', 'Units', 'Normalized', 'EdgeColor', 'none');
%         a2 = annotation('textbox', 'Units', 'Normalized', 'EdgeColor', 'none');
%         a3 = annotation('textbox', 'Units', 'Normalized', 'EdgeColor', 'none');
%         a4 = annotation('textbox', 'Units', 'Normalized', 'EdgeColor', 'none');
        
        if iscell(FO.Chs)
            for q=1:nCh
                eval(['ta = a' num2str(q) ';']);
                set(ta, 'String', ['\bf\color{black}\fontsize{11}Ch', FO.Chs{q}], 'Position', [-0.0050    saxtop-saxht*(q-1)-saxspace*q*2    0.1000    0.01]);
            end            
%             set(a1, 'String', ['\bf\color{black}\fontsize{11}Ch', FO.Chs{1}], 'Position', [-0.0050    saxtop-saxspace*2    0.1000    0.01]);
%             set(a2, 'String', ['\bf\color{black}\fontsize{11}Ch', FO.Chs{2}], 'Position', [-0.0050    saxtop-saxht-saxspace*4    0.1000    0.01]);
%             set(a3, 'String', ['\bf\color{black}\fontsize{11}Ch', FO.Chs{3}], 'Position', [-0.0050    saxtop-saxht*2-saxspace*6    0.1000    0.01]);
%             set(a4, 'String', ['\bf\color{black}\fontsize{11}Ch', FO.Chs{4}], 'Position', [-0.0050    saxtop-saxht*3-saxspace*8    0.1000    0.01]);
        else
            for q=1:nCh
                eval(['ta = a' num2str(q) ';']);
                set(ta, 'String', ['\bf\color{black}\fontsize{11}Ch', int2str(FO.Chs(q))], 'Position', [-0.0050    saxtop-saxht*(q-1)-saxspace*q*2    0.1000    0.01]);
            end
%             set(a1, 'String', ['\bf\color{black}\fontsize{11}Ch', int2str(FO.Chs(1))], 'Position', [-0.0050    saxtop-saxspace*2    0.1000    0.01]);
%             set(a2, 'String', ['\bf\color{black}\fontsize{11}Ch', int2str(FO.Chs(2))], 'Position', [-0.0050    saxtop-saxht-saxspace*4    0.1000    0.01]);
%             set(a3, 'String', ['\bf\color{black}\fontsize{11}Ch', int2str(FO.Chs(3))], 'Position', [-0.0050    saxtop-saxht*2-saxspace*6    0.1000    0.01]);
%             set(a4, 'String', ['\bf\color{black}\fontsize{11}Ch', int2str(FO.Chs(4))], 'Position', [-0.0050    saxtop-saxht*3-saxspace*8    0.1000    0.01]);
        end
        %         annotation('textarrow',[0.02 0.02],[0.14 0.14],'string','\fontsize{10} EEG (m.V.)', ...
        %             'HeadStyle','none','LineStyle', 'none', 'TextRotation',90);
    otherwise
        disp('May only input up to 4 channels')
        return
end
FO.xplotLims = [0.0500, 0.85];

yplotLims = [];
yplotLFPLims = [];
for i = 1:FO.nCh
    yplotLims = [yplotLims; position.sax{i}(2), position.sax{i}(2) + position.sax{i}(4)];
    yplotLFPLims = [yplotLFPLims; position.eax{i}(2), position.eax{i}(2) + position.eegCh{i}(4)];
    
end
yplotLims = [yplotLims; position.lax(2), position.lax(2) + position.lax(4)];
yplotLims = [yplotLims; position.MP(2), position.MP(2) + position.MP(4)];
FO.yplotLims = yplotLims;
FO.yplotLFPLims = [yplotLFPLims];

colors = {};
FO.resolution = 0.5;
f1 = round(sum(f{1}.fo >= 2 & f{1}.fo <= 4)/(2./FO.resolution));
spec = {};
for I = 1:FO.nCh
    fo = [];
    s = [];
    for i = 1:f1:(size(f{I}.spec, 2) - f1)
        s = [s, mean(f{I}.spec(:, i:(i + f1 - 1), :), 2)];
        fo = [fo; mean(f{I}.fo(i:(i + f1 - 1)))];
    end
    spec{I} = s;
end

for i = 1:length(f)
    n = prctile(reshape(f{i}.spec, 1, []), [1, 99]);
    f{i}.spec(f{i}.spec < n(1)) = n(1);
    f{i}.spec(f{i}.spec > n(2)) = n(2);
end

FO.unsmoothedSpec = spec;
FO.originalFO = f{1}.fo;


for i = 1:nCh
    FO.spec{i} = log10(convWithIn(spec{i}, hanning(FO.hanningW)));
end


FO.fo = fo;
FO.to = f{1}.to;
FO.lims = [min(FO.to), max(FO.to)];

if nCh > 1
    min1 = min(min(FO.spec{1}(:, FO.fo <= FO.maxFreq)));
    max1 = max(max(FO.spec{1}(:, FO.fo <= FO.maxFreq)));
    for i = 2:nCh
        min2 = min(min(FO.spec{i}(:, FO.fo <= FO.maxFreq)));
        FO.spec{i} = FO.spec{i} - min2;
        max2 = max(max(FO.spec{i}(:, FO.fo <= FO.maxFreq)));
        FO.spec{i} = FO.spec{i}./max2;
        FO.spec{i} = FO.spec{i}.*(max1 - min1);
        FO.spec{i} = FO.spec{i} + min1;
    end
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

rows{1} = 1;
rows{2} = 2;
rows{3} = 3;
rows{4} = 4;
rows{5} = 5;

FO.rows = rows;
FO.SM = ones(length(rows), length(States), 3); %SM holds the color matrix for the states plot


for I = 1:5 %sets up the states plot
    f = find(States == I);
    FO.SM(rows{I}, f, :) = repmat(colors.states{I}, [1, length(f), 1]);
end

FO.lax = axes('Position', position.lax);

FO.ilab = image(FO.to, 1:(size(FO.SM, 1)), FO.SM);
ylabel('State');
set(FO.ilab, 'HitTest', 'off');
set(FO.lax, 'YTick', [1, 2, 3, 4, 5], 'YTickLabel', (1:5), 'XTick', []);
FO.zoomL = zoom;
setAxesZoomMotion(FO.zoomL, FO.lax, 'horizontal');

FO.panL = pan;
setAxesPanMotion(FO.panL, FO.lax, 'horizontal');


for i = 1:nCh
    FO.sax{i} = axes('Position', position.sax{i});
    FO.iSpec{i} = imagesc(FO.to, FO.fo(FO.fo <= FO.maxFreq), FO.spec{i}(:, FO.fo <= FO.maxFreq)');
    colormap('jet');
    ylabel('Freq. (Hz)');
    set(FO.iSpec{i}, 'HitTest', 'off');
    set(FO.sax{i}, 'YDir', 'normal');
    FO.zoomS = zoom;
    setAxesZoomMotion(FO.zoomS, FO.sax{i}, 'horizontal');
    set(FO.zoomS, 'ActionPostCallback', {@ZoomButton});
    %set(FO.zoomS, 'Enable', 'on');
    FO.panS = pan;
    setAxesPanMotion(FO.panS, FO.sax{i}, 'horizontal');
    
    hold on;
    p = get(FO.sax{i}, 'Position');
    %    FO.sMidline{i} = annotation('line', [p(1) + p(3)/2, p(1) + p(3)/2], [p(2), p(2) + p(4)], 'LineStyle', '--', 'Color', 'w');
    FO.sMidline{i} = annotation('line', [0, 0], [p(2), p(2) + p(4)], 'LineStyle', '--', 'Color', 'w');
    set(FO.sMidline{i}, 'Position', [p(1) + p(3)/2, p(2), 0, p(4)]);
    
%     if i ~= nCh
        set(FO.sax{i}, 'XTick', [],'xticklabels',[]);
%     end
%     if i == 3
%         set(FO.sax{i}, 'XTick', [],'xticklabels',[]);
%     end
end



MP(~isnan(MP)) = zscore(MP(~isnan(MP)));
FO.max = axes('Position', position.MP);
if ~isempty(MP)
    FO.Mplot = plot(FO.to, MP, '-k');
    ylabel('Motion ZS');
    set(FO.Mplot, 'HitTest', 'off');
    ylim([prctile(MP(~isnan(MP)), 1), prctile(MP(~isnan(MP)), 99)]);
    xlim([1 FO.to(end)])
    FO.zoomM = zoom;
    setAxesZoomMotion(FO.zoomM, FO.max, 'horizontal');
    FO.panM = pan;
    setAxesPanMotion(FO.panM, FO.max, 'horizontal');
    yl = get(FO.max, 'YLim');
    xl = get(FO.max, 'XLim');
end

p = get(FO.max, 'Position');
FO.mMidline = annotation('line', [p(1) + p(3)/2, p(1) + p(3)/2], [p(2), p(2) + p(4)], 'LineStyle', '--', 'Color', 'k');


for i = 1:nCh
    eegX = (1:length(FO.eeg{i}))/(FO.eegFS/FO.downsample);
    FO.eax{i} = axes('Position', position.eax{i});
    
    FO.Eplot{i} = plot(eegX(eegX >= 0 & eegX <= 120), FO.eeg{i}(eegX >= 0 & eegX <= 120), 'y');
    set(FO.eax{i}, 'Color', [0 0 0], 'XColor', 'b');
    %   FO.Eplot{i} = plot(eegX, FO.eeg{i});
    ylabel('Eeg');
    l1 = [min(get(FO.Eplot{i}, 'YData')), max(get(FO.Eplot{i}, 'YData'))];
    ylim(l1);
    FO.zoomE = zoom;
    setAxesZoomMotion(FO.zoomE, FO.eax{i}, 'horizontal');
    FO.panE = pan;
    setAxesPanMotion(FO.panE, FO.eax{i}, 'horizontal');
    p = get(FO.eax{i}, 'Position');
    FO.eMidline{i} = annotation('line', [p(1) + p(3)/2, p(1) + p(3)/2], [p(2), p(2) + p(4)], 'LineStyle', '--', 'Color', 'w');
    FO.lineParent = get(FO.eMidline{i}, 'Parent');
    %set(FO.lineParent, 'HandleVisibility', 'on');
    if i ~= nCh
        set(FO.eax{i}, 'XTickLabel', []);
    end
    
    if ~FO.EegUpdateBoolean
        set(FO.Eplot{i}, 'XData', [], 'YData', []);
    end
end

switch nCh
    case 1
        linkaxes([FO.lax, FO.sax{1}, FO.max, FO.lax], 'x');
    case 2
        linkaxes([FO.sax{1}, FO.sax{2}, FO.max, FO.lax], 'x');
        linkaxes([FO.eax{1}, FO.eax{2}], 'x');
    case 3
        linkaxes([FO.sax{1}, FO.sax{2}, FO.sax{3}, FO.max, FO.lax], 'x');
        linkaxes([FO.eax{1}, FO.eax{2}, FO.eax{3}], 'x');
end



%%%%% Right panel display/buttons

%Toggle for selectable states
FO.stateAxisActiveCheckbox = uicontrol('style', 'checkbox', 'String', 'Clickable State Display',...
    'value',FO.stateAxisToggleModeBool ,'Units', 'normalized', 'Position',  [0.855, 0.965, 0.1, 0.02]);
set(FO.stateAxisActiveCheckbox, 'Callback', {@ToggleStateAxisActive});

%status/action display (upper right)
FO.actionDisp = annotation('textbox', 'Units', 'normalized', 'Position', [0.85, 0.86, 0.135, 0.105], 'EdgeColor', 'none');

% Notificaton to press h for help
a = annotation('textbox', 'Position', [0.85          0.81          0.15         0.05], 'EdgeColor', 'none');
set(a, 'String', {'\fontsize{14}!Press \bf''h'' for help!';...
                    '\fontsize{14}!Press \bf''c'' to cancel'});


% Apparently unused - BW 2018
% FO.startLocDisp = annotation('textbox', 'Units', 'normalized', 'Position', [0.855, 0.7, 0.135, 0.1], 'EdgeColor', 'none');

%Guide regarding states/colors
FO.infoDisp = annotation('textbox', 'Position', [0.855, 0.7, 0.135, 0.1], 'EdgeColor', 'none');
info = {};
info{end + 1} = ['\color[rgb]{', num2str(colors.states{1}), '}1: Wake'];
info{end + 1} = ['\color[rgb]{', num2str(colors.states{2}), '}2: Drowzy/Light'];
info{end + 1} = ['\color[rgb]{', num2str(colors.states{3}), '}3: NREM'];
info{end + 1} = ['\color[rgb]{', num2str(colors.states{4}), '}4: Intermediate'];
info{end + 1} = ['\color[rgb]{', num2str(colors.states{5}), '}5: REM'];

set(FO.infoDisp, 'FontSize', 10, 'String', info);

%last click indicator
FO.lastClickDisp = annotation('textbox', 'Units', 'normalized', 'Position', [0.855, 0.68, 0.135, 0.03], 'EdgeColor', 'none');

%Go To Second Command and label
a = annotation('textbox', 'Units', 'normalized', 'Position', [0.855, 0.62, 0.135, 0.03], 'EdgeColor', 'none');
set(a, 'String', 'Go To Second:');
FO.gotosecondbox = uicontrol('Style', 'edit', 'Units', 'normalized', 'Position', [0.88, 0.605, 0.06, 0.025]);
set(FO.gotosecondbox, 'Callback', @goToSecond);

% Window length command and labe
a = annotation('textbox', 'Units', 'normalized', 'Position', [0.855, 0.57, 0.135, 0.03], 'EdgeColor', 'none');
set(a, 'String', 'Window Length (sec)');
FO.xlimbox = uicontrol('Style', 'edit', 'Units', 'normalized', 'Position', [0.88, 0.55, 0.06, 0.025]);
set(FO.xlimbox, 'Callback', {@changeXlim}, 'String', int2str(round(diff(FO.lims))));

%Smoothing windows settings stuff
Woptions =  [0, 5, 10, 15, 20, 30, 45, 60];
FO.Woptions = Woptions;
optString = [];
for I = 1:length(Woptions)
    optString = [optString, int2str(Woptions(I)),' secs|'];
end
optString = optString(1:(end - 1));
hanL = annotation('textbox', 'Units', 'normalized', 'Position', [0.855, 0.515, 0.135, 0.03], 'EdgeColor', 'none','String', 'Smoothing Window:');
FO.hanningWDisp = uicontrol('style', 'popup', 'Units', 'normalized', 'Position', [0.88, 0.505, 0.08, 0.01]);
set(FO.hanningWDisp, 'String', optString, 'CallBack', {@ChangeSmoothingWindow}, 'Value', find(Woptions == FO.hanningW));

%Overlay stuff
Ooptions = ['none|(5-10Hz)/(0.5-4Hz)|From scoreSleepStates|Choose from file'];
a = annotation('textbox', 'Units', 'normalized', 'Position', [0.855, 0.46, 0.1355, 0.03], 'EdgeColor', 'none');
set(a, 'String', 'Overlay Display:');
FO.overlayDisp = uicontrol('style', 'popup', 'Units', 'normalized', 'Position', [0.8800    0.45    0.0800    0.01]);
set(FO.overlayDisp, 'String', Ooptions, 'CallBack', {@OverlayDisplay}, 'Value', 1);

%Event stuff
Eoptions = ['none|1 (0 events)|2 (0 events)|3 (0 events)|4 (0 events)|5 (0 events)|6 (0 events)|7 (0 events)|8 (0 events)|9 (0 events)|10 (0 events)'];
a = annotation('textbox', 'Units', 'normalized', 'Position', [0.855, 0.403, 0.1355, 0.03], 'EdgeColor', 'none');
set(a, 'String', 'Event #:');
FO.eventDisp = uicontrol('style', 'popup', 'Units', 'normalized', 'Position', [0.8800    0.397    0.0800    0.01]);
set(FO.eventDisp, 'String', Eoptions, 'CallBack', {@EventNumber}, 'Value', 2);
FO.eventNum = 1;

% EEG stuff
%Set width of eeg display 
a = annotation('textbox', 'Units', 'normalized', 'Position', [0.87, 0.225, 0.135, 0.03], 'EdgeColor', 'none');
set(a, 'String', 'EEG Display Width (sec):');
FO.eegDisplayWidthBox = uicontrol('Style', 'edit', 'Units', 'normalized', 'Position', [0.88, 0.21, 0.06, 0.025]);
set(FO.eegDisplayWidthBox,'String',num2str(FO.eegDisplaySeconds))
set(FO.eegDisplayWidthBox, 'Callback', {@changeEEGDisplaySeconds});

%Toggle for whether or not to update eeg when clicking
FO.updateEegOnClickCheckbox = uicontrol('style', 'checkbox', 'String', 'Update EEG on Click', 'Units', 'normalized', 'Position',  [0.87, 0.185, 0.1, 0.02]);
set(FO.updateEegOnClickCheckbox, 'Callback', {@ToggleUpdateEeg});

%Save raw eeg for offline use
FO.saveEEGButton = uicontrol('style', 'pushbutton', 'String', 'Export Raw EEG', 'Units', 'normalized', 'Position',  [0.87, 0.152, 0.1, 0.03]);
set(FO.saveEEGButton, 'Callback', {@saveRawEEG});



% Buttons to scroll full screen widths
a = annotation('textbox', 'Units', 'normalized', 'Position', [0.87, 0.078, 0.2, 0.03], 'EdgeColor', 'none');
set(a, 'String', 'Scroll:');
FO.leftScreenOver = uicontrol('style', 'pushbutton', 'String', '<', 'Units', 'normalized', 'Position',  [0.898, 0.08, 0.038, 0.03]);
set(FO.leftScreenOver, 'Callback', {@leftScreenOver});
FO.rightScreenOver = uicontrol('style', 'pushbutton', 'String', '>', 'Units', 'normalized', 'Position',  [0.938, 0.08, 0.038, 0.03]);
set(FO.rightScreenOver, 'Callback', {@rightScreenOver});

%Undo/Redo state buttons
FO.undoButton = uicontrol('style', 'pushbutton', 'String', 'Undo State', 'Units', 'normalized', 'Position',  [0.87, 0.05, 0.1, 0.03]);
set(FO.undoButton, 'Callback', {@undoChange});
FO.redoButton = uicontrol('style', 'pushbutton', 'String', 'Redo State', 'Units', 'normalized', 'Position',  [0.87, 0.02, 0.1, 0.03]);
set(FO.redoButton, 'Callback', {@redoChange});

%???
for i = 1:length(FO.Chs)
    a = annotation('textbox', 'Units', 'Normalized');
    if iscell(FO.Chs)
        set(a, 'String', ['\bf\color{red}\fontsize{10}C', FO.Chs{i}], 'Position', position.eegCh{i}, 'EdgeColor', 'none');        
    else
        set(a, 'String', ['\bf\color{red}\fontsize{10}C', int2str(FO.Chs(i))], 'Position', position.eegCh{i}, 'EdgeColor', 'none');
    end
end
FO.eegWidthDisp = annotation('textbox', 'Units', 'Normalized');
set(FO.eegWidthDisp, 'String', ['\bf\color{red}\fontsize{11}', num2str(FO.eegDisplaySeconds), ' sec'], 'Position', position.eegWidth, 'EdgeColor', 'none');

%%%% Other stuff?

%set(FO.actionDisplay, 'String', {'\fontsize{12}\bfCurrent Action:', ' ', '\fontsize{20}Browse'});

FO.Events = [];
FO.CurrEventLines = {};
FO.Transitions = [];
FO.TransHistoryTracker = [];
FO.saxYLim = [min(FO.fo), max(FO.fo)];
FO.mpYLim = get(FO.max, 'YLim');
a = [];
for i = 1:length(nCh)
    a = [a; min(FO.eeg{i}), max(FO.eeg{i})];
end
FO.eegYLim = [min(a(:, 1)), max(a(:, 2))];


%% speeding things up... didn't change anything above to be safe
setappdata(FO.fig,'unsmoothedSpec',FO.unsmoothedSpec)
setappdata(FO.fig,'spec',FO.spec)
setappdata(FO.fig,'eeg',FO.eeg)

FO = rmfield(FO,'spec');
FO = rmfield(FO,'unsmoothedSpec');%access only when needed using appdata now
FO = rmfield(FO,'eeg');%access only when needed using appdata now
% FO = rmfield(FO,'eegX');%recalculate on the fly using:   eegX = (1:length(FO.eeg{i}))/(FO.eegFS/FO.downsample);
%%
guidata(FO.fig, FO); 


if FO.EegUpdateBoolean
    FO = updateEEG(FO);
end
FO = UpdateGUI(FO);
% set(FO.sax{1}, 'XLim', FO.lims);
set(FO.max,'xticklabel',num2str(get(FO.max,'xtick')'));
% set(FO.sax{end},'xticklabel',num2str(get(FO.sax{end},'xtick')'));

%set(FO.eax{end},'xticklabel',num2str(get(FO.eax{end},'xtick')'));



end


function DefKey(fig, e)
% obj = editorFigure;  FO = guidata(obj); 
FO = guidata(fig);

switch e.Key
    case 'uparrow'
        if strcmpi(FO.currAction, 'FreqResize')
            ResizeFreqY(1);
            obj = editorFigure;  FO = guidata(obj); 
        else
            for i = 1:FO.nCh
                v = caxis(gca); caxis(gca, v - 0.1);
            end
        end
    case 'downarrow'
        if strcmpi(FO.currAction, 'FreqResize')
            ResizeFreqY(-1);
            obj = editorFigure;  FO = guidata(obj); 
        else
            for i = 1:FO.nCh
                v = caxis(gca); caxis(gca, v + 0.1);
            end
        end
    case 'z'
        if strcmpi(FO.currAction, 'Browse');
            for i = 1:FO.nCh
                axes(FO.sax{i});
            end
            %zoom;
            FO.currAction = 'Zoom';
            
        else
            for i = 1:FO.nCh
                axes(FO.sax{i});
            end
            
            if isempty(FO.startLocation)
                FO.currAction = 'Browse';
            else
                FO.currAction = 'Add';
            end
        end
    case 'rightarrow'
        l = get(FO.sax{1}, 'XLim');
        l = l + 0.15*diff(l);
        if l(1) < FO.lims(1)
            l(1) = FO.lims(1);
        end
        if l(2) > FO.lims(2)
            l(2) = FO.lims(2);
        end
        set(FO.sax{1}, 'XLim', l);
%         guidata(FO.fig, FO); 
        if FO.EegUpdateBoolean
            FO = updateEEG(FO);
        end
%         obj = editorFigure;  FO = guidata(obj); 
        % updateMidline([]);
    case 'leftarrow'
        l = get(FO.sax{1}, 'XLim');
        l = l - 0.15*diff(l);
        if l(1) < FO.lims(1)
            l(1) = FO.lims(1);
        end
        if l(2) > FO.lims(2)
            l(2) = FO.lims(2);
        end
        set(FO.sax{1}, 'XLim', l);
%         guidata(FO.fig, FO); 
        if FO.EegUpdateBoolean
            FO = updateEEG(FO,nextE);
        end        
%         obj = editorFigure;  FO = guidata(obj); 
        %    updateMidline([]);
    case '1'
        FO.currentState = 1;
        FO.currAction = 'Add';
        FO.stateAxisToggleModeBool = logical(0);
        
        set(FO.fig,'Pointer','arrow');
        FO.zoomState = 0;
        set(FO.fig, 'Name', ['States: ', FO.baseName, ' - Add State 1']);
    case '2'
        FO.currentState = 2;
        FO.currAction = 'Add';
        FO.stateAxisToggleModeBool = logical(0);
        
        set(FO.fig,'Pointer','arrow');
        set(FO.fig, 'Name', ['States: ', FO.baseName, ' - Add State 2']);
    case '3'
        FO.currentState = 3;
        FO.currAction = 'Add';
        FO.stateAxisToggleModeBool = logical(0);
        
        set(FO.fig,'Pointer','arrow');
        FO.zoomState = 0;
        set(FO.fig, 'Name', ['States: ', FO.baseName, ' - Add State 3']);
    case '4'
        FO.currentState = 4;
        FO.currAction = 'Add';
        FO.stateAxisToggleModeBool = logical(0);
        
        set(FO.fig,'Pointer','arrow');
        FO.zoomState = 0;
        set(FO.fig, 'Name', ['States: ', FO.baseName, ' - Add State 4']);
    case '5'
        FO.currentState = 5;
        FO.currAction = 'Add';
        FO.stateAxisToggleModeBool = logical(0);
        
        set(FO.fig,'Pointer','arrow');
        FO.zoomState = 0;
        set(FO.fig, 'Name', ['States: ', FO.baseName, ' - Add State 5']);
    case '0'
        FO.currentState = 0;
        FO.currAction = 'Add';
        
        set(FO.fig,'Pointer','arrow');
        FO.zoomState = 0;
        set(FO.fig, 'Name', ['States: ', FO.baseName, ' - Add State 0']);
    case 'e'
        FO.currentState = 0;
        if strcmp(FO.currAction, 'AddEvent')
            if isempty(FO.startLocation)
                FO.currAction = 'Browse';
            else
                FO.currAction = 'Add';
            end
            
        else
            if length(FO.eventNum) == 1
                FO.currAction = 'AddEvent';
                set(gcf, 'Pointer', 'crosshair');
            else
                warndlg('No event # selected');
            end
        end
        FO = ResetStateAxisClicabilityByCheckboxStatus(FO);
    case 'd'
        if strcmp(FO.currAction, 'DeleteEvent')
            if isempty(FO.startLocation)
                FO.currAction = 'Browse';
            else
                FO.currAction = 'Add';
            end
        else
            if ~isempty(FO.Events)
                if sum(FO.Events(:, 1) == FO.eventNum) > 0
                    skullCursor;
                    FO.currAction = 'DeleteEvent';
                else
                    warndlg('There are currently no events displayed for you to delete');
                end
            else
                warndlg('There are currently no events displayed for you to delete');
            end
        end
        FO = ResetStateAxisClicabilityByCheckboxStatus(FO);

    case {'c', 'escape'}
        FO.currAction = 'Browse';
        if ~isempty(FO.startLine)
            for i = 1:length(FO.startLine)
                delete(FO.startLine{i});
            end
            FO.startLine = {};
            
        end
        FO = ResetStateAxisClicabilityByCheckboxStatus(FO);
    case 'a'
        FO = ViewAutoScoreThresholds(gcf);
    case 'f'
        if strcmpi(FO.currAction, 'FreqResize')
            FO.currAction = 'Browse';
        else
            FO.currAction = 'FreqResize';
        end
    case 'u'
        undoChange;
        obj = editorFigure;  FO = guidata(obj); 
        FO = ResetStateAxisClicabilityByCheckboxStatus(FO);
    case 'r'
        for q = 1:length(FO.sax)
            set(FO.sax{q}, 'XLim', FO.lims);
        end
%         set(FO.sax{1}, 'XLim', FO.lims);      
    case 's'
        saveStates;
        obj = editorFigure;  FO = guidata(obj); 
    case 'l'
        LoadStates;
        obj = editorFigure;  FO = guidata(obj); 
        FO = ResetStateAxisClicabilityByCheckboxStatus(FO);
    case 'n'
        nextEvent;
    case 'p'
        previousEvent;
    case 'hyphen'
        f = find(histc(FO.eegDisplaySeconds, [0, 0.26, 2.1, 5.1, 15.1, 30.1,  60.1]) == 1);
        switch f
            case 1
                delta = 0;
            case 2
                delta = 0.25;
            case 3
                delta = 0.5;
            case 4
                delta = 1;
            case 5
                delta = 2.5;
            case 6
                delta = 5;
        end
        
        FO.eegDisplaySeconds = FO.eegDisplaySeconds - delta;
        guidata(FO.fig, FO); 
        if FO.EegUpdateBoolean
            FO = updateEEG(FO,mean(get(FO.eax{1}, 'XLim')));
        end
        FO = UpdateGUI(FO);
        return;
        
    case 'equal'
        f = find(histc(FO.eegDisplaySeconds, [0, 0.24, 1.99, 4.99, 14.99, 29.9,  60]) == 1);
        switch f
            case 2
                delta = 0.25;
            case 3
                delta = 0.5;
            case 4
                delta = 1;
            case 5
                delta = 2.5;
            case 6
                delta = 5;
            case 7
                delta = 0;
        end 
        
        FO.eegDisplaySeconds = FO.eegDisplaySeconds + delta;
        guidata(FO.fig, FO); 
        
        if FO.EegUpdateBoolean
            FO = updateEEG(FO,mean(get(FO.eax{1}, 'XLim')));
        end
        FO = UpdateGUI(FO);;
        return;
        
    case 'h'
        helpFig = figure('Position', [300    50   520   750], 'MenuBar', 'none');
        a = annotation('textbox', 'Units', 'normalized');
        set(a, 'Position', [0.025 0.05 0.95 0.95], 'EdgeColor', 'none');
        set(a, 'String', {'\fontsize{14}\bfWelcome to StateEditor!\fontsize{10}\rm'...
            ' '...
            '''\bfSingle-Click\rm''-- Center view on click point'...
            ' ',...
            '''\bfClick-and-Hold\rm''-- Drag currently visible ''xlim'' extent(applied to either spectral'...
            '        or lfp windows depending on mouse position).'...
            ' '...
            '''\bfScroll-Wheel\rm''-- Zoom in or out (applied to either spectral or lfp windows depending'...
            '        on click position).'...
            ' '...
            '''\bfLeftArrow\rm''-- Move view left'...
            '''\bfRightArrow\rm''-- Move view right'...
            ' '...
            '''\bfUpArrow\rm''-- Increase color limits'...
            '''\bfDownArrow\rm''-- Decrease color limits'...
            ' '...
            '\bf''1'', ''2'', ''3'', ''4'' or ''5''\rm',...
            '       Add State - First click adds first bound, second click adds second bound.'...
            '       Press ''\bfC'' \rmto cancel addition.'...
            ' '...
            '\bf''0''\rm--Delete state labels (add state 0)'...
            ' '...
            '''\bfZ''\rm-- Toggle Zoom ON/OFF',...
            '       Left click zoom in. Right click zoom out. Hold and drag to select zoom area.'...
            '       Double left click: fast zoom in. Double right click: reset full X extent.'... 
            ' '...
            '''\bfR''\rm-- Reset X limits to full extent',...
            ' '...
            '''\bfF\rm''-- Toggle frequency edit mode. ''UpArrow''- Increase Freq. extent'...
            '       ''DownArrow''- Decrease Freq. extent'...
            ' '...
            '''\bf- or =\rm''-- Increase/decrease the extent of LFP display(s).'...
            ' '...
            '''\bfE\rm''-- Add event (the number is determined by the Event # list on the right'...
            '       panel.'...
            ' '...
            '''\bfD\rm''-- Delete event from currently selected event number.'...
            ' '...
            '''\bfN or P\rm''-- View next/Previous event (of currently selected event #)'...
            ' '...
            '''\bfS''\rm-- Save state vector/events/transitions to file',...
            ' '...
            '''\bfL''\rm-- Load state vector/events/transitions from file',...
            ' '...
            '''\bfA''\rm-- Autoscoring parameters: View and manipulate',...
            ' '...
            'Also note the editable fields and lists on the right hand panel!'
                
            });
        uiwait(helpFig);
        obj = editorFigure;  FO = guidata(obj); 
end
guidata(FO.fig, FO);
FO = UpdateGUI(FO);
end



function FO = updateEEG(FO,varargin)
% obj = editorFigure;  FO = guidata(obj); 
% try
    eeg = getappdata(FO.fig,'eeg');
    eegX = (1:length(eeg{1}))/(FO.eegFS/FO.downsample);
% catch
%     eeg = FO.eeg;
%     eegX = FO
% end

if isempty(varargin)
    pos = mean(get(FO.sax{1}, 'XLim'));
else
    pos = varargin{1};
end
low = pos - FO.eegDisplaySeconds/2;
high = pos + FO.eegDisplaySeconds/2;
if low < FO.lims(1)
    high = high + (FO.lims(1) + low);
    low = FO.lims(1);
else
    if high > FO.lims(2)
        low = low + (FO.lims(2) - high);
        high = FO.lims(2);
    end
end

lowMargin = low - 60;
highMargin = high + 60;
for i = 1:FO.nCh
    set(FO.Eplot{i}, 'XData', eegX(eegX >= lowMargin & eegX <= highMargin), 'YData', eeg{i}(eegX >= lowMargin & eegX <= highMargin));
    l1 = [min(eeg{i}(eegX >= low & eegX <= high)), max(eeg{i}(eegX >= low & eegX <= high))];
    set(FO.eax{i}, 'YLim', l1);
    set(FO.eax{i}, 'XLim', [pos - FO.eegDisplaySeconds/2, pos + FO.eegDisplaySeconds/2]);
end

% set(FO.max,'xticklabel',num2str(get(FO.max,'xtick')'));
% set(FO.sax{end},'xticklabel',num2str(get(FO.sax{end},'xtick')'));
set(FO.eax{end},'xticklabel',num2str(get(FO.eax{end},'xtick')'));

lims1 = get(FO.sax{1}, 'XLim');
perc = (pos - lims1(1))/diff(lims1);
newL = (diff(FO.xplotLims)*perc) + FO.xplotLims(1);

for i = 1:length(FO.sMidline)
    set(FO.sMidline{i}, 'X', [newL, newL]);
end
set(FO.mMidline, 'X', [newL, newL]);


h = get(gcf, 'Children');
try
    h = [FO.lineParent; h(h ~= FO.lineParent)];
    warning('off', 'MATLAB:hg:default_child_strategy:IllegalPermutation')
    set(gcf, 'Children', h);
catch
end
set(FO.eegDisplayWidthBox,'String',FO.eegDisplaySeconds);%update display



% for i = 1:FO.nCh
%     set(FO.Eplot{i}, 'XData', eegX(eegX >= low & eegX <= high));
%     set(FO.Eplot{i}, 'YData', eeg{i}(eegX >= low & eegX <= high));
%     l1 = [min(eeg{i}(eegX >= low & eegX <= high)), max(eeg{i}(eegX >= low & eegX <= high))];
%     set(FO.eax{i}, 'YLim', l1);
%     set(FO.eax{i}, 'XLim', [pos - FO.eegDisplaySeconds/2, pos + FO.eegDisplaySeconds/2]);
% end

% guidata(FO.fig, FO); 
end


function MouseClick(obj, ev)
st = dbstack;%make sure not overloading thestateeditor
if length(st)>1
    for idx = 2:length(st)
        if strcmp(st(idx).file,[mfilename,'.m'])%if state editor is already running
            disp('You clicked while SleepScope was still busy, click later')
            return
        end
    end
end

% obj = editorFigure;  
FO = guidata(obj); 
global isClicking
persistent chk lastButton

if ~strcmpi(get(FO.fig, 'SelectionType'), 'open')
    lastButton = get(FO.fig, 'SelectionType');
end
% updateEegToClick = 1;
isClicking = 1;

clickType = [];
holdC = get(FO.fig, 'CurrentPoint');
if isempty(chk)
    chk = 1;
    pause(0.25);
    if chk == 1
        if isClicking == 0
            
            clickType = 'Single';
            
        else
            clickType = 'Hold';
        end
        
        chk = [];
    end
else
    chk = [];
    clickType = 'Double';
end
if strcmpi(clickType, 'Double')
    return;
end

if isempty(clickType)
    clickType = 'Double';
end


c = get(FO.fig, 'CurrentPoint');

clickloc = [];
if FO.stateAxisToggleModeBool
    xy = FO.lax.Position;
    xs = [xy(1) xy(1) xy(1)+xy(3) xy(1)+xy(3)];
    ys = [xy(2) xy(2)+xy(4) xy(2)+xy(4) xy(2)];
    inp = inpolygon(c(1),c(2),xs,ys);%if in top axes
    if inp
        clickloc = 'activestateaxes';
    end
end
    %get coordinate in that axes
if isempty(clickloc)
    xG = (c(1) >= FO.xplotLims(1)) & (c(1) <=  FO.xplotLims(2));
    yG = sum((c(2) >= FO.yplotLims(:, 1)) & c(2) <= FO.yplotLims(:, 2)) == 1;
    clickloc = 'outside';
    if ~(xG && yG)

        yG = sum((c(2) >= FO.yplotLFPLims(:, 1)) & c(2) <= FO.yplotLFPLims(:, 2)) ~= 0;
        if ~(xG && yG)
            return;
        else
            clickloc = 'timeaxes';
        end
    end
end

% %taking care of weird error I can't figure out -BW
% if strcmp('browse',lower(FO.currAction))
% %     if ~isempty(strfind(get(FO.fig,'name'),'Add State'))
%     if ~isempty(FO.startLine)
%         FO.startLine = {};
%     end
% end


switch(clickloc)
    case 'outside'
        d = (c(1) - FO.xplotLims(1))./diff(FO.xplotLims);
        xl = get(FO.sax{1}, 'XLim');
        pointTo = xl(1) + (diff(xl)*d);
        button = lastButton;
        
        
        switch(FO.currAction);
            case 'Add'
                switch(clickType)
                    case 'Single'
                        FO = addStateLine(FO,pointTo);
                    case 'Double'
                        FO = addStateLine(FO,pointTo);
                    case 'Hold'
                        c = holdC;
                        d = (c(1) - FO.xplotLims(1))./diff(FO.xplotLims);
                        xl = get(FO.sax{1}, 'XLim');
                        pointTo = xl(1) + (diff(xl)*d);
                        origin = xl;
                        while isClicking == 1
                            set(gcf, 'Pointer', 'fleur');
                            c = get(gcf, 'CurrentPoint');
                            d = (c(1) - FO.xplotLims(1))./diff(FO.xplotLims);
                            newPoint = xl(1) + (diff(xl)*d);
                            delta = pointTo - newPoint;
                            
                            if ((origin(1) + delta) >= FO.lims(1)) & ((origin(2) + delta) <= FO.lims(2))
                                set(FO.sax{1}, 'XLim', [origin(1) + delta, origin(2) + delta]);
                            end
                            set(FO.max,'xticklabel',num2str(get(FO.max,'xtick')'));
%                             set(FO.sax{end},'xticklabel',num2str(get(FO.sax{end},'xtick')'));
                            pause(0.025);
                        end
                        set(gcf, 'Pointer', 'arrow');
                        if FO.EegUpdateBoolean
                            FO = updateEEG(FO,mean(get(FO.sax{1}, 'XLim')));
                        end
%                         updateEegToClick = 0;
                end
            case 'AddEvent'
                switch(clickType)
                    case 'Single'
                        FO = addEvent(FO,pointTo);
                    case 'Double'
                        FO = addEvent(FO,pointTo);
                    case 'Hold'
                        c = holdC;
                        d = (c(1) - FO.xplotLims(1))./diff(FO.xplotLims);
                        xl = get(FO.sax{1}, 'XLim');
                        pointTo = xl(1) + (diff(xl)*d);
                        origin = xl;
                        while isClicking == 1
                            set(gcf, 'Pointer', 'fleur');
                            c = get(gcf, 'CurrentPoint');
                            d = (c(1) - FO.xplotLims(1))./diff(FO.xplotLims);
                            newPoint = xl(1) + (diff(xl)*d);
                            delta = pointTo - newPoint;
                            
                            if ((origin(1) + delta) >= FO.lims(1)) & ((origin(2) + delta) <= FO.lims(2))
                                set(FO.sax{1}, 'XLim', [origin(1) + delta, origin(2) + delta]);
                            end
                            set(FO.max,'xticklabel',num2str(get(FO.max,'xtick')'));
%                             set(FO.sax{end},'xticklabel',num2str(get(FO.sax{end},'xtick')'));
                            pause(0.025);
                        end
                        set(gcf, 'Pointer', 'crosshair');
                        if FO.EegUpdateBoolean
                            FO = updateEEG(FO,mean(get(FO.sax{1}, 'XLim')));
                        end
%                         updateEegToClick = 0;
                end
            case 'DeleteEvent'
                switch(clickType)
                    case 'Single'
                        FO = deleteEvent(FO,pointTo);
                    case 'Double'
                        FO = deleteEvent(FO,pointTo);
                    case 'Hold'
                        c = holdC;
                        d = (c(1) - FO.xplotLims(1))./diff(FO.xplotLims);
                        xl = get(FO.sax{1}, 'XLim');
                        pointTo = xl(1) + (diff(xl)*d);
                        origin = xl;
                        while isClicking == 1
                            set(gcf, 'Pointer', 'fleur');
                            c = get(gcf, 'CurrentPoint');
                            d = (c(1) - FO.xplotLims(1))./diff(FO.xplotLims);
                            newPoint = xl(1) + (diff(xl)*d);
                            delta = pointTo - newPoint;
                            
                            if ((origin(1) + delta) >= FO.lims(1)) & ((origin(2) + delta) <= FO.lims(2))
                                set(FO.sax{1}, 'XLim', [origin(1) + delta, origin(2) + delta]);
                            end
                            set(FO.max,'xticklabel',num2str(get(FO.max,'xtick')'));
%                             set(FO.sax{end},'xticklabel',num2str(get(FO.sax{end},'xtick')'));
                            pause(0.025);
                        end
                        set(gcf, 'Pointer', 'crosshair');
                        if FO.EegUpdateBoolean
                            FO = updateEEG(FO,mean(get(FO.sax{1}, 'XLim')));
                        end
%                         updateEegToClick = 0;
                end
            case 'Zoom'
                switch(clickType)
                    case 'Single'
                        switch(button)
                            case 'alt'
                                xl = xl*1.25;
                                X1 = ((pointTo) - diff(xl)/2);
                                X2 = ((pointTo) + diff(xl)/2);
                                if X1 < FO.lims(1)
                                    X2 = X2 + (FO.lims(1) - X1);
                                    X1 = FO.lims(1);
                                end
                                
                                if X2 > FO.lims(2)
                                    X1 = X1 - (X2 - FO.lims(2));
                                    X2 = FO.lims(2);
                                end
                                if X1 < FO.lims(1)
                                    X1 = FO.lims(1);
                                end
                                set(FO.sax{1}, 'XLim', [X1, X2]);
                            case 'normal'
                                xl = xl*0.75;
                                X1 = ((pointTo) - diff(xl)/2);
                                X2 = ((pointTo) + diff(xl)/2);
                                if X1 < FO.lims(1)
                                    X2 = X2 + (FO.lims(1) - X1);
                                    X1 = FO.lims(1);
                                end
                                
                                if X2 > FO.lims(2)
                                    X1 = X1 - (X2 - FO.lims(2));
                                    X2 = FO.lims(2);
                                end
                                
                                if X1 < FO.lims(1)
                                    X1 = FO.lims(1);
                                end
                                
                            newrange = [X1, X2];
                            for idx = 1:length(FO.sax)
                                set(FO.sax{idx}, 'XLim', newrange);  %action step: set axis1, if there are other axes, updateEEG will set any other axes to match it
                            end
                            set(FO.max, 'XLim', newrange);
                            set(FO.lax, 'XLim', newrange);

                        end
                    case 'Double'
                        switch(button)
                            case 'alt'
                                set(FO.sax{1}, 'XLim', FO.lims);
                            case 'normal'
                                xl = xl*0.25;
                                X1 = ((pointTo) - diff(xl)/2);
                                X2 = ((pointTo) + diff(xl)/2);
                                if X1 < FO.lims(1)
                                    X2 = X2 + (FO.lims(1) - X1);
                                    X1 = FO.lims(1);
                                end
                                
                                if X2 > FO.lims(2)
                                    X1 = X1 - (X2 - FO.lims(2));
                                    X2 = FO.lims(2);
                                end
                                
                                if X1 < FO.lims(1)
                                    X1 = FO.lims(1);
                                end
                                newrange = [X1, X2];
                                for idx = 1:length(FO.sax)
                                    set(FO.sax{idx}, 'XLim', newrange);  %action step: set axis1, if there are other axes, updateEEG will set any other axes to match it
                                end
                                set(FO.max, 'XLim', newrange);
                                set(FO.lax, 'XLim', newrange);

                        end
%                     case 'Hold'
%                         switch(button)
%                             case 'normal'
%                                 if FO.EegUpdateBoolean
%                                     FO = updateEEG(FO);
%                                 end
%                                 set(gcf, 'Pointer', 'circle');
%                                 point1 = get(gcf,'CurrentPoint');    % button down detected
% %                                 finalRect = rbbox;                   % return figure units
%                                 point2 = get(gcf,'CurrentPoint');    % button up detected
%                                 point1 = point1(1,1);
%                                 point2 = point2(1,1);
%                                 d1 = (point1 - FO.xplotLims(1))./diff(FO.xplotLims);
%                                 d2 = (point2 - FO.xplotLims(1))./diff(FO.xplotLims);
%                                 xl = get(FO.sax{1}, 'XLim');
%                                 pointTo1 = xl(1) + (diff(xl)*d1);
%                                 pointTo2 = xl(1) + (diff(xl)*d2);
%                                 if pointTo1 > pointTo2
%                                     p = pointTo2;
%                                     pointTo2 = pointTo1;
%                                     pointTo1 = p;
%                                 end
%                                 if pointTo1 < FO.lims(1)
%                                     pointTo1 = FO.lims(1);
%                                 end
%                                 if pointTo2 > FO.lims(2)
%                                     pointTo2 = FO.lims(2);
%                                 end
%                                 set(gcf, 'Pointer', 'crosshair');
%                                 
%                                 newrange = [pointTo1, pointTo2];
%                                 for idx = 1:length(FO.sax)
%                                     set(FO.sax{idx}, 'XLim', newrange);  %action step: set axis1, if there are other axes, updateEEG will set any other axes to match it
%                                 end
%                                 set(FO.max, 'XLim', newrange);
% %                                 set(FO.sax{1}, 'XLim', [pointTo1, pointTo2]);
%                         end
                end
                
            case 'Browse'
                if strcmp(clickType, 'Double')
                    clickType = 'Single';
                end
                switch(clickType)
                    case 'Single'
                        if (((pointTo) - diff(xl)/2) >= FO.lims(1)) & (((pointTo) + diff(xl)/2) <= FO.lims(2))
                            newx = [((pointTo) - diff(xl)/2), ((pointTo) + diff(xl)/2)];
%                             set(FO.sax{1}, 'XLim', newx);

                            for idx = 1:length(FO.sax)
                                set(FO.sax{idx}, 'XLim', newx);  
                            end
                            set(FO.max, 'XLim', newx);
                            set(FO.lax, 'XLim', newx);

                        end
                    case 'Hold'
                        if FO.EegUpdateBoolean
                            FO = updateEEG(FO);
                        end
                        c = holdC;
                        d = (c(1) - FO.xplotLims(1))./diff(FO.xplotLims);
                        thisax = gca;
                        xl = get(thisax, 'XLim');
                        pointTo = xl(1) + (diff(xl)*d);
                        origin = xl;
                        while isClicking == 1
                            set(gcf, 'Pointer', 'fleur');
                            c = get(gcf, 'CurrentPoint');
                            d = (c(1) - FO.xplotLims(1))./diff(FO.xplotLims);
                            newPoint = xl(1) + (diff(xl)*d);
                            delta = pointTo - newPoint;
%                             set(FO.max,'xticklabel',num2str(get(FO.max,'xtick')'));
%                             set(FO.sax{end},'xticklabel',num2str(get(FO.sax{end},'xtick')'));
                            if ((origin(1) + delta) >= FO.lims(1)) & ((origin(2) + delta) <= FO.lims(2))
                                set(thisax, 'XLim', [origin(1) + delta, origin(2) + delta]);
                            end
%                             set(FO.max,'xticklabel',num2str(get(FO.max,'xtick')'));
%                             set(FO.sax{end},'xticklabel',num2str(get(FO.sax{end},'xtick')'));
                            
                            pause(0.01);
                        end
                        set(gcf, 'Pointer', 'hand');
                        newx = get(thisax,'XLim');
                        for idx = 1:length(FO.sax)
                            set(FO.sax{idx}, 'XLim', newx);  
                        end
                        set(FO.max, 'XLim', newx);
                        set(FO.lax, 'XLim', newx);

                        if FO.EegUpdateBoolean
                            FO = updateEEG(FO,mean(get(FO.sax{1}, 'XLim')));
                        end
%                         updateEegToClick = 0;
                end
        end
    case 'timeaxes'
        d = (c(1) - FO.xplotLims(1))./diff(FO.xplotLims);
        xl = get(FO.eax{1}, 'XLim');
        pointTo = xl(1) + (diff(xl)*d);
        button = lastButton;
        switch(FO.currAction);
            case 'Add'
                switch(clickType)
                    case 'Single'
                        FO = addStateLine(FO,pointTo);
                    case 'Hold'
                        c = holdC;
                        d = (c(1) - FO.xplotLims(1))./diff(FO.xplotLims);
                        xl = get(FO.eax{1}, 'XLim');
                        pointTo = xl(1) + (diff(xl)*d);
                        origin = xl;
                        while isClicking == 1
                            set(gcf, 'Pointer', 'fleur');
                            c = get(gcf, 'CurrentPoint');
                            d = (c(1) - FO.xplotLims(1))./diff(FO.xplotLims);
                            newPoint = xl(1) + (diff(xl)*d);
                            delta = pointTo - newPoint;
                            
                            if ((origin(1) + delta) >= FO.lims(1)) & ((origin(2) + delta) <= FO.lims(2))
                                set(FO.eax{1}, 'XLim', [origin(1) + delta, origin(2) + delta]);
                            end
                            pause(0.025);
                        end
                        set(gcf, 'Pointer', 'arrow');
                end
            case 'AddEvent'
                switch(clickType)
                    case 'Single'
                        FO = addEvent(FO,pointTo);
                    case 'Double'
                        FO = addEvent(FO,pointTo);
                    case 'Hold'
                        c = holdC;
                        d = (c(1) - FO.xplotLims(1))./diff(FO.xplotLims);
                        xl = get(FO.eax{1}, 'XLim');
                        pointTo = xl(1) + (diff(xl)*d);
                        origin = xl;
                        while isClicking == 1
                            set(gcf, 'Pointer', 'fleur');
                            c = get(gcf, 'CurrentPoint');
                            d = (c(1) - FO.xplotLims(1))./diff(FO.xplotLims);
                            newPoint = xl(1) + (diff(xl)*d);
                            %    updateEEG(newPoint);
                            delta = pointTo - newPoint;
                            
                            if ((origin(1) + delta) >= FO.lims(1)) & ((origin(2) + delta) <= FO.lims(2))
                                set(FO.eax{1}, 'XLim', [origin(1) + delta, origin(2) + delta]);
                            end
                            set(FO.eax{end},'xticklabel',num2str(get(FO.eax{end},'xtick')'));
                            pause(0.025);
                        end
                        
                        set(gcf, 'Pointer', 'crosshair');
                end
            case 'DeleteEvent'
                switch(clickType)
                    case 'Single'
                        FO = deleteEvent(pointTo);
                    case 'Double'
                        FO = deleteEvent(pointTo);
                    case 'Hold'
                        c = holdC;
                        d = (c(1) - FO.xplotLims(1))./diff(FO.xplotLims);
                        xl = get(FO.eax{1}, 'XLim');
                        pointTo = xl(1) + (diff(xl)*d);
                        origin = xl;
                        while isClicking == 1
                            set(gcf, 'Pointer', 'fleur');
                            c = get(gcf, 'CurrentPoint');
                            d = (c(1) - FO.xplotLims(1))./diff(FO.xplotLims);
                            newPoint = xl(1) + (diff(xl)*d);
                            %    updateEEG(newPoint);
                            delta = pointTo - newPoint;
                            
                            if ((origin(1) + delta) >= FO.lims(1)) & ((origin(2) + delta) <= FO.lims(2))
                                set(FO.eax{1}, 'XLim', [origin(1) + delta, origin(2) + delta]);
                            end
                            set(FO.eax{end},'xticklabel',num2str(get(FO.eax{end},'xtick')'));
                            pause(0.025);
                        end
                        
                        skullCursor;
                end
            case 'Browse'
                if strcmp(clickType, 'Double')
                    clickType = 'Single';
                end
                switch(clickType)
                    case 'Single'
                        if (((pointTo) - diff(xl)/2) >= FO.lims(1)) & (((pointTo) + diff(xl)/2) <= FO.lims(2))
                            newx = [((pointTo) - diff(xl)/2), ((pointTo) + diff(xl)/2)];
%                             set(FO.eax{1}, 'XLim', [((pointTo) - diff(xl)/2), ((pointTo) + diff(xl)/2)]);
                            
                            for idx = 1:length(FO.sax)
                                set(FO.sax{idx}, 'XLim', newx);  
                            end
                            set(FO.max, 'XLim', newx);
                            set(FO.lax, 'XLim', newx);
                            
                        end
                    case 'Hold'
                        c = holdC;
                        d = (c(1) - FO.xplotLims(1))./diff(FO.xplotLims);
                        xl = get(FO.eax{1}, 'XLim');
                        pointTo = xl(1) + (diff(xl)*d);
                        origin = xl;
                        while isClicking == 1
                            set(gcf, 'Pointer', 'fleur');
                            c = get(gcf, 'CurrentPoint');
                            d = (c(1) - FO.xplotLims(1))./diff(FO.xplotLims);
                            newPoint = xl(1) + (diff(xl)*d);
                            %    updateEEG(newPoint);
                            delta = pointTo - newPoint;
                            
                            if ((origin(1) + delta) >= FO.lims(1)) & ((origin(2) + delta) <= FO.lims(2))
                                newx = [origin(1) + delta, origin(2) + delta];
%                                 set(FO.eax{1}, 'XLim', [origin(1) + delta, origin(2) + delta]);
                                for idx = 1:length(FO.sax)
                                    set(FO.sax{idx}, 'XLim', newx);  
                                end
                                set(FO.max, 'XLim', newx);
                                set(FO.lax, 'XLim', newx);
                            
                            
                            end
                            pause(0.025);
                        end
                        
                        set(FO.eax{end},'xticklabel',num2str(get(FO.eax{end},'xtick')'));
                        set(gcf, 'Pointer', 'hand');
                        
                end
        end
        pointTo = mean(get(FO.eax{1}, 'XLim'));
        if FO.EegUpdateBoolean
            FO = updateEEG(FO,pointTo);
        end
        xl = (get(FO.sax{1}, 'XLim'));
        if (((pointTo) - diff(xl)/2) >= FO.lims(1)) & (((pointTo) + diff(xl)/2) <= FO.lims(2))
            set(FO.sax{1}, 'XLim', [((pointTo) - diff(xl)/2), ((pointTo) + diff(xl)/2)]);
        end
    case 'activestateaxes'
        d = (c(1) - FO.xplotLims(1))./diff(FO.xplotLims);
        xl = get(FO.lax, 'XLim');
        pointTo = xl(1) + (diff(xl)*d);
        pointTo = round(pointTo);
        
        FO = ChangeThisStateAssigmnent_Setup(FO,pointTo);
end
% obj = editorFigure;  FO = guidata(obj); ;
% disp('after obj')    


FO.clickPoint = pointTo;
if FO.EegUpdateBoolean
%     disp('before updateEEG')
    FO = updateEEG(FO,pointTo);
%     disp('after updateEEG')    
end


%Set GUI
% disp('before FO = UpdateText(FO);')
FO = UpdateGUI(FO);
guidata(obj, FO);
% dbstack
% disp('END')
end

function MouseScroll(obj, src)
st = dbstack;%make sure not overloading thestateeditor
if length(st)>1
    for idx = 2:length(st)
        if strcmp(st(idx).file,[mfilename,'.m'])%if state editor is already running
            disp('You scrolled while SleepScope was still busy, click later')
            return
        end
    end
end

% obj = editorFigure;  
FO = guidata(obj);

c = get(FO.fig, 'CurrentPoint');
xG = (c(1) >= FO.xplotLims(1)) & (c(1) <=  FO.xplotLims(2));
yG = sum((c(2) >= FO.yplotLims(:, 1)) & c(2) <= FO.yplotLims(:, 2)) == 1;
scrollLoc = 0;
if ~(xG && yG)
    yG = sum((c(2) >= FO.yplotLFPLims(:, 1)) & c(2) <= FO.yplotLFPLims(:, 2)) ~= 0;
    if ~(xG && yG)
        return;
    else
        scrollLoc = 1;
    end
end
switch scrollLoc
    case 0
        d = (c(1) - FO.xplotLims(1))./diff(FO.xplotLims);
        xl = get(FO.sax{1}, 'XLim');
        pointTo = xl(1) + (diff(xl)*d);
        
        if src.VerticalScrollCount > 0
            xl = xl*1.25;
            X1 = ((pointTo) - diff(xl)/2);
            X2 = ((pointTo) + diff(xl)/2);
            if X1 < FO.lims(1)
                X2 = X2 + (FO.lims(1) - X1);
                X1 = FO.lims(1);
            end
            
            if X2 > FO.lims(2)
                X1 = X1 - (X2 - FO.lims(2));
                X2 = FO.lims(2);
            end
            if X1 < FO.lims(1)
                X1 = FO.lims(1);
            end
            
            
            newx = [X1, X2];           
            for idx = 1:length(FO.sax)
                set(FO.sax{idx}, 'XLim', newx);  
            end
            set(FO.max, 'XLim', newx);
            set(FO.lax, 'XLim', newx);
%             set(FO.sax{1}, 'XLim', [X1, X2]);
            
        else
            xl = xl*0.75;
            X1 = ((pointTo) - diff(xl)/2);
            X2 = ((pointTo) + diff(xl)/2);
            if X1 < FO.lims(1)
                X2 = X2 + (FO.lims(1) - X1);
                X1 = FO.lims(1);
            end
            if X2 > FO.lims(2)
                X1 = X1 - (X2 - FO.lims(2));
                X2 = FO.lims(2);
            end
            newx = [X1, X2];           
            for idx = 1:length(FO.sax)
                set(FO.sax{idx}, 'XLim', newx);  
            end
            set(FO.max, 'XLim', newx);
            set(FO.lax, 'XLim', newx);
%             set(FO.sax{1}, 'XLim', [X1, X2]);
        end
    case 1
        if src.VerticalScrollCount > 0
            f = find(histc(FO.eegDisplaySeconds, [0, 0.24, 1.99, 4.99, 14.99, 29.9,  60]) == 1);
            switch f
                case 2
                    delta = 0.25;
                case 3
                    delta = 0.5;
                case 4
                    delta = 1;
                case 5
                    delta = 2.5;
                case 6
                    delta = 5;
                case 7
                    delta = 0;
            end
            FO.eegDisplaySeconds = FO.eegDisplaySeconds + delta;
%             guidata(FO.fig, FO);
            
            if FO.EegUpdateBoolean
                FO = updateEEG(FO,mean(get(FO.sax{1}, 'XLim')));
            end
            FO = UpdateGUI(FO);
            return;
        else
            f = find(histc(FO.eegDisplaySeconds, [0, 0.26, 2.1, 5.1, 15.1, 30.1,  60.1]) == 1);
            switch f
                case 1
                    delta = 0;
                case 2
                    delta = 0.25;
                case 3
                    delta = 0.5;
                case 4
                    delta = 1;
                case 5
                    delta = 2.5;
                case 6
                    delta = 5;
            end
            
            FO.eegDisplaySeconds = FO.eegDisplaySeconds - delta;
%             guidata(FO.fig, FO); 
            if FO.EegUpdateBoolean
                FO = updateEEG(FO,mean(get(FO.sax{1}, 'XLim')));
            end
            FO = UpdateGUI(FO);
            return;
        end
end


% obj = editorFigure;  FO = guidata(obj); ;
FO.clickPoint = pointTo;

if FO.EegUpdateBoolean
    FO = updateEEG(FO,pointTo);
end
FO = UpdateGUI(FO);
guidata(FO.fig, FO); 

end



function unMouseClick(e, src)
global isClicking
isClicking = 0;
end

function Nothing(e, src)
a = 0;
end

function FO = addStateLine(FO,location)
% obj = editorFigure;  FO = guidata(obj);
if isempty(FO.startLine) 
    ax = FO.lax;
    yl = get(ax, 'YLim');
    axes(ax);
    hold on;
    FO.startLine{end + 1} = plot([location, location], [yl(1), yl(2)], '-k');
    
    for i = 1:FO.nCh
        ax = FO.sax{i};
        yl = get(ax, 'YLim');
        axes(ax);
        hold on;
        FO.startLine{end + 1} = plot([location, location], [yl(1), yl(2)], '-k');
    end
    
    ax = FO.max;
    yl = get(ax, 'YLim');
    axes(ax);
    hold on;
    FO.startLine{end + 1} = plot([location, location], [yl(1), yl(2)], '-k');
    
    for i = 1:FO.nCh
        ax = FO.eax{i};
        yl = get(ax, 'YLim');
        axes(ax);
        hold on;
        FO.startLine{end + 1} = plot([location, location], [yl(1), yl(2)], '-k');
    end
    
    FO.startLocation = location;
    
else    
    
    for i = 1:length(FO.startLine)%delete graphical lines
        delete(FO.startLine{i});
    end    
    FO = addState(location);

    FO.currAction = 'Browse';
    FO.startLocation = [];
    FO.startLine = {};
    set(gcf, 'Name', ['States: ', FO.baseName, ' - Default']);
end
% FO = UpdateText(FO);
guidata(FO.fig, FO); 
end

function FO = addState(loc2)
obj = editorFigure;  FO = guidata(obj); 
s = FO.currentState;
f1 = dsearchn(FO.to, FO.startLocation);
f2 = dsearchn(FO.to, loc2);

% f = [min([f1, f2]), max([f1, f2])];
f = sort([f1 f2]);
newState = zeros(1, diff(f) + 1) + s;
oldState = FO.States(f(1):f(2));
if length(FO.stateHistory) > FO.stateHistoryNum
    FO.stateHistory = FO.stateHistory(1:FO.stateHistoryNum);
    FO.newStates = FO.newStates(1:FO.stateHistoryNum);
    b = msgbox('Losing a bit of history');
    uiwait(b);
end
% if FO.startLocation > loc2
%     FO.Transitions = [FO.Transitions; s, loc2, FO.startLocation];
% else
    FO.Transitions = [FO.Transitions; s, f(1), f(2)];
% end
FO.TransHistoryTracker = [FO.TransHistoryTracker, 1];
FO.stateHistory{end + 1}.location = f(1);
FO.stateHistory{end}.state = oldState;
FO.stateHistoryNum = FO.stateHistoryNum + 1;
FO.States(f(1):f(2)) = newState;
FO.newStates{end + 1}.state = newState;
FO.newStates{end}.location = f(1);
FO.startLocation  = [];
guidata(FO.fig, FO); 
FO = modifyStates(f(1), newState);
FO = guidata(FO.fig);
% updateEEG;

%Reset StateAxis ative click toggle based on checkbox status - since adding
%state temporarily turns it off.
% FO = ResetStateAxisClicabilityByCheckboxStatus(FO);
FO = UpdateGUI(FO);

end


function FO = modifyStates(startLoc, newState, varargin)

if isempty(varargin)
    makeGrey = 1;
else
    makeGrey = varargin{1};
end
obj = editorFigure;  FO = guidata(obj); 

colors = FO.colors;
rows = FO.rows;
newC = ones(size(FO.SM, 1), length(newState), 3);
if makeGrey == 1
    newC = repmat(colors.grey, [size(FO.SM, 1), length(newState), 1]);
end

for i = 1:5
    f = find(newState == i);
    newC(rows{i}, f, :) = repmat(colors.states{i}, [length(rows{i}), length(f), 1]);
end

loc = startLoc:(startLoc + length(newState) - 1);

FO.SM(:, loc, :) = newC;
FO.madeChanges = 1;
set(FO.ilab, 'CData', FO.SM);

FO = ResetStateAxisClicabilityByCheckboxStatus(FO);

guidata(FO.fig, FO); 
end


function undoChange(varargin)
obj = editorFigure;  FO = guidata(obj); 

if FO.stateHistoryNum >= 1
    newState = FO.stateHistory{FO.stateHistoryNum}.state;
    startLoc = FO.stateHistory{FO.stateHistoryNum}.location;
    FO.stateHistoryNum = FO.stateHistoryNum - 1;
    guidata(FO.fig, FO); 
    modifyStates(startLoc, newState);
    obj = editorFigure;  FO = guidata(obj); 
    latestTrans = max(find(FO.TransHistoryTracker == 1));
    FO.TransHistoryTracker(latestTrans) = 0;
    set(gcf, 'Name', ['States: ', FO.baseName, '- History rewound to ', int2str(FO.stateHistoryNum), ' of ', int2str(length(FO.stateHistory))]);
    
else
    b = msgbox('Sorry pal, we are at the beginning of time, there are no changes to undo');
    uiwait(b);
end
guidata(FO.fig, FO); 
end

function redoChange(varargin)
obj = editorFigure;  FO = guidata(obj);
if length(FO.newStates) > FO.stateHistoryNum
    FO.stateHistoryNum = FO.stateHistoryNum + 1;
    newState = FO.newStates{FO.stateHistoryNum}.state;
    startLoc = FO.newStates{FO.stateHistoryNum}.location;
    
    guidata(FO.fig, FO); 
    modifyStates(startLoc, newState);
    
    latestTrans = max(find(FO.TransHistoryTracker == 0));
    FO.TransHistoryTracker(latestTrans) = 1;
    guidata(FO.fig, FO); 
    set(gcf, 'Name', ['States: ', FO.baseName, '- History moved forward to ', int2str(FO.stateHistoryNum), ' of ', int2str(length(FO.stateHistory))]);
    
else
    b = msgbox('The management regretfully informs you there are no changes to redo.');
    uiwait(b);
end

guidata(FO.fig, FO); 
end


function changeEEGDisplaySeconds(obj,~)
FO = guidata(obj);
sec = get(FO.eegDisplayWidthBox,'String');
sec = str2double(sec);
if sec>30
    disp('Cannot exceed 30 seconds width')
    sec = 30;
end
set(FO.eegDisplayWidthBox,'String',num2str(sec))
FO.eegDisplaySeconds = sec;
FO = updateEEG(FO);

guidata(FO.fig, FO); 
end



function saveRawEEG(obj) %save eeg data to a file so you don't have to have the .lfp file
% obj = editorFigure;  
FO = guidata(obj);

RawEegData.data = getappdata(obj,'eeg');
for eix = 1:length(RawEegData.data)
    RawEegData.data{eix} = int16(RawEegData.data{eix});
end

RawEegData.channels = FO.Chs;
save(fullfile(FO.basePath,[FO.baseName, '.RawEEG.eegstates.mat']), 'RawEegData');
disp(['EEG/LFP saved to disk as ' FO.baseName, '.RawEEG.eegstates.mat'])
end

function ToggleUpdateEeg(obj,~)
% obj = editorFigure;  
FO = guidata(obj);

for i = 1:FO.nCh%blank out plots
    set(FO.Eplot{i}, 'XData', []);
end
FO.EegUpdateBoolean = ~FO.EegUpdateBoolean;
guidata(FO.fig, FO); 
end

function ToggleStateAxisActive(obj,~)
% obj = editorFigure;  
FO = guidata(obj);
FO.stateAxisToggleModeBool = ~FO.stateAxisToggleModeBool;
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
    SleepState.detectorinfo.detectiondate = datestr(now,'yyyy-mm-dd'); 
    SleepState.idx.statenames = {'WAKE','','NREM','','REM'};
    SleepState.idx.timestamps = FO.to;
elseif isfield(FO,'AutoScore')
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
[ints,idx] = ce.sleep.idxToInts(idx,'nameStates',true);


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
SleepState.detectorinfo.LastManualUpdate = datestr(now,'yyyy-mm-dd');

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



b = msgbox(['Saved work to ', baseName, '.SleepState.states.mat']);
saved = 1;
uiwait(b);

end


function LoadStates(filepath)
obj = editorFigure;  FO = guidata(obj); 
    if exist('filepath','var')
        file = filepath;
    else
        [name, path] = uigetfile('*.mat', 'Choose a file to load:');
        if isequal(name,0)
            return;
        end
        file = fullfile(path,name);
    end
    
    if endsWith(file,'.states.mat') %states of a session, such as basename.SleepState.states.mat
        FO.States = statesFromFile(FO,FO.to,file);
    else %Andres original TheStateEditor format
        FO.loadFig = figure('Position', [382   353   438   200], 'Name', 'Load');
        setappdata(FO.loadFig,'SleepScopeEditor',FO.fig);
        setappdata(FO.loadFig,'accepted',false);
        warn1 = {'\color{red}\fontsize{12}Warning: \color{black}Loading files will overwrite current work.'};
        tx1 = annotation('textbox',  'Position', [0.02, 0.9, 0.9, 0.1], 'string', warn1 , 'EdgeColor', 'none');
        loadStates = uicontrol('style', 'checkbox', 'string', 'Load State Vector (if ''.states'' field exists)');
        set(loadStates, 'Units', 'normalized', 'Position', [0.1, 0.71, 0.72, 0.15], 'Value', 1, 'FontSize', 10);
        loadEvents = uicontrol('style', 'checkbox', 'string', 'Load Event Matrix (if ''.events'' field exists)');
        set(loadEvents, 'Units', 'normalized', 'Position', [0.1, 0.51, 0.72, 0.15], 'Value', 1, 'FontSize', 10);
        loadTransitions =  uicontrol('style', 'checkbox', 'string', 'Load Transition Matrix (if ''.transitions'' field exists)');
        set(loadTransitions, 'Units', 'normalized', 'Position', [0.1, 0.31, 0.72, 0.15], 'Value', 1, 'FontSize', 10);
        loadFig = FO.loadFig;
        loadb = uicontrol('style', 'pushbutton', 'string', 'Load ''.mat'' File', 'Callback', @(~,~) answer(loadFig,true));
        set(loadb, 'Units', 'normalized', 'Position', [0.25, 0.06, 0.4, 0.2], 'FontSize', 12);
        cancelb = uicontrol('style', 'pushbutton', 'string', 'Cancel', 'Callback', @(~,~) answer(loadFig,false));
        set(cancelb, 'Units', 'normalized', 'Position', [0.7, 0.06, 0.25, 0.2], 'FontSize', 12);
        uiwait(FO.loadFig);
        if ~isgraphics(FO.loadFig) %closed with its close button
            return
        end
        accepted = getappdata(FO.loadFig,'accepted');
        loadStates = get(loadStates, 'Value');
        loadEvents = get(loadEvents, 'Value');
        loadTransitions = get(loadTransitions, 'Value');
        close(FO.loadFig);
        if ~accepted
            return
        end
        newS = load(file);

        if ~isstruct(newS)
            warndlg('Input must be a structure with fields ''.states'', ''.events'' and/or ''.transitions''.')
            return;
        end

        loaded = {};
        if isfield(newS, 'States')
            st = 'States';
        else
            st = 'states';
        end

        if loadStates == 1    
            if isfield(newS, st)
                if length(size(newS.states))==2 && sum(size(newS.states)==1) && numel(newS.states) == numel(FO.States)%make tolerant to vert or horiz vectors
                    newS.states = newS.states(:)';
                end

                if sum(size(FO.States) == size(newS.(st))) ~= 2
                    b = msgbox({'Error: states field must be a 1xN vector file', 'where N == the number of bins.'});
                    uiwait(b);
                    obj = editorFigure;  FO = guidata(obj); ;
                    return;
                end

                FO.States = newS.(st);
                loaded{end + 1} = 'states vector';
            end
        end

        if loadEvents == 1    
            if isfield(newS, 'events')
                events = newS.events;
                if size(events, 2) ~= 2 & ~isempty(events)
                    b = msgbox({'Error: events field must be a Nx2 matrix file', 'where N == the number of events.'});
                    uiwait(b);
                    obj = editorFigure;  FO = guidata(obj); ;
                    return;
                end

                FO.Events = events;
                loaded{end + 1} = 'event matrix';
            end
        end


        if loadTransitions == 1
            if isfield(newS, 'transitions')
                transitions = newS.transitions;
                if size(transitions, 2) ~= 3 & ~isempty(transitions)
                    b = msgbox({'Error: transitions field must be a Nx3 matrix file', 'where N == the number of transitions.'});
                    uiwait(b);
                    obj = editorFigure;  FO = guidata(obj); ;
                    return;
                end

                FO.Transitions = transitions;
                loaded{end + 1} = 'transition matrix';
            end
        end
    end
% end

% successMsg = ['Found and loaded '];
% 
% for i = 1:length(loaded)
%     successMsg = [successMsg, loaded{i}, ', '];
% end
% successMsg = [successMsg(1:(end - 2)), '.'];
% 
% guidata(FO.fig, FO); 
% b = msgbox(successMsg);
% uiwait(b);

EN = FO.eventNum;
if isempty(FO.Events)
    FO = updateEventLines(FO,[]);
else
    FO = updateEventLines(FO,FO.Events(FO.Events(:, 1) == EN, 2));
end
modifyStates(1, FO.States, 0);
guidata(obj, FO); 
end


function out = convWithIn(sp, win1)
%function out = convWith(sp, win1) - win1 convtrimmed with collumns of sp

out = [];
for I = 1:size(sp, 2)
    
    out = [out, convtrimIn(sp(:, I), win1)/sum(win1)];
end
end

function FO = UpdateGUI(FO);
if ~exist('FO','var')
    obj = editorFigure;  FO = guidata(obj);
end
action = FO.currAction;

%reset action of clicking state axes plot
set(FO.actionDisp, 'color', 'k','backgroundcolor','none');%defaults to offset ResetState

switch action
    case 'Browse'
        set(FO.actionDisp, 'String', {'\fontsize{12}\bfCurrent Action:', ' ', '\fontsize{20}Browse'});
        set(FO.fig,'Pointer','hand');
    case 'Add'
        set(gcf,'Pointer','arrow');
        colors = FO.colors;
        s1 = FO.currentState;
        if s1 == 0
            s2 = 1;
        else
            s2 = s1;
        end
        h = ['\fontsize{42}\color[rgb]{', num2str(colors.states{s2}), '}',int2str(s1)];
        set(FO.actionDisp, 'String', {'\fontsize{12}\bfCurrent Action:', 'Add state:', h});
    case 'AddEvent'
        h = ['\fontsize{42}', int2str(FO.eventNum)];
        set(FO.actionDisp, 'String', {'\fontsize{12}\bfCurrent Action:', 'Add event:', h});
    case 'DeleteEvent'
        h = ['\fontsize{42}', int2str(FO.eventNum)];
        set(FO.actionDisp, 'String', {'\fontsize{12}\bfCurrent Action:', 'Delete event:', h});
    case 'Zoom'
        set(FO.actionDisp, 'String', {'\fontsize{12}\bfCurrent Action:', ' ', '\fontsize{20}', '\fontsize{20}about'});
        set(gcf,'Pointer','cross');
    case 'FreqResize'
        set(FO.actionDisp, 'String', {'\fontsize{12}\bfCurrent Action:', ' ', '\fontsize{20}Rescale Frequencies'});
        set(gcf,'Pointer','hand');
    case 'ResetState'
        set(FO.actionDisp, 'String', {'\fontsize{12}\bfCurrent Action:', ' ', '\fontsize{20}Choose New State (1-5)'});
        set(FO.actionDisp, 'color', [1 0 0],'backgroundcolor',[0 0 1]);
        set(gcf,'Pointer','arrow');
end

set(FO.max,'xticklabel',num2str(get(FO.max,'xtick')'));

drawnow
set(FO.lastClickDisp, 'String', {'Last Click at sec:', num2str(FO.clickPoint, 7), ['(of ', num2str(FO.lims(2), 7), ')']});
set(FO.eegWidthDisp, 'String', ['\bf\color{red}\fontsize{11}', num2str(FO.eegDisplaySeconds), ' sec']);
% if isempty(FO.startLocation)
%     set(FO.startLocDisp, 'Visible', 'off');
% else
% %     set(FO.startLocDisp, 'String', {'First bound at sec:', num2str(FO.startLocDisp, 7)});
%     set(FO.startLocDisp, 'Visible', 'on');
% end

set(FO.xlimbox, 'String', int2str(round(diff(get(FO.sax{1}, 'XLim')))));
% guidata(FO.fig, FO); 
figure(FO.fig)
end

function ResizeFreqY(direction)
obj = editorFigure;  FO = guidata(obj);
spec = getappdata(gcf,'spec');

if direction == 1
    m = FO.maxFreq + 10;
    if m <= max(FO.fo);
        FO.maxFreq = m;
        for i = 1:FO.nCh
            set(FO.iSpec{i}, 'CData', spec{i}(:, FO.fo <= m)', 'YData', FO.fo(FO.fo <= m));
            set(FO.sax{i}, 'Ylim', [min(FO.fo), m]);
        end
    end
else
    m = FO.maxFreq - 10;
    if m >= 10
        FO.maxFreq = m;
        for i = 1:FO.nCh
            set(FO.iSpec{i}, 'CData', spec{i}(:, FO.fo <= m)', 'YData', FO.fo(FO.fo <= m));
            set(FO.sax{i}, 'Ylim', [min(FO.fo), m]);
        end
    end
end

guidata(FO.fig, FO); 
end

function CloseDialog(e, src)
FO = guidata(e);
if isempty(FO)
    delete(gcf);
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
spec = getappdata(gcf,'spec');
unsmoothedSpec = getappdata(gcf,'unsmoothedSpec');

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

setappdata(gcf,'spec',spec)
guidata(FO.fig, FO); 
end

function OverlayDisplay(e, src)
FO = guidata(e);
unsmoothedSpec = getappdata(gcf,'unsmoothedSpec');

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
            axes(FO.sax{i});
            hold on;
            FO.overlayLines{i} = plot(FO.to, m, '-w', 'LineWidth', 2.5);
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
                      'Position',[(cidx-1)*.33 0 .3 1],...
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

                axes(FO.sax{cidx});
                hold on;
                FO.overlayLines{cidx} = plot(over_timestamps, t, '-w', 'LineWidth', 2.5);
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
                hold on;
                FO.overlayLines{1} = plot(input1.timestamps, m, '-w', 'LineWidth', 2.5);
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
                    axes(FO.sax{i});
                    hold on;
                    FO.overlayLines{i} = plot(FO.to, m, '-w', 'LineWidth', 2.5);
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
FO = guidata(obj);
xmax = diff(FO.lims);
n1 = get(FO.xlimbox, 'String');
n2 = round(str2double(n1));
oldx = get(FO.sax{1}, 'XLim');
if (n2 <= xmax) && n2 > 0
    m1 = mean(oldx);
    newx = [m1 - n2/2, m1 + n2/2];
    if min(newx) < 0
        newx = newx - min(newx);
    end
    if max(newx) > FO.lims(2)
        newx = [FO.lims(2) - diff(newx), FO.lims(2)];
    end
    
    for idx = 1:length(FO.sax)
        set(FO.sax{idx}, 'XLim', newx);  
    end
    set(FO.max, 'XLim', newx);
    set(FO.lax, 'XLim', newx);

%     set(FO.sax{1}, 'XLim', newx);
%     axes(FO.sax{1});
    
    FO = UpdateGUI(FO);
    if FO.EegUpdateBoolean
        FO = updateEEG(FO);
    end
else
    set(FO.xlimbox, 'String', int2str(round(diff(oldx))));
    return;
end
end


function goToSecond(obj,~)
% get xlims to generate range
% get the string to get what the mean should be
% make newx based on that
% if less than 0, or greater than max possible, keep the range and set the
%    one end at the boundary and the other
% set FO.sax
FO = guidata(obj);%get guidata
% xmax = diff(FO.lims);%max x possible
gotopoint = str2double(get(FO.gotosecondbox, 'String'));
oldrange = get(FO.sax{1}, 'XLim');
windowwidth = diff(oldrange);
% if (n2 <= xmax) & n2 > 0

newrange = [gotopoint - windowwidth/2, gotopoint + windowwidth/2];

if min(newrange) < 0
    newrange = [0 windowwidth-1];
end
if max(newrange) > FO.lims(2)
    newrange = [(FO.lims(2)-windowwidth+1), FO.lims(2)];
end

% set(FO.sax{1}, 'XLim', newrange);  %action step: set axis1, if there are other axes, updateEEG will set any other axes to match it
% axes(FO.sax{1});
for idx = 1:length(FO.sax)
    set(FO.sax{idx}, 'XLim', newrange);  %action step: set axis1, if there are other axes, updateEEG will set any other axes to match it
%     axes(FO.sax{idx});
end
set(FO.max, 'XLim', newrange);
set(FO.lax, 'XLim', newrange);

set(FO.gotosecondbox, 'String', '');

FO = UpdateGUI(FO);
if FO.EegUpdateBoolean
    if gotopoint > FO.lims(1) && gotopoint <= FO.lims(2)
        FO = updateEEG(FO,gotopoint);
    end
end
% else
%     set(FO.xlimbox, 'String', int2str(round(diff(oldx))));
%     return;
% end
end


function rightScreenOver(obj,~)
% move over with only 10% overlap from previous screen
FO = guidata(obj);%get guidata
oldrange = get(FO.sax{1}, 'XLim');
windowwidth = diff(oldrange);

newrange = oldrange+windowwidth*0.9;

if min(newrange) < 0
    newrange = [0 windowwidth-1];
end
if max(newrange) > FO.lims(2)
    newrange = [(FO.lims(2)-windowwidth+1), FO.lims(2)];
end

for idx = 1:length(FO.sax)
    set(FO.sax{idx}, 'XLim', newrange);  %action step: set axis1, if there are other axes, updateEEG will set any other axes to match it
end
set(FO.max, 'XLim', newrange);
set(FO.lax, 'XLim', newrange);

set(FO.gotosecondbox, 'String', '');

FO = UpdateGUI(FO);
if FO.EegUpdateBoolean
    FO = updateEEG(FO);
end
end

function leftScreenOver(obj,event)
% move over with only 10% overlap from previous screen
FO = guidata(obj);%get guidata
oldrange = get(FO.sax{1}, 'XLim');
windowwidth = diff(oldrange);

newrange = oldrange-windowwidth*0.9;

if min(newrange) < 0
    newrange = [0 windowwidth-1];
end
if max(newrange) > FO.lims(2)
    newrange = [(FO.lims(2)-windowwidth+1), FO.lims(2)];
end

for idx = 1:length(FO.sax)
    set(FO.sax{idx}, 'XLim', newrange);  %action step: set axis1, if there are other axes, updateEEG will set any other axes to match it
end
set(FO.max, 'XLim', newrange);
set(FO.lax, 'XLim', newrange);

set(FO.gotosecondbox, 'String', '');

FO = UpdateGUI(FO);
if FO.EegUpdateBoolean
    FO = updateEEG(FO);
end
end

function FO = ChangeThisStateAssigmnent_Setup(FO,pointTo)
states = FO.States;
ds = logical(abs(diff(states)));%find state switches with 1's
ds = cat(2,ds(:)',0);%pad

%find start
spanstart = find(ds(1:pointTo)>0,1,'last')+1;
if isempty(spanstart)
    spanstart = 1;
end
if spanstart<1
    spanstart = 1;
end
%find end
spanend = find(ds(pointTo:end)>0,1,'first') + pointTo-1;
if isempty(spanend)
    spanend = length(states);
end
if spanend>length(states)
    spanend = length(states);
end
span = [spanstart spanend];
FO.spanToReset = span;

FO.currAction = 'ResetState';
% set(FO.actionDisp, 'String', {'\fontsize{12}\bfCurrent Action:', ' ', '\fontsize{20}Choose New State (1-5)'});
set(FO.fig,'KeyReleaseFcn', {@ChangeThisStateAssigmnent_Key});
end

function ChangeThisStateAssigmnent_Key(obj,ev)
FO = guidata(obj);
statetype = ev.Key;
if sum(strcmp(statetype,{'1','2','3','4','5'}))%if key was 1:5
    if ~isempty(FO.spanToReset)
        statetype = str2double(statetype);        
        span = FO.spanToReset;
        newState = statetype * ones(1,diff(span)+1);
        
% s = FO.currentState;
% f1 = dsearchn(FO.to, FO.startLocation);
% f2 = dsearchn(FO.to, pointTo);
% f = [min([f1, f2]), max([f1, f2])];
% newState = zeros(1, diff(f) + 1) + s;

        oldState = FO.States(span(1):span(2));
        if length(FO.stateHistory) > FO.stateHistoryNum
            FO.stateHistory = FO.stateHistory(1:FO.stateHistoryNum);
            FO.newStates = FO.newStates(1:FO.stateHistoryNum);
            b = msgbox('Losing a bit of history');
            uiwait(b);
        end
        FO.States(span(1):span(2)) = newState;

        FO.Transitions = [FO.Transitions; statetype, span(1), span(2)];
        FO.TransHistoryTracker = [FO.TransHistoryTracker, 1];
        FO.stateHistory{end + 1}.location = span(1);
        FO.stateHistory{end}.state = oldState;
        FO.stateHistoryNum = FO.stateHistoryNum + 1;
        FO.newStates{end + 1}.state = newState;
        FO.newStates{end}.location = span(1);
        FO.startLocation  = [];
% % guidata(FO.fig, FO); 
% FO = modifyStates(f(1), newState);
% FO = guidata(FO.fig);
% % updateEEG;
% 
% %Reset StateAxis ative click toggle based on checkbox status - since adding
% %state temporarily turns it off.
% % FO = ResetStateAxisClicabilityByCheckboxStatus(FO);
% FO = UpdateGUI(FO);        
        
        guidata(FO.fig, FO); 
        modifyStates(span(1), newState);
        FO = guidata(FO.fig);
    end    
end

FO.spanToReset = [];
FO.currAction = 'Browse';
set(FO.fig,'KeyReleaseFcn', {@DefKey});

FO = UpdateGUI(FO);
guidata(FO.fig,FO)
end

function FO = ResetStateAxisClicabilityByCheckboxStatus(FO)
%Reset StateAxis ative click toggle based on checkbox status - since adding
%state temporarily turns it off.

% if strmatch(FO.currAction,'Add')
    SAACBool = get(FO.stateAxisActiveCheckbox,'value');
    if SAACBool
        FO.stateAxisToggleModeBool = logical(1);
    elseif ~SAACBool 
        FO.stateAxisToggleModeBool = logical(0);
    end
% end

end

function a = clip(b, min, max)
% clip(b, min, max)
% takes a matrix and replaces any elements below min
% with min and any above max with max

shape = size(b);
b = b(:);
b(find(b<min)) = min;
b(find(b>max)) = max;
a = reshape(b, shape);
end

function EventNumber(e, src)

obj = editorFigure;  
FO = guidata(obj); ;
EN = get(FO.eventDisp, 'Value') - 1;

oldNum = FO.eventNum;
if EN > 0
    FO.eventNum = EN;
else
    FO.eventNum = 'none';
end
guidata(FO.fig, FO); 

% if ~isempty(FO.Events)
    FO = updateEventLines(FO,FO.Events(FO.Events(:, 1) == EN, 2));
% else 
% end

guidata(FO.fig, FO); 
if strcmp(FO.currAction, 'AddEvent')
    if EN == 0
        FO.currAction = 'Browse';
        set(gcf, 'Pointer', 'hand');
        guidata(FO.fig, FO); 
    end
    FO = UpdateGUI(FO);
end

end

function FO = addEvent(FO,location)
% obj = editorFigure;  FO = guidata(obj); ;
EN = FO.eventNum;
FO.Events = [FO.Events; EN, location];
% guidata(FO.fig, FO); 
FO = updateEventLines(FO,FO.Events(FO.Events(:, 1) == EN, 2));
% obj = editorFigure;  FO = guidata(obj); ;
% FO.CurrEventLines{end + 1} = [];
% 
% for i = 1:FO.nCh
%     ax = FO.sax{i};
%     yl = [0 300];
%     axes(ax);
%     hold on;
%     FO.CurrEventLines{end}{panelN} = plot([location, location], [yl(1), yl(2)], ':m', 'LineWidth', 2);
%     panelN = panelN + 1;
%     ax = FO.eax{i};
%     yl = [-10000 10000];
%     axes(ax);
%     hold on;
%     FO.CurrEventLines{end}{panelN} = plot([location, location], [yl(1), yl(2)], ':m', 'LineWidth', 2);
%     panelN = panelN + 1;
% end
% 
% ax = FO.max;
% yl = get(FO.max, 'YLim');
% axes(ax);
% hold on;
% FO.CurrEventLines{end}{panelN} = plot([location, location], [yl(1), yl(2)], ':m', 'LineWidth', 2);
% FO.madeChanges = 1;

FO.currAction = 'Browse';
set(FO.fig, 'Pointer', 'hand');
% guidata(FO.fig, FO); 
if FO.EegUpdateBoolean
    FO = updateEEG(FO,location);
end
end

function FO = deleteEvent(FO,location)
% obj = editorFigure;  FO = guidata(obj); ;
x1 = get(gca, 'XLim');
EN = FO.eventNum;
events = FO.Events;
ind1 = find(events(:, 1) == EN);
id = dsearchn(events(events(:, 1) == EN, 2), location);
if (abs(location - events(ind1(id), 2))/diff(x1)) < 0.01;
   
    events = events((1:size(events, 1)) ~= ind1(id), :);
    FO.Events = events;
%     guidata(FO.fig, FO); 
    FO = updateEventLines(FO,events(events(:, 1) == EN, 2));
%     obj = editorFigure;  FO = guidata(obj); ;
    
    FO.currAction = 'Browse';
    set(FO.fig, 'Pointer', 'hand');
end

% guidata(FO.fig, FO); 

if FO.EegUpdateBoolean
    FO = updateEEG(FO,location);
end
% FO = UpdateText(FO);;
end

function FO = updateEventLines(FO,newTimes)
% obj = editorFigure;  FO = guidata(obj); ;
if isempty(newTimes)
    for i = 1:length(FO.CurrEventLines)
        set(FO.CurrEventLines{i}, 'XData', [], 'YData', []);
    end
    FO.CurrEventLines = {};
else
    panelN = 1;
    
    
    
    z = zeros(length(newTimes)*2, 1);
    z(mod(1:(length(newTimes)*2), 2) == 0) = newTimes;
    z(mod(1:(length(newTimes)*2), 2) == 1) = newTimes;
    if mod(length(newTimes), 2) == 1
        y = repmat([0; 1; 1; 0], (length(newTimes) - 1)/2, 1);
        y = [y; 0; 1];
    else
        y = repmat([0; 1; 1; 0], (length(newTimes))/2, 1);
    end
    
    linesExist = length(FO.CurrEventLines) > 0;
    for i = 1:FO.nCh
        
        axes(FO.sax{i});
        hold on;
        yl = y;
        yl(yl == 0) = FO.saxYLim(1) - 10;
        yl(yl == 1) = FO.saxYLim(2) + 10;
        if linesExist == 0
            FO.CurrEventLines{panelN} = plot(z, yl , ':m', 'LineWidth', 2);
        else
            set(FO.CurrEventLines{panelN}, 'XData', z, 'YData', yl);
        end
        panelN = panelN + 1;
        axes(FO.eax{i});
        hold on;
        yl = y;
        yl(yl == 0) = FO.eegYLim(1) - 10;
        yl(yl == 1) = FO.eegYLim(2) + 10;
        if linesExist == 0
            FO.CurrEventLines{panelN} = plot(z, yl , ':m', 'LineWidth', 2);
        else
            set(FO.CurrEventLines{panelN}, 'XData', z, 'YData', yl);
        end
        panelN = panelN + 1;
    end
    axes(FO.max);
    hold on;
    yl = y;
    yl(yl == 0) = FO.mpYLim(1) - 10;
    yl(yl == 1) = FO.mpYLim(2) + 10;
    if linesExist == 0
        FO.CurrEventLines{panelN} = plot(z, yl , ':m', 'LineWidth', 2);
    else
        set(FO.CurrEventLines{panelN}, 'XData', z, 'YData', yl);
    end
    panelN = panelN + 1;
end
newString = 'none';

events = FO.Events;
if isempty(events)
for i = 1:10
        newString = [newString, '|', int2str(i), ' (0 events)'];
    end
else
    for i = 1:10
        newString = [newString, '|', int2str(i), ' (', int2str(sum(events(:, 1) == i)), ' events)'];
    end
end
set(FO.eventDisp, 'String', newString);


% guidata(FO.fig, FO); 

end

function nextEvent
obj = editorFigure;  FO = guidata(obj); ;
events = FO.Events;
EN = FO.eventNum;
if isempty(events)
    warndlg('No events currently selected.');
    return;
end

ev = events(events(:, 1) == EN, 2);
if length(ev) == 0
    warndlg('No events currently selected.');
    return;
end


ev = sort(ev);
currPoint = mean(get(FO.eax{1}, 'XLim'));
nextE = ev(find(ev > currPoint, 1, 'first'));
if isempty(nextE)
    warndlg('No further events to jump to.');
    return;
end

saxLim = diff(get(FO.sax{1}, 'XLim'));

newLims = [nextE - saxLim/2, nextE + saxLim/2];
if newLims(1) < FO.lims(1)
    newLims(2) = newLims(2) + (FO.lims(1) - newLims(1)); 
    newLims(1) = FO.lims(1);
end

if newLims(2) > FO.lims(2)
    newLims(1) = newLims(1) + (FO.lims(2) - newLims(2));
    newLims(2) = FO.lims(2);
end

if newLims(1) < FO.lims(1)
    newLims(2) = newLims(2) + (FO.lims(1) - newLims(1)); 
    newLims(1) = FO.lims(1);
end

set(FO.sax{1}, 'XLim', newLims);
if FO.EegUpdateBoolean
    FO = updateEEG(FO,nextE);
end
end



function previousEvent
obj = editorFigure;  FO = guidata(obj); ;
events = FO.Events;
EN = FO.eventNum;
if isempty(events)
    warndlg('No events currently selected.');
    return;
end

ev = events(events(:, 1) == EN, 2);
if length(ev) == 0
    warndlg('No events currently selected.');
    return;
end


ev = sort(ev);
currPoint = mean(get(FO.eax{1}, 'XLim'));
nextE = ev(find(ev < currPoint, 1, 'last'));
if isempty(nextE)
    warndlg('No previous events to jump to.');
    return;
end

saxLim = diff(get(FO.sax{1}, 'XLim'));

newLims = [nextE - saxLim/2, nextE + saxLim/2];
if newLims(1) < FO.lims(1)
    newLims(2) = newLims(2) + (FO.lims(1) - newLims(1)); 
    newLims(1) = FO.lims(1);
end

if newLims(2) > FO.lims(2)
    newLims(1) = newLims(1) + (FO.lims(2) - newLims(2));
    newLims(2) = FO.lims(2);
end

if newLims(1) < FO.lims(1)
    newLims(2) = newLims(2) + (FO.lims(1) - newLims(1)); 
    newLims(1) = FO.lims(1);
end

set(FO.sax{1}, 'XLim', newLims);
if FO.EegUpdateBoolean
    FO = updateEEG(FO,nextE);
end
end

function skullCursor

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

set(gcf, 'PointerShapeCData', skull );
set(gcf, 'Pointer', 'custom');
end

function FO = ViewAutoScoreThresholds(obj,event)
%Pull up window for user to look at where auto-scoring thresholds were and 
%also allow them to change them
FO = guidata(obj);
if ~isfield(FO,'AutoScore')
    FO.AutoScore = [];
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
h = figure('position',[940 5 960 720]);
setappdata(h,'SleepScopeEditor',FO.fig);
set(h, 'MenuBar', 'none');
set(h, 'ToolBar', 'none');

%top plot: Slow wave power
ax1 = subplot(3,2,2,'ButtonDownFcn',@ClickSetsLineXIn);hold on;
bar(histsandthreshs.swhistbins,histsandthreshs.swhist)
swline = plot(ax1,[histsandthreshs.swthresh histsandthreshs.swthresh],ylim(ax1),'r','tag','bw');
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
bar(histsandthreshs.MotionHistBins,histsandthreshs.MotionHist)
EMGline = plot(ax2,[histsandthreshs.MotionThresh histsandthreshs.MotionThresh],ylim(ax2),'r','tag','bw');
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
bar(histsandthreshs.THhistbins,histsandthreshs.THhist)
THline = plot(ax3,[histsandthreshs.THthresh histsandthreshs.THthresh],ylim(ax3),'r','tag','bw');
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
    display('No MinTimeWindowParms found... using defaults')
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
    
FO.States = states;
guidata(FO.fig,FO);
modifyStates(1, states, 0);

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
%lets editbox input determine SW thresh
newx = str2num(get(obj,'string'));
g = guidata(obj);
set(g.swline,'XData',[newx newx])
set(obj,'String',[])
end

function TextEditEMG(obj,ev)
%lets editbox input determine EMG thresh
newx = str2num(get(obj,'string'));
g = guidata(obj);
set(g.EMGline,'XData',[newx newx])
set(obj,'String',[])
end

function TextEditTH(obj,ev)
%lets editbox input determine Theta ratio thresh
newx = str2num(get(obj,'string'));
g = guidata(obj);
set(g.THline,'XData',[newx newx])
set(obj,'String',[])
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
