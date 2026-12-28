function api = connect(varargin)
%CONNECT Handle to a BrainSTEM server through the official MATLAB client.
%
%   api = ce.brainstem.connect
%   api = ce.brainstem.connect('url',URL,'token',TOKEN,'interactive',false)
%   api = ce.brainstem.connect('anonymous',true)
%
% An anonymous connection reads BrainSTEM's public portal (the shared catalog of
% probe and optic fiber designs, species and strains, and public projects). It
% needs no login, never asks for one, and cannot write.
%
% Requires brainstem_matlab_api_tools on the MATLAB path. The token comes from the
% 'token' argument, then BRAINSTEM_API_TOKEN, then the login the client saved on
% this computer for that server, then (interactive only) the client's browser
% login. Noninteractive calls never open a browser or a dialog.
%
% BRAINSTEM_API_TOKEN belongs to the server in BRAINSTEM_API_URL (default
% https://www.brainstem.org/) and is sent to that server only. For any other
% 'url', such as the server a session file's link names, only a 'token' argument
% or a login made for that server is used.
%
% The returned struct is the only network boundary of this package:
%   api.url                      server address with a trailing slash
%   api.load(model,Name,Value)   read records ('id', 'filter', 'load_all')
%   api.save(model,data)         create (no id) or partially update (id) one record
% Tests and offline tools supply a struct with the same three fields.
%
% Records are never deleted, and updates are sent as PATCH: a PUT would also
% reassign the record's creator on the server.
p = inputParser;
addParameter(p,'url','',@(x) ischar(x) || (isstring(x) && isscalar(x)));
addParameter(p,'token','',@(x) ischar(x) || (isstring(x) && isscalar(x)));
addParameter(p,'interactive',true,@(x) islogical(x) && isscalar(x));
addParameter(p,'anonymous',false,@(x) islogical(x) && isscalar(x));
parse(p,varargin{:});
if isempty(which('brainstem.load')) || isempty(which('brainstem.save'))
    error('ce:brainstem:ClientMissing', ...
        ['The BrainSTEM MATLAB client is not on the path. Get it from ', ...
        'https://github.com/brainstem-org/brainstem_matlab_api_tools and add its folder to the MATLAB path.']);
end
[ownUrl,ownToken] = brainstem.env_defaults();
ownUrl = withSlash(char(ownUrl)); url = ownUrl;
if ~isempty(p.Results.url), url = withSlash(char(p.Results.url)); end
% The environment's token is a credential for the environment's server. A url from
% elsewhere (a session file's link) never receives it.
elsewhere = ~strcmpi(url,ownUrl);
token = char(p.Results.token);
if isempty(token) && ~elsewhere, token = char(ownToken); end
if p.Results.anonymous
    % No token is sent, so no login can be started; the public portal only.
    open = struct('url',url,'token','');
    api = struct('url',url, ...
        'load',@(model,varargin) brainstem.load('model',model,'portal','public','settings',open,varargin{:}), ...
        'save',@readOnly);
    return
end
if isempty(token) && ~p.Results.interactive
    token = savedToken(url);
    if isempty(token)
        error('ce:brainstem:NotAuthenticated', ...
            ['Not signed in to BrainSTEM (%s) on this computer. Sign in from a BrainSTEM menu in CellExplorer, ', ...
            'set BRAINSTEM_API_TOKEN or pass ''token''; noninteractive calls do not open a login.'],url);
    end
end
if isempty(token) && elsewhere
    % The client would send the environment's token to this server too, so the login
    % is taken from what it saved for this server, or made for it in the browser.
    token = savedToken(url);
    if isempty(token) && ~isempty(which('brainstem.get_token')), token = char(brainstem.get_token(url)); end
    if isempty(token)
        error('ce:brainstem:NotAuthenticated','BrainSTEM login to %s was not completed.',url);
    end
end
if isempty(token)
    client = BrainstemClient('url',url); % saved login, or browser login
    token = client.token;
    if isempty(token)
        error('ce:brainstem:NotAuthenticated','BrainSTEM login was not completed.');
    end
end
settings = struct('url',url,'token',token);
api = struct('url',url, ...
    'load',@(model,varargin) brainstem.load('model',model,'settings',settings,varargin{:}), ...
    'save',@(model,data) saveRecord(model,data,settings));
end

function url = withSlash(url)
if isempty(url) || url(end) ~= '/', url = [url,'/']; end
end

function output = readOnly(varargin) %#ok<STOUT>
error('ce:brainstem:ReadOnly','An anonymous BrainSTEM connection reads the public portal and cannot write.');
end

function output = saveRecord(model,data,settings)
if isfield(data,'id') && ~isempty(data.id)
    output = brainstem.save('data',data,'model',model,'settings',settings,'method','patch');
else
    output = brainstem.save('data',data,'model',model,'settings',settings);
end
end
