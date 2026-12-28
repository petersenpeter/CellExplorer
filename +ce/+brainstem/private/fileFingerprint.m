function hash = fileFingerprint(file)
%FILEFINGERPRINT SHA-256 of a file's content, read in blocks.
[fid,message] = fopen(file,'rb');
if fid == -1, error('ce:brainstem:UnreadableFile','Cannot read %s: %s',file,message); end
cleanup = onCleanup(@() fclose(fid));
digest = java.security.MessageDigest.getInstance('SHA-256');
while ~feof(fid)
    bytes = fread(fid,1024*1024,'*uint8');
    if ~isempty(bytes), digest.update(typecast(bytes,'int8')); end
end
hash = lower(reshape(dec2hex(typecast(digest.digest(),'uint8'),2)',1,[]));
end
