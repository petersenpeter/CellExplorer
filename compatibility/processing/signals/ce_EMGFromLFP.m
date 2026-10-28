function [EMGFromLFP] = ce_EMGFromLFP(session,varargin)
% USAGE
% [EMGCorr] = ce_EMGCorrFromLFP(basePath)
%
% INPUTS
%       basePath            - string combination of basepath and basename of recording
%                             example: '/animal/recording/recording01'
%
%   (Optional)
%       'restrict'          - interval of time (relative to recording) to sleep score
%                            default = [0 inf]
%       'specialChannels'   - vector of 'special' channels that you DO want to use for EMGCorr calc (will be added to those auto-selected by spike group)
%       'rejectChannels'    - vector of 'bad' channels that you DO NOT want to use for EMGCorr calc
%       'restrictChannels'  - use only these channels (Neuroscope numbers)
%       'saveMat'           - true/false - default:true
%       'saveLocation'      - default: basePath
%       'overwrite'         - true/false - overwrite saved EMGFromLFP.LFP.mat
%                             default: false
%       'samplingFrequency' - desired sampling rate for EMG output. default:2
%       'noPrompts'     (default: false) prevents prompts about saving/adding metadata
%       'fromDat'           -uses the .dat file instead of .lfp (default:false)
%
%
% OUTPUTS
%
%       EMGFromLFP              - struct of the LFP datatype. saved at
%                               basePath/baseName.EMGFromLFP.LFP.mat
%          .timestamps          - timestamps (in seconds) that match .data samples
%          .data                - correlation data
%          .channels            - channel #'s used for analysis
%          .detectorName        - string name of function used
%          .samplingFrequency   - 1 / sampling rate of EMGCorr data
%
% DESCRIPTION
%
% Based on Erik Schomburg's work and code.  Grabs channels and calculates
% their correlations in the 300-600Hz band over sliding windows of 0.5sec.
% Channels are automatically selected and are a combination of first and last channels
% on each shank.  This is based on the xml formatting standard that channel ordering goes
% from superficial to deep for each channel/spike group.
%
% Requires .lfp file
%
% Mean pairwise correlations are calculated for each time point.
%
% Erik Schomburg, Brendon Watson, Dan Levenstein, David Tingley, 2017
% Updated: Rachel Swanson 5/2017
% Updated by Peter, January 2021. Renamed function and changes channel input to index1, ala Matlab

%% Buzcode name of the EMGCorr.LFP.mat file
% Compatibility entry point. Implementation: ce.processing.signals.computeEmgFromLfp.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = session; end
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.processing.signals.computeEmgFromLfp(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.processing.signals.computeEmgFromLfp(ceArgs{:});
    if nargout >= 1, EMGFromLFP = ceOutputs{1}; end
end
end
