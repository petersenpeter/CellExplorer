function enabled = autoSyncSetting(value)
%AUTOSYNCSETTING Whether BrainSTEM is updated automatically, without a review.
%
%   enabled = ce.brainstem.autoSyncSetting          current setting
%   ce.brainstem.autoSyncSetting(false)             switch it off
%   ce.brainstem.autoSyncSetting(true)              switch it on (default)
%
% The setting is kept for this user on this computer (a MATLAB preference). When
% on, a session that is linked to BrainSTEM is kept the same as BrainSTEM at these
% moments, without a question:
%   the session editor (gui_session), closed with Save and close, and NeuroScope2,
%   when it saves the session metadata, send what was changed in them
%   ProcessCellMetrics takes what was changed only in BrainSTEM before it starts
%   (ce.brainstem.loadSession) and sends what the run measured and what was changed
%   only in the session when it has saved the cell metrics (ce.brainstem.update)
%   your own scripts, where they call ce.brainstem.loadSession and ce.brainstem.update
% What both sides changed is left to a reviewed synchronization. Sessions that are
% not linked are never touched, except that ce.brainstem.loadSession links a
% session that has no file yet to the BrainSTEM session of its name.
%
% Off, those calls do nothing, and CellExplorer contacts BrainSTEM only from the
% BrainSTEM menus and from ce.brainstem.sync. No other CellExplorer function
% contacts BrainSTEM, with the setting on or off: loadSession, sessionTemplate,
% loadSpikes and the other loading and preprocessing functions work the same with
% or without a BrainSTEM account.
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
