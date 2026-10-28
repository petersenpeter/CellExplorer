function spikes = loadSpikes(varargin)
% This function imports various spike sorting pipelines/formats into the CellExplorer spikes format
% Once spikes are imported and saved to a .mat file, the script will load this spikes struct instead of importing again.
% The forceReload parameter can overrule this.
%
% Currently supported formats:
%      ALF
%      AllenSDK (via NWB files and their API data files)
%      Custom (Spike timestamps as input)
%      Klustakwik/Neurosuite
%      KlustaViewa/Klustasuite
%      MClust
%      NWB
%      Phy (default import format)
%      Sebastien Royer's lab standard
%      SpyKING Circus
%      UltraMegaSort2000
%      Wave_clus
%
% Please see the CellExplorer website: https://cellexplorer.org/datastructure/data-structure-and-format/#spikes
%
% INPUTS
%
% See description of varargin below
%
% OUTPUT
%
% spikes:               - Matlab struct described here: https://cellexplorer.org/datastructure/data-structure-and-format/#spikes
%     .basename         - Name of recording file
%     .sr               - Sampling rate
%     .UID              - Unique identifier for each neuron in a recording
%     .times            - Cell array of timestamps (seconds) for each neuron
%     .spindices        - Sorted vector of [spiketime UID], useful as input to some functions and plotting rasters
%     .region           - Region ID for each neuron (especially important large scale, high density probes)
%     .maxWaveformCh    - Channel # with largest amplitude spike for each neuron (0-indexed)
%     .maxWaveformCh1   - Channel # with largest amplitude spike for each neuron (1-indexed)
%     .rawWaveform      - Average waveform on maxWaveformCh (from raw binary file)
%     .filtWaveform     - Average filtered waveform on maxWaveformCh (from raw binary file)
%     .rawWaveform_std  - Average waveform on maxWaveformCh (from raw binary file)
%     .filtWaveform_std - Average filtered waveform on maxWaveformCh (from raw binary file)
%     .peakVoltage      - Peak voltage (uV)
%     .cluID            - Cluster ID
%     .shankID          - shankID
%     .processingInfo   - Processing info
%
% DEPENDENCIES:
% - npy-matlab toolbox (required for reading phy, AllenSDK & ALF data: https://github.com/kwikteam/npy-matlab)
% - LoadXml.m: included with CellExplorer: https://github.com/petersenpeter/CellExplorer/tree/master/compatibility/private
% - getWaveformsFromDat: included with CellExplorer
%
%
% EXAMPLE CALLS
% spikes = ce.pipeline.loadSpikes('session',session); % clustering format should be specified in the session struct
% spikes = ce.pipeline.loadSpikes('basepath',pwd,'clusteringpath','relativeOutputFolder'); % Run from basepath (pwd), assumes Phy format.
% spikes = ce.pipeline.loadSpikes('basepath',pwd,'format','mclust'); % Run from basepath, loads MClust format.
% spikes = ce.pipeline.loadSpikes('session',session,'UID',1:30,'shankID',1:3); % Loads spikes and filters output - only UID 1:30 and the first 3 electrodeGroups.
% spikes = ce.pipeline.loadSpikes('basepath',pwd,'format','custom','spikes_times',spikes_times); % Run from basepath, custom spike format, requires the spike times as input.

% By Peter Petersen
% petersen.peter@gmail.com
% Last edited: 17-10-2022

% Version history
% 3.2 waveforms for phy data extracted from the raw dat
% 3.3 waveforms extracted from raw dat using memmap function. Interval and bad channels bugs fixed as well
% 3.4 bug fix which gave misaligned waveform extraction from raw dat. Plot improvements of waveforms
% 3.5 new name and better handling of inputs
% 3.6 All waveforms across channels extracted from raw dat file
% 3.7 Switched from xml to session struct for metadata
% 3.8 Waveforn extraction separated into its own function
% 4.1 Adding filter options (e.g. UID, shankID, cluID, region)
% 4.3 Support for SpyKING Circus

p = inputParser;
addParameter(p,'basepath',pwd,@ischar); % basepath with dat file, used to extract the waveforms from the dat file
addParameter(p,'clusteringpath',[],@ischar); % relativ clustering path to spike data (optional)
addParameter(p,'format',[],@ischar); % clustering format: phy, klustakwik/neurosuite, KlustaViewa, NWB, Wave_clus, MClust, UltraMegaSort2000, ALF, AllenSDK
                                                     % TODO: 'SpyKING CIRCUS', 'MountainSort', 'IronClust'
addParameter(p,'basename','',@ischar); % The basename file naming convention
addParameter(p,'electrodeGroups',nan,@isnumeric); % electrodeGroups: Loading only a subset of electrodeGroups from the spike format (only applicable to Klustakwik/neurosuite and KlustaViewa)
addParameter(p,'raw_clusters',false,@islogical); % raw_clusters: Load only a subset of clusters (might not work anymore as it has not been tested for a long time)
addParameter(p,'saveMat',true,@islogical); % Save spikes to mat file?
addParameter(p,'forceReload',false,@islogical); % Reload spikes from original format (overwrites existing mat file if saveMat==true)?
addParameter(p,'getWaveformsFromDat',true,@islogical); % Gets waveforms from dat (binary file). If false, the script will use waveforms from other sources.
addParameter(p,'getWaveformsFromSource',false,@islogical); % Use Waveform from processed sources. E.g. waveforms stored in Neurosuite format.
addParameter(p,'spikes',[],@isstruct); % Load existing spikes structure to append new spike info
addParameter(p,'LSB',0.195,@isnumeric); % Least significant bit (LSB in uV/bit) Intan = 0.195, Amplipex = 0.3815. (range/precision)
addParameter(p,'session',[],@isstruct); % A buzsaki lab session struct
addParameter(p,'labelsToRead',{'good'},@iscell); % allows you to load units with various labels, e.g. MUA or a custom label
addParameter(p,'showWaveforms',true,@islogical);
addParameter(p,'showGUI',false,@islogical);

% Custom spike input
addParameter(p,'spikes_times',{},@iscell); % allows you to load spike data from a cell array with timestamps (formatted as spikes.times)

% Filters - All good cells are saved to the struct but the function output can be filtered by below fields
addParameter(p,'UID',[],@isnumeric);        % Filter by UID
addParameter(p,'shankID',[],@isnumeric);    % Filter by shankID
addParameter(p,'cluID',[],@isnumeric);      % Filter by cluID
addParameter(p,'region',[],@isstring);      % Filter by brain regions

parse(p,varargin{:})

basepath = p.Results.basepath;
clusteringpath = p.Results.clusteringpath;
format = p.Results.format;
basename = p.Results.basename;
electrodeGroups = p.Results.electrodeGroups;
raw_clusters = p.Results.raw_clusters;
spikes = p.Results.spikes;
LSB = p.Results.LSB;
session = p.Results.session;
labelsToRead = p.Results.labelsToRead;
spikes_times = p.Results.spikes_times;
showGUI = p.Results.showGUI;

parameters = p.Results;

if ~isempty(session)
    basename = session.general.name;
    basepath = session.general.basePath;
elseif isempty(basename)
    basename = ce.io.basenameFromBasepath(basepath);
end

if exist(fullfile(basepath,[basename,'.spikes.cellinfo.mat']),'file') && ~parameters.forceReload
    cached = load(fullfile(basepath,[basename,'.spikes.cellinfo.mat']),'spikes');
    if ~isfield(cached,'spikes')
        error('ce:io:InvalidSpikesFile','The spike cache must contain a spikes variable.');
    end
    spikes = cached.spikes;
    if ~isfield(spikes,'processinginfo') || (isfield(spikes,'processinginfo') && spikes.processinginfo.version < 3 && strcmp(spikes.processinginfo.function,'loadSpikes') )
        parameters.forceReload = true;
        disp('spikes.mat structure not up to date. Reloading spikes.')
    end
elseif ~isempty(spikes)
    disp('loadSpikes: Using existing spikes file')
% elseif exist(fullfile(basepath,[basename,'.spikes.cellinfo.mat']),'file')
%     load(fullfile(basepath,[basename,'.spikes.cellinfo.mat']))
else
    parameters.forceReload = true;
    spikes = [];
    showGUI = true;
end

% Loading spikes
if parameters.forceReload
    if isempty(session)
        session = ce.ui.session.loadSession(basepath,basename); % ,'showGUI',showGUI
        if isfield(session.extracellular,'leastSignificantBit') && session.extracellular.leastSignificantBit>0
            LSB = session.extracellular.leastSignificantBit;
        end
    end
    if ~ischar(format)
        try
            format = session.spikeSorting{1}.format;
        catch
            format = 'Phy';
        end
    end

    if ~ischar(clusteringpath)
        try
            clusteringpath = session.spikeSorting{1}.relativePath;
        catch
            clusteringpath = '';
        end
    end

    clusteringpath_full = fullfile(basepath,clusteringpath);

    % If the least significant bit is not defined, a default value will be used
    if ~isfield(session,'extracellular') || ~isfield(session.extracellular,'leastSignificantBit') || session.extracellular.leastSignificantBit == 0
        session.extracellular.leastSignificantBit = LSB; % getWaveformsFromDat also uses this
    end

    % If number of channels or electrode groups are missing in the session struct, the script will try to import this from a basename.sessionInfo.mat or a basename.xml file.
    if ~isfield(session.extracellular,'nChannels') || ~isfield(session.extracellular,'electrodeGroups') || ~isfield(session.extracellular,'sr')
        if exist(fullfile(session.general.basePath,[session.general.name,'.sessionInfo.mat']),'file')
            session = ce.io.importBuzcodeMetadata(session);
        elseif exist(fullfile(session.general.basePath,[session.general.name, '.xml']),'file')
            session = ce.io.neurosuite.importMetadata(session);
        else
            session = ce.ui.session.prepareSession(session);
        end
        % TODO: A gui will be shown allowing for manual edits of extracellular parameters
    end

    spikes = [];

    switch lower(format)
        case 'custom'
            nCells = numel(spikes_times);
            spikes.times = spikes_times;
            for i = 1:nCells
                spikes.cluID(i) = i;
                spikes.total(i) = length(spikes.times{i});
            end

        case 'phy' % Explicit, read-only Phy import boundary
            spikes = ce.io.importPhySpikes(session,'basename',basename, ...
                'clusteringpath',clusteringpath,'labelsToRead',labelsToRead, ...
                'raw_clusters',raw_clusters,'getWaveformsFromSource',parameters.getWaveformsFromSource);

        case {'ultramegasort2000','ums2k'} % ultramegasort2000 (https://github.com/danamics/UMS2K)
            spikes = ce.io.spikes.readUltraMegaSort(clusteringpath_full);

        case {'alf'} % ALF format from the cortex lab at UCL
            spikes = ce.io.spikes.readAlf(session);

        case {'nwb'} % nwb datafile
            spikes = ce.io.nwb.readSpikes(session);

        case {'allensdk'} % Allen institute's nwb data combined with info from the allenSDK
            [spikes,session] = ce.pipeline.importAllenSpikes(session);

        case {'mclust'} % MClust developed by David Redish
            spikes = ce.io.spikes.readMclust(session,clusteringpath_full);

        case {'klustakwik', 'neurosuite'}
            disp('loadSpikes: Loading Klustakwik data')
            [spikes,electrodeGroups] = ce.io.importNeurosuiteSpikes(session, ...
                'clusteringpath',clusteringpath,'basename',basename, ...
                'electrodeGroups',electrodeGroups,'raw_clusters',raw_clusters, ...
                'getWaveformsFromSource',parameters.getWaveformsFromSource,'LSB',LSB);
            if parameters.getWaveformsFromDat
                spikes.processinginfo.params.WaveformsSource = 'spk files';
            end

        case {'klustaviewa','klustasuite'} % Loading klustaViewa - Kwik format (Klustasuite 0.3.0.beta4)
            [spikes,electrodeGroups] = ce.io.spikes.readKlustaViewa(session,clusteringpath_full,basename,electrodeGroups);

        case {'sebastienroyer'}
            spikes = ce.io.spikes.readRoyer(session,clusteringpath_full,basename);

        case {'kilosort'}
            spikes = ce.io.spikes.readKilosort(session,clusteringpath_full);

        case {'wave_clus'}
            spikes = ce.io.spikes.readWaveClus(clusteringpath_full);

        case {'spyking circus'}
            spikes = ce.io.spikes.readSpykingCircus(session,clusteringpath_full,basename);

        case {'mountainsort'}
            error('mountainsort output format not implemented yet')
        case {'ironclust'}
            error('ironclust output format not implemented yet')
        otherwise
            error('Please provide a compatible clustering format')
    end
    spikes.basename = basename;
    spikes.numcells = numel(spikes.times);
    spikes.UID = 1:spikes.numcells;
    spikes.sr = session.extracellular.sr;

    % Getting waveforms from dat (raw data)
    if parameters.getWaveformsFromDat && ~strcmpi(format,'allensdk')
        spikes = ce.processing.waveforms.extractFromDat(spikes,session,'showWaveforms',parameters.showWaveforms,'saveMat', parameters.saveMat);
    end

    % Attaching info about how the spikes structure was generated
    spikes.processinginfo.function = 'loadSpikes';
    spikes.processinginfo.version = 4.3;
    spikes.processinginfo.date = now;
    spikes.processinginfo.params.forceReload = parameters.forceReload;
    spikes.processinginfo.params.electrodeGroups = electrodeGroups;
    spikes.processinginfo.params.raw_clusters = raw_clusters;
    spikes.processinginfo.params.getWaveformsFromDat = parameters.getWaveformsFromDat;
    spikes.processinginfo.params.basename = basename;
    spikes.processinginfo.params.format = format;
    spikes.processinginfo.params.clusteringpath = clusteringpath;
    spikes.processinginfo.params.basepath = basepath;
    spikes.processinginfo.params.getWaveformsFromSource = parameters.getWaveformsFromSource;
    try
        spikes.processinginfo.username = char(java.lang.System.getProperty('user.name'));
        spikes.processinginfo.hostname = char(java.net.InetAddress.getLocalHost.getHostName);
    catch
        disp('Failed to retrieve system info.')
    end

    % Saving output to a CellExplorer compatible spikes file.
    if parameters.saveMat
        disp('loadSpikes: Saving spikes')
        ce.io.writeMat(fullfile(basepath,[basename,'.spikes.cellinfo.mat']),struct('spikes',spikes));
    end
end

filteredFields = {'UID','shankID','cluID','region'};
for i = 1:numel(filteredFields)
    if ~isempty(parameters.(filteredFields{i}))
        if isfield(spikes, filteredFields{i})
            toRemove = ~ismember(spikes.(filteredFields{i}),parameters.(filteredFields{i}));

            spikes = ce.data.removeSpikeRows(toRemove,spikes);
        else
            warning(['The filtered field does not exist in the spikes struct: ' filteredFields{i}])
        end
    end
end


end
