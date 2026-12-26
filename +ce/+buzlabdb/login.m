function login(username,password)
%LOGIN Save your Buzsaki lab database login on this computer.
%
%   ce.buzlabdb.login                        asks for the user name and password
%   ce.buzlabdb.login(username,password)     for scripts
%
% The login is saved in your MATLAB preferences folder (prefdir), outside the
% CellExplorer folder, and is used by every function in ce.buzlabdb from then on.
% On macOS and Linux only you can read the file. The password is stored as text,
% as the database expects it with every request; use ce.buzlabdb.logout to remove
% it. On a server or cluster, set the environment variables BUZLABDB_USERNAME and
% BUZLABDB_PASSWORD instead; they take precedence over a saved login.
%
% Prefer the form without arguments: a password typed as an argument stays in the
% command history. The login is not checked against the database here; a wrong
% one shows as a failed request.
%
% See also ce.buzlabdb.logout, ce.buzlabdb.credentials.
if nargin == 0
    answer = inputdlg({'User name (buzsakilab.com)','Password'},'Buzsaki lab database',[1 50]);
    if isempty(answer), return; end
    username = answer{1}; password = answer{2};
elseif nargin ~= 2
    error('ce:buzlabdb:InvalidArguments','Call ce.buzlabdb.login without arguments, or with a user name and a password.');
end
username = strtrim(char(username)); password = char(password);
if isempty(username) || isempty(password) || ~isrow(username) || ~isrow(password)
    error('ce:buzlabdb:InvalidArguments','Give both a user name and a password.');
end
file = credentialsFile;
authentication = struct('username',username,'password',password,'saved_at',now);
save(file,'authentication');
if ~ispc
    % Readable and writable by the owner only
    system(sprintf('chmod 600 "%s"',file));
end
fprintf('Signed in to the Buzsaki lab database as %s. The login is saved in %s\n',username,file);
end
