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
%   the session editor (gui_session), when it saves the session file, and
%   NeuroScope2, when it saves the session metadata, send what was changed in them
%   ProcessCellMetrics takes what was changed only in BrainSTEM before it starts
%   (ce.brainstem.loadSession) and sends what was changed only in the session when
%   it saves the session file at the end of the run (ce.brainstem.update). The
%   outcome of the run, the number of units, is not part of this: it is sent only
%   with 'submitToBrainSTEM',true
%   your own scripts, where they call ce.brainstem.loadSession and ce.brainstem.update
% What both sides changed is left to a reviewed synchronization, and the session's
% link keeps what waits (ce.brainstem.linkStatus). Sessions that are not linked are
% never touched, except that a session that has no file yet is filled from the
% BrainSTEM session of its name and linked to it, by ce.brainstem.loadSession and
% by the session editor when it opens on such a folder.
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
