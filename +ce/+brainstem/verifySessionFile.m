function verifySessionFile(file,revision)
%VERIFYSESSIONFILE Refuse to continue when a session file changed since it was read.
%
%   ce.brainstem.verifySessionFile(file,revision)
%
% revision is the third output of readSessionFile, or '' for a file that must not
% exist yet. This is an optimistic check, not a file lock.
actual = '';
if isfile(file), actual = fileFingerprint(file); end
if ~strcmp(actual,revision)
    error('ce:brainstem:FileChanged', ...
        'The session file changed while it was being synchronized: %s. Load it again and repeat.',file);
end
end
