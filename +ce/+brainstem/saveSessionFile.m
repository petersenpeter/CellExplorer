function receipt = saveSessionFile(session,file,revision)
%SAVESESSIONFILE Save a synchronized session over the file it was read from.
%
%   receipt = ce.brainstem.saveSessionFile(session,file,revision)
%
% revision is the third output of readSessionFile. The save is refused when the
% session does not pass validateSession or when the file changed since it was
% read. The previous file is copied to revisions_session/ beside it first, other
% variables in the file are kept, and the new file replaces the old one only after
% it was written completely and read back.
%
%   receipt.file     the session file
%   receipt.backup   copy of the file as it was before this save
%   receipt.revision revision of the saved file
report = ce.brainstem.validateSession(session);
if ~report.valid
    error('ce:brainstem:InvalidSession','%s: %s',report.errors(1).path,report.errors(1).message);
end
file = canonicalPath(file);
[folder,name,extension] = fileparts(file);
if ~strcmpi(extension,'.mat') || ~isfolder(folder) || isfolder(file)
    error('ce:brainstem:InvalidDestination','Choose a MAT file in an existing folder: %s',file);
end
ce.brainstem.verifySessionFile(file,revision);
receipt = struct('file',file,'backup','','revision','');
payload = struct;
if ~isempty(revision)
    payload = load(file);
    backupFolder = fullfile(folder,'revisions_session');
    if ~isfolder(backupFolder)
        [success,message] = mkdir(backupFolder);
        if ~success, error('ce:brainstem:BackupFailed','Cannot create %s: %s',backupFolder,message); end
    end
    [~,suffix] = fileparts(tempname);
    receipt.backup = fullfile(backupFolder,[name,'_',char(datetime('now','Format','yyyy-MM-dd_HHmmss')),'_',suffix(1:6),'.mat']);
    [success,message] = copyfile(file,receipt.backup);
    if ~success, error('ce:brainstem:BackupFailed','Cannot back up %s: %s',file,message); end
end
payload.session = session;
temporary = [tempname(folder),'.mat'];
cleanup = onCleanup(@() removeFile(temporary));
save(temporary,'-struct','payload','-v7.3','-nocompression');
stored = load(temporary);
if ~isequaln(stored,payload)
    error('ce:brainstem:SaveFailed','The session file could not be written completely: %s',file);
end
receipt.revision = fileFingerprint(temporary);
ce.brainstem.verifySessionFile(file,revision);
[success,message] = movefile(temporary,file,'f');
if ~success, error('ce:brainstem:SaveFailed','Could not replace %s: %s',file,message); end
end

function removeFile(file)
if isfile(file), delete(file); end
end
