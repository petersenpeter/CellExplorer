function token = savedToken(url)
%SAVEDTOKEN The login the BrainSTEM MATLAB client saved for a server; '' when none.
% Never opens a browser or a dialog. The client keeps its logins in
% prefdir/brainstem_authentication.mat as a table with urls and tokens and, in
% newer versions, expires_at or saved_at (datenum). An expired login is not used.
% The client offers no call that reads a saved login without starting a new one,
% so the file is read here; brainstem.saved_token is used when a client has it.
token = '';
try
    if ~isempty(which('brainstem.saved_token'))
        token = char(brainstem.saved_token(url));
        return
    end
    file = fullfile(prefdir,'brainstem_authentication.mat');
    if ~isfile(file), return; end
    stored = load(file,'authentication');
    if ~isfield(stored,'authentication') || ~istable(stored.authentication), return; end
    logins = stored.authentication;
    names = logins.Properties.VariableNames;
    if ~all(ismember({'urls','tokens'},names)), return; end
    row = find(strcmp(url,logins.urls),1);
    if isempty(row), return; end
    expires = Inf;
    if ismember('expires_at',names), expires = cellNumber(logins.expires_at,row);
    elseif ismember('saved_at',names), expires = cellNumber(logins.saved_at,row) + 365;
    end
    if expires <= now, return; end
    found = logins.tokens(row); if iscell(found), found = found{1}; end
    if ischar(found) || (isstring(found) && isscalar(found)), token = char(found); end
catch
    token = '';
end
end

function value = cellNumber(column,row)
value = column(row); if iscell(value), value = value{1}; end
if ~isnumeric(value) || ~isscalar(value), value = Inf; end
end
