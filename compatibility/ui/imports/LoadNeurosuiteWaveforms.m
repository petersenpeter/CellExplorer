function waveforms_out = LoadNeurosuiteWaveforms(spikes,session,timeRestriction)

% Compatibility entry point. Implementation: ce.ui.imports.importNeurosuiteWaveforms.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = spikes; end
if nargin >= 2, ceArgs{end+1} = session; end
if nargin >= 3, ceArgs{end+1} = timeRestriction; end
if nargout == 0
    ce.ui.imports.importNeurosuiteWaveforms(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.ui.imports.importNeurosuiteWaveforms(ceArgs{:});
    if nargout >= 1, waveforms_out = ceOutputs{1}; end
end
end
