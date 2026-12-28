function [session,file,revision] = readSessionFile(source)
%READSESSIONFILE Read a session file and the revision it was read at.
%
%   [session,file,revision] = ce.brainstem.readSessionFile(source)
%
% source is a basepath or a *.session.mat file. file is the absolute path of the
% session file. revision identifies its content; saveSessionFile and
% verifySessionFile refuse to act when the file has changed since.
file = char(source);
if isfolder(file), file = fullfile(file,[basenameFromBasepath(file),'.session.mat']); end
if ~isfile(file)
    error('ce:brainstem:MissingSessionFile','No session file: %s',file);
end
file = canonicalPath(file);
revision = fileFingerprint(file);
loaded = load(file,'session');
if ~isfield(loaded,'session') || ~isstruct(loaded.session) || ~isscalar(loaded.session)
    error('ce:brainstem:InvalidSessionFile','The file holds no session struct: %s',file);
end
session = loaded.session;
end
