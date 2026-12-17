function result = synchronizeFile(file,direction,varargin)
%SYNCHRONIZEFILE Interactive BrainSTEM synchronization of a session file.
%   result = ce.ui.brainstem.synchronizeFile(file,direction)
%   result = ce.ui.brainstem.synchronizeFile(file,direction,'api',api)
% For hosts that do not hold a session draft (CellExplorer). The file is read,
% checked, synchronized after review and saved with the revision guard and a
% backup. result is [] when canceled; otherwise it has changed, written, url,
% saved and a message for the user.
file = ce.io.canonicalPath(file);
if ~isfile(file)
    error('ce:integrations:brainstem:MissingSessionFile','No session file: %s',file);
end
hash = ce.pipeline.fileFingerprint(file);
session = ce.io.readSession(file);
check = ce.data.validateSessionMetadata(session);
if ~check.valid
    error('ce:integrations:brainstem:InvalidSession', ...
        'The session file does not pass validation (%s: %s). Correct it in the session editor first.', ...
        check.errors(1).path,check.errors(1).message);
end
[candidate,result] = ce.ui.brainstem.synchronize(session,direction,varargin{:}, ...
    'beforeApply',@() ce.curation.verifyFileRevision(file,hash));
if isempty(candidate), result = []; return; end
result.saved = '';
if result.changed
    try
        receipt = ce.curation.saveSessionMetadata(candidate,file,hash);
        result.saved = receipt.file;
    catch exception
        error('ce:integrations:brainstem:LocalSaveFailed', ...
            'BrainSTEM was updated (%d write(s)) but the session file was not saved: %s', ...
            numel(result.written),exception.message);
    end
end
result.message = ce.ui.brainstem.outcomeMessage(result);
if ~isempty(result.saved), result.message = [result.message,' Session file saved.']; end
end
