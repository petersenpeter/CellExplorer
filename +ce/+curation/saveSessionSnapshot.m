function result=saveSessionSnapshot(session,file,expectedHash)
%SAVESESSIONSNAPSHOT Guarded metadata persistence without imposing a new schema.
% Preserves companion MAT variables and archives exact previous bytes. Callers
% validate the fields they edit; the metadata editor validates its full schema.
% Optimistic revision checks are not a filesystem lock.
if ~isstruct(session) || ~isscalar(session)
    error('ce:curation:InvalidSessionFile','Expected a scalar session struct.');
end
file=ce.io.canonicalPath(file);
[folder,name,extension]=fileparts(file);
if ~strcmpi(extension,'.mat') || ~isfolder(folder) || isfolder(file)
    error('ce:io:InvalidDestination','Choose a MAT file in an existing directory.');
end
ce.curation.verifyFileRevision(file,expectedHash);
result=struct('saved',false,'file',file,'backup','','previousHash',expectedHash,'hash','');
if ~isempty(expectedHash)
    previous=load(file);
    if ~isfield(previous,'session') || ~isstruct(previous.session) || ~isscalar(previous.session)
        error('ce:curation:InvalidSessionFile','The existing destination is not a session MAT file.');
    end
    backupFolder=fullfile(folder,'revisions_session');
    if ~isfolder(backupFolder)
        [success,message]=mkdir(backupFolder);
        if ~success, error('ce:curation:BackupFailed','Cannot create backup directory: %s',message); end
    end
    [~,suffix]=fileparts(tempname(backupFolder));
    result.backup=fullfile(backupFolder,[name,'_',datestr(now,'yyyy-mm-dd_HHMMSS'),'_',suffix,'.mat']);
    ce.io.writeAtomic(result.backup,@(temporary) copyfile(file,temporary), ...
        @(temporary) ce.curation.verifyFileRevision(temporary,expectedHash));
end
payload=struct;
if ~isempty(expectedHash), payload=previous; end
payload.session=session;
ce.io.writeAtomic(file,@write,@verify);
result.saved=true;
    function write(temporary)
        save(temporary,'-struct','payload','-v7.3','-nocompression');
    end
    function verify(temporary)
        stored=load(temporary);
        if ~isequaln(stored,payload)
            error('ce:io:VerificationFailed','Staged session differs from the edited metadata.');
        end
        result.hash=ce.pipeline.fileFingerprint(temporary);
        ce.curation.verifyFileRevision(file,expectedHash);
    end
end
