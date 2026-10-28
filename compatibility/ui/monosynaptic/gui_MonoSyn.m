function mono_res = gui_MonoSyn(mono_res_input,UID)
% Manual curating detected CCGs
% Limitation: can only deselect connections at this point. Click the CCG subplot to deselect a connection (turns pink)
% Press H in the GUI to learn shortcuts and actions
%
% INPUT
% mono_res_input : full path to monosyn mat file or a matlab mono_res struct
%
% Example call
% mono_res = gui_MonoSyn('Z:\peterp03\IntanData\MS13\Peter_MS13_171130_121758_concat\Kilosort_2017-12-14_170737\Peter_MS13_171130_121758_concat.mono_res.cellinfo.mat')
% mono_res = gui_MonoSyn(mono_res)
% mono_res = gui_MonoSyn  - determines the mono_res file from the pwd

% Original function (bz_PlotMonoSyn) by: Sam, Gabrielle & ...?
% By Peter Petersen
% petersen.peter@gmail.com
% Last edited: 01-03-2022
% Compatibility entry point. Implementation: ce.ui.monosynaptic.editConnections.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = mono_res_input; end
if nargin >= 2, ceArgs{end+1} = UID; end
if nargout == 0
    ce.ui.monosynaptic.editConnections(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.ui.monosynaptic.editConnections(ceArgs{:});
    if nargout >= 1, mono_res = ceOutputs{1}; end
end
end
