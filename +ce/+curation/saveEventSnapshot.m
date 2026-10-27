function result=saveEventSnapshot(events,file,name,expectedHash)
%SAVEEVENTSNAPSHOT Preserve companion variables and exact previous event bytes.
assert(isstruct(events) && isscalar(events) && isvarname(name), ...
    'ce:curation:InvalidEvents','Expected a scalar event struct and valid event name.');
file=ce.io.canonicalPath(file); [folder,base,extension]=fileparts(file);
assert(strcmpi(extension,'.mat') && isfolder(folder) && ~isfolder(file), ...
    'ce:io:InvalidDestination','Choose a MAT file in an existing directory.');
ce.curation.verifyFileRevision(file,expectedHash);
payload=struct; result=struct('file',file,'hash','','backup','','saved',false);
if ~isempty(expectedHash)
    payload=load(file);
    assert(isfield(payload,name) && isstruct(payload.(name)) && isscalar(payload.(name)), ...
        'ce:curation:InvalidEvents','The saved event variable is missing or malformed.');
    backupFolder=fullfile(folder,'revisions_events');
    if ~isfolder(backupFolder)
        [ok,message]=mkdir(backupFolder);
        if ~ok, error('ce:curation:BackupFailed','Cannot create event backup directory: %s',message); end
    end
    [~,suffix]=fileparts(tempname(backupFolder));
    result.backup=fullfile(backupFolder,[base,'_',suffix,'.mat']);
    ce.io.writeAtomic(result.backup,@(temporary) copyfile(file,temporary), ...
        @(temporary) ce.curation.verifyFileRevision(temporary,expectedHash));
end
payload.(name)=events;
ce.io.writeAtomic(file,@(temporary) ce.io.writeMat(temporary,payload),@verify);
result.saved=true;
    function verify(temporary)
        if ~isequaln(load(temporary),payload)
            error('ce:io:VerificationFailed','Staged event data differ from the draft.');
        end
        result.hash=ce.pipeline.fileFingerprint(temporary);
        ce.curation.verifyFileRevision(file,expectedHash);
    end
end
