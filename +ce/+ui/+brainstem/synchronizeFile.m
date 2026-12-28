function result = synchronizeFile(file,direction,varargin)
%SYNCHRONIZEFILE Interactive BrainSTEM synchronization of a session file.
%   result = ce.ui.brainstem.synchronizeFile(file,direction)
%   result = ce.ui.brainstem.synchronizeFile(file,direction,'api',api)
% For hosts that do not hold a session draft (CellExplorer). The file is read,
% checked, synchronized after review and saved with a backup; the save is refused
% when the file changed meanwhile. result is [] when canceled; otherwise it has changed, written, url,
% saved and a message for the user.
[session,file,revision] = ce.brainstem.readSessionFile(file);
check = ce.brainstem.validateSession(session);
if ~check.valid
    error('ce:brainstem:InvalidSession', ...
        'The session file cannot be synchronized (%s: %s). Correct it in the session editor first.', ...
        check.errors(1).path,check.errors(1).message);
end
[candidate,result] = ce.ui.brainstem.synchronize(session,direction,varargin{:}, ...
    'beforeApply',@() ce.brainstem.verifySessionFile(file,revision));
if isempty(candidate), result = []; return; end
result.saved = '';
if result.changed
    try
        status = ce.ui.brainstem.statusWindow('Synchronize with BrainSTEM');
        closeStatus = onCleanup(@() status.hide()); %#ok<NASGU>
        status.show('Saving the session file ...');
        receipt = ce.brainstem.saveSessionFile(candidate,file,revision);
        result.saved = receipt.file;
    catch exception
        error('ce:brainstem:LocalSaveFailed', ...
            'BrainSTEM was updated (%d write(s)) but the session file was not saved: %s', ...
            numel(result.written),exception.message);
    end
end
result.message = ce.ui.brainstem.outcomeMessage(result);
if ~isempty(result.saved), result.message = [result.message,' Session file saved.']; end
end
