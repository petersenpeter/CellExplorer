function session = applySessionDefaults(session,basepath,basename)
%APPLYSESSIONDEFAULTS Apply the legacy metadata defaults without IO or UI.
pathPieces = regexp(basepath, filesep, 'split'); % Assumes file structure: animal/session/

% % % % % % % % % % % % % % % % % % % % % % % % % % % %
% General metadata
% % % % % % % % % % % % % % % % % % % % % % % % % % % %
% From the provided path, the session name, clustering path will be implied
session.general.version = 5; % Metadata version

defaults.general.name = basename; % Session name / basename
defaults.general.basePath =  basepath; % Full path
defaults.general.sessionType = 'Unknown'; % Type of recording: Chronic, Acute, Unknown
general_fields = fieldnames(defaults.general);

for i = 1:numel(general_fields)
    if ~isfield(session,'animal') || ~isfield(session.general,general_fields{i})
        session.general.(general_fields{i}) = defaults.general.(general_fields{i});
    end
end

% % % % % % % % % % % % % % % % % % % % % % % % % % % %
% Limited animal metadata (practical information)
% % % % % % % % % % % % % % % % % % % % % % % % % % % %
% The animal data is relevant for filtering across datasets in CellExplorer

defaults.animal.name = pathPieces{end-1}; % Animal name is inferred from the data path
defaults.animal.sex = 'Unknown'; % Male, Female, Unknown
defaults.animal.species = 'Unknown'; % Mouse, Rat
defaults.animal.strain = 'Unknown';
defaults.animal.geneticLine = '';
animal_fields = fieldnames(defaults.animal);

for i = 1:numel(animal_fields)
    if ~isfield(session,'animal') || ~isfield(session.animal,animal_fields{i})
        session.animal.(animal_fields{i}) = defaults.animal.(animal_fields{i});
    end
end

% % % % % % % % % % % % % % % % % % % % % % % % % % % %
% Extracellular
% % % % % % % % % % % % % % % % % % % % % % % % % % % %
% This section will set some default extracellular parameters. You can comment this out if you are importing these parameters another way.
% Extracellular parameters from a Neuroscope basename.xml and buzcode basename.sessionInfo.mat file will be imported as well

defaults.extracellular.sr = 20000;           % Sampling rate of raw data
defaults.extracellular.srLfp = 1250;         % Sampling rate of LFP data
defaults.extracellular.nChannels = 64;       % number of channels
defaults.extracellular.fileName = '';        % (optional) file name of raw data if different from basename.dat
defaults.extracellular.electrodeGroups.channels = {[1:defaults.extracellular.nChannels]}; %creating a default list of channels. Please change according to your own layout.
defaults.extracellular.leastSignificantBit = 0.195; % (in µV) Intan = 0.195, Amplipex = 0.3815
defaults.extracellular.probeDepths = 0;
defaults.extracellular.precision = 'int16';

extracellular_fields = fieldnames(defaults.extracellular);
for i = 1:numel(extracellular_fields)
    if ~isfield(session,'extracellular') || ~isfield(session.extracellular,extracellular_fields{i}) || isempty(session.extracellular.(extracellular_fields{i}))
        session.extracellular.(extracellular_fields{i}) = defaults.extracellular.(extracellular_fields{i});
    end
end
session.extracellular.nElectrodeGroups = numel(defaults.extracellular.electrodeGroups);

if ~isfield(session,'extracellular') || (isfield(session,'extracellular') && (~isfield(session.extracellular,'spikeGroups')) || isempty(session.extracellular.spikeGroups))
    session.extracellular.spikeGroups = session.extracellular.electrodeGroups;
end
session.extracellular.nSpikeGroups = numel(session.extracellular.spikeGroups);

% % % % % % % % % % % % % % % % % % % % % % % %
end
