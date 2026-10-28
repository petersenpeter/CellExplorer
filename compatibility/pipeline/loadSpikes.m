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
% spikes = loadSpikes('session',session); % clustering format should be specified in the session struct
% spikes = loadSpikes('basepath',pwd,'clusteringpath','relativeOutputFolder'); % Run from basepath (pwd), assumes Phy format.
% spikes = loadSpikes('basepath',pwd,'format','mclust'); % Run from basepath, loads MClust format.
% spikes = loadSpikes('session',session,'UID',1:30,'shankID',1:3); % Loads spikes and filters output - only UID 1:30 and the first 3 electrodeGroups.
% spikes = loadSpikes('basepath',pwd,'format','custom','spikes_times',spikes_times); % Run from basepath, custom spike format, requires the spike times as input.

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
% Compatibility entry point. Implementation: ce.pipeline.loadSpikes.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.pipeline.loadSpikes(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.pipeline.loadSpikes(ceArgs{:});
    if nargout >= 1, spikes = ceOutputs{1}; end
end
end
