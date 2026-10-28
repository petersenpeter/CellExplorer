function session = loadOpenEphysSettingsFile(file1,session,varargin)
% Loading structure.oebin -  a json structure created by OpenEphys
% file1 = '/Users/peterpetersen/Databank/OpenEphys/structure_5.oebin';

% https://open-ephys.github.io/gui-docs/User-Manual/Recording-data/Binary-format.html
%
% Neuropixels channel coordinates: the probe type is read from the probe part number in the Record
% Node's settings.xml when available, otherwise inferred from the streams (Neuropixels 1.0 records a
% separate LFP stream); Neuropixels 2.0 geometry is used, with a warning, when neither tells.
% GUI versions other than 0.6.7 and 1.0.1: only sampling rate, channel count and bit_volts are
% imported (with a warning); set channel coordinates and electrode groups in gui_session.
% Compatibility entry point. Implementation: ce.ui.imports.importOpenEphysSettings.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = file1; end
if nargin >= 2, ceArgs{end+1} = session; end
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.ui.imports.importOpenEphysSettings(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.ui.imports.importOpenEphysSettings(ceArgs{:});
    if nargout >= 1, session = ceOutputs{1}; end
end
end
