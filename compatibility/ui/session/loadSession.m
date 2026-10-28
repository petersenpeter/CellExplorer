function session = loadSession(basepath,basename,varargin)
% Loads the session struct from existing basename.session.mat file from basepath. If no  basepath is providede it will try to load from current directory
% If the basename.session.mat is not available the session struct will be generated using the sessionTemplate script.
% Part of CellExplorer
%
% - Example calls:
% session = loadSession;
% session = loadSession(basepath); % Load session from basepath
% session = loadSession(basepath,basename,'showGUI',true); % Show GUI
% Compatibility entry point. Implementation: ce.ui.session.loadSession.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = basepath; end
if nargin >= 2, ceArgs{end+1} = basename; end
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.ui.session.loadSession(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.ui.session.loadSession(ceArgs{:});
    if nargout >= 1, session = ceOutputs{1}; end
end
end
