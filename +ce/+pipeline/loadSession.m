function [session,showEditor] = loadSession(basepath,basename,varargin)
% Loads the session struct from existing basename.session.mat file from basepath. If no  basepath is providede it will try to load from current directory
% If the basename.session.mat is not available the session struct will be generated using the sessionTemplate script.
% Part of CellExplorer
%
% - Example calls:
% session = ce.pipeline.loadSession;
% session = ce.pipeline.loadSession(basepath); % Load session from basepath
%
% This function opens no window. 'showGUI' is accepted for the public loadSession
% command and returned as showEditor; the caller opens the session editor:
% [session,showEditor] = ce.pipeline.loadSession(basepath,basename,'showGUI',true);
% if showEditor, session = ce.ui.session.editSession(session); end

p = inputParser;
addParameter(p,'basepath',[],@ischar);
addParameter(p,'basename',[],@ischar);
addParameter(p,'showGUI',false,@islogical); % Returned as showEditor; see above
addParameter(p,'sessionTemplate',true,@islogical); % Generates a session struct using the session-template script

% Parsing inputs
parse(p,varargin{:})
parameters = p.Results;

% Setting current folder as basepath if not provided
if ~exist('basepath','var')
    basepath = pwd;
end

% Determining the basename if not provided
if ~exist('basename','var') || isempty(basename)
    basename = ce.io.basenameFromBasepath(basepath);
end

file = fullfile(basepath,[basename,'.session.mat']);
if exist(file,'file')
    % Loads an existing session struct from the basepath: basename.session.mat
    session = ce.io.readSession(file);
elseif parameters.sessionTemplate
    % Generates the session struct using the sessionTemplate script if no file exist
    session = ce.pipeline.prepareSession(basepath,'basename',basename);
else
    % Returns an error
    error('No session file exist')
end

session.general.basePath = basepath;

% The session editor, if requested, is opened by the caller
showEditor = parameters.showGUI;
