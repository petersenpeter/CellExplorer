function enableDatabase = isActive
    enableDatabase = false;
    if ~isempty(which('ce.buzlabdb.loadSettings'))
        credentials = ce.buzlabdb.credentials;
        if ~strcmp(credentials.username,'user')
            enableDatabase = true;
        end
    end
end
