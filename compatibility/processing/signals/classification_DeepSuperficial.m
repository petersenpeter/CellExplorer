function deepSuperficialfromRipple = classification_DeepSuperficial(session,varargin)
% SWR ripples classification of Deep-superficial channels
% Defines the deep superficial boundary defined by the reversal of the average sharp wave.
%
% The algorith assigned both distance to the reversal point and labels.
% The assigned label are (ordered by depth):
%   'Cortical'    : Assigned to channels belonging to a spikegroup with the channelTag Cortical
%   'Deep'        : Assigned to channels above the reversal
%   'Superficial' : Assigned to channels below the reversal
%   ''            : Assigned to channels belonging to a spikegroup with the channelTag Bad
%
% Distance to the boundary in µm for electrode groups where the reversal is detected.
%
% INPUT
% session struct with required fields:
%
% session.general.basePath: basePath e.g. 'Z:\peterp03\IntanData\MS22\Peter_MS22_180629_110319_concat'
% session.general.name: name of the recording, e.g. 'Peter_MS22_180629_110319_concat'
% session.channelTags.(Bad or Cortical) specifying electrodeGroups (1-indexed), channels (1-indexed)
%   e.g. session.channelTags.Bad.channels = [1,25,128]; session.channelTags.Bad.electrodeGroups = 1;
% session.extracellular.chanCoords.verticalSpacing: in µm, default: 20. This is the vertical distance between each channel
% session.extracellular.chanCoords.layout: ['staggered','linear','poly2','poly3','poly5']
% session.extracellular.srLfp: in Hz, e.g. 1250
% session.extracellular.nChannels: integer, e.g. 128
% session.extracellular.nElectrodeGroups: integer, e.g. 8
% session.extracellular.spikeGroups struct following the xml anatomical format but 1-indexed
%
% Requirements
% downsampled (and lowpass filtered) basename.lfp file in basepath
%
% Dependencies:
% nanconv (included with CellExplorer)
% LoadBinary (included with CellExplorer)
% ce_FindRipples (included with CellExplorer) / bz_FindRipples (included with buzcode)
%
% Part of CellExplorer: https://CellExplorer.org
% By Peter Petersen
% petersen.peter@gmail.com
% Last edited: 20-02-2021
% Compatibility entry point. Implementation: ce.processing.signals.classifyDeepSuperficial.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = session; end
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.processing.signals.classifyDeepSuperficial(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.processing.signals.classifyDeepSuperficial(ceArgs{:});
    if nargout >= 1, deepSuperficialfromRipple = ceOutputs{1}; end
end
end
