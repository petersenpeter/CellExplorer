function credentials = credentials
%CREDENTIALS User name and password for the Buzsaki lab database.
%
%   credentials = ce.buzlabdb.credentials
%
% The login is kept outside the CellExplorer folder, so it is never part of the
% repository. It is read from, in this order:
%   1. the environment variables BUZLABDB_USERNAME and BUZLABDB_PASSWORD (for
%      servers and clusters; both must be set)
%   2. the login saved on this computer by ce.buzlabdb.login
% Without either, username is 'user' and password is 'password', which means "not
% signed in": ce.buzlabdb.isActive is then false. This function never asks.
%
% Sign in once with ce.buzlabdb.login and remove the saved login with
% ce.buzlabdb.logout.
%
% See also ce.buzlabdb.login, ce.buzlabdb.logout, ce.buzlabdb.isActive.
credentials = struct('username','user','password','password');
username = getenv('BUZLABDB_USERNAME'); password = getenv('BUZLABDB_PASSWORD');
if ~isempty(username) && ~isempty(password)
    credentials.username = username; credentials.password = password;
    return
end
file = credentialsFile;
if ~isfile(file), return; end
try
    stored = load(file,'authentication');
    saved = stored.authentication;
    if isText(saved.username) && isText(saved.password)
        credentials.username = char(saved.username); credentials.password = char(saved.password);
    end
catch
    % An unreadable file is the same as no saved login.
end
end

function valid = isText(value)
valid = (ischar(value) && isrow(value)) || (isstring(value) && isscalar(value) && strlength(value) > 0);
end
