function [session,parameters,statusExit] = gui_session(sessionIn,parameters,activeTab)
% Displays a GUI allowing you to edit parameters for the CellExplorer and metadata for a session
%
% INPUTS
% sessionIn  : session struct to load into the GUI
% parameters : specific to the CellExplorer. Allows you to adjust its parameters from the GUI
%
% - Example calls:
% gui_session             % Tries to load session from current path, assumed to be a basepath. If no session struct exist, it will ask for user input
% gui_session(session)    % Load gui from session struct
% gui_session(basepath)   % Load from basepath
%
% OUTPUTS
% session    : session struct
% parameters : parameters struct
% statusExit : 1 for Apply & Close (formerly OK), 0 for Cancel/window close

% gui_session is part of CellExplorer: https://cellexplorer.org/

% % % % % % % % % % % % % % % % % % % % % %
% Database initialization
% Public entry point of the session editor. Implementation: ce.ui.session.editSession.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = sessionIn; end
if nargin >= 2, ceArgs{end+1} = parameters; end
if nargin >= 3, ceArgs{end+1} = activeTab; end
if nargout == 0
    ce.ui.session.editSession(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.ui.session.editSession(ceArgs{:});
    if nargout >= 1, session = ceOutputs{1}; end
    if nargout >= 2, parameters = ceOutputs{2}; end
    if nargout >= 3, statusExit = ceOutputs{3}; end
end
end
