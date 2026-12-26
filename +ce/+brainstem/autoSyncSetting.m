function enabled = autoSyncSetting(value)
%AUTOSYNCSETTING Whether processing steps update BrainSTEM on their own.
%
%   enabled = ce.brainstem.autoSyncSetting          current setting
%   ce.brainstem.autoSyncSetting(false)             switch it off
%   ce.brainstem.autoSyncSetting(true)              switch it on (default)
%
% The setting is kept for this user on this computer (a MATLAB preference). When
% on, loadSpikes and ProcessCellMetrics send the unit count and the recording
% details of a session that is linked to BrainSTEM; see
% ce.brainstem.autoSync for exactly what is sent. Sessions that are not
% linked are never touched.
group = 'CellExplorer'; name = 'brainstemAutoSync';
if nargin > 0
    if ~((islogical(value) || isnumeric(value)) && isscalar(value))
        error('ce:brainstem:InvalidArguments','Pass true or false.');
    end
    setpref(group,name,logical(value));
end
enabled = getpref(group,name,true);
enabled = (islogical(enabled) || isnumeric(enabled)) && isscalar(enabled) && logical(enabled);
end
