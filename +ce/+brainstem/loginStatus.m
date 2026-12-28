function status = loginStatus(api)
%LOGINSTATUS Whether this computer is set up and signed in for BrainSTEM, for display.
%
%   status = ce.brainstem.loginStatus
%   status = ce.brainstem.loginStatus(api)   for a connection that is already open
%
% Makes no request and never starts a login: it looks for the BrainSTEM MATLAB
% client on the path, and for a token in BRAINSTEM_API_TOKEN or in the login the
% client saved on this computer. A saved login that the server has since revoked
% still reads as signed in here.
%
%   status.client    true when the BrainSTEM MATLAB client is on the path
%   status.signedIn  true when a login is at hand
%   status.server    address of the BrainSTEM server; '' without the client
%   status.text      'BrainSTEM is not set up on this computer', 'Not signed in to
%                    www.brainstem.org' or 'Signed in to www.brainstem.org'
status = struct('client',false,'signedIn',false,'server','','text','BrainSTEM is not set up on this computer');
if nargin > 0 && isstruct(api) && isfield(api,'url')
    status.client = true; status.signedIn = true; status.server = api.url;
else
    if isempty(which('brainstem.load')) || isempty(which('brainstem.save')), return; end
    status.client = true;
    try
        [url,token] = brainstem.env_defaults();
        url = char(url);
        if isempty(url) || url(end) ~= '/', url = [url,'/']; end
        status.server = url;
        status.signedIn = ~isempty(token) || ~isempty(savedToken(url));
    catch
    end
end
host = regexp(status.server,'^\w+://([^/]+)','tokens','once');
if isempty(host), host = {'BrainSTEM'}; end
if status.signedIn, status.text = ['Signed in to ',host{1}]; else, status.text = ['Not signed in to ',host{1}]; end
end
