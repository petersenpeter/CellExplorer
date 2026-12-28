function logout
%LOGOUT Remove the Buzsaki lab database login saved on this computer.
%
%   ce.buzlabdb.logout
%
% A login given through the environment variables BUZLABDB_USERNAME and
% BUZLABDB_PASSWORD is not changed here; clear it with setenv('BUZLABDB_PASSWORD','').
%
% See also ce.buzlabdb.login, ce.buzlabdb.credentials.
file = credentialsFile;
if isfile(file)
    delete(file);
    fprintf('Signed out of the Buzsaki lab database: the saved login was removed.\n');
else
    fprintf('No saved login for the Buzsaki lab database on this computer.\n');
end
end
