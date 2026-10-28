function session = readSession(file)
%READSESSION Read the named session MAT variable without discovery, UI or writes.
loaded = load(file,'session');
if ~isfield(loaded,'session')
    error('ce:io:InvalidSessionFile','The MAT file must contain a session variable: %s.',file);
end
session = loaded.session;
end
