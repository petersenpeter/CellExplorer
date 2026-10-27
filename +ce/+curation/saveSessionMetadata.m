function result=saveSessionMetadata(session,file,expectedHash)
%SAVESESSIONMETADATA Validate, archive exact previous bytes, then replace.
% expectedHash is mandatory: empty means a new destination. Optimistic revision
% checks protect normal concurrent edits; this is not a filesystem lock.
report=ce.data.validateSessionMetadata(session);
if ~report.valid
    error('ce:curation:InvalidSessionMetadata','%s: %s',report.errors(1).path,report.errors(1).message);
end
result=ce.curation.saveSessionSnapshot(session,file,expectedHash);
end
