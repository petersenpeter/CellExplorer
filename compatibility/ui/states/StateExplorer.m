function dataIn = StateExplorer(dataIn,varargin)
% % % % % % % % % % % % % % % % % % % % % % % % %
    % StateExplorer (BETA) is a visualizer for state data. StateExplorer is part of CellExplorer - https://CellExplorer.org/
    %
    % INPUTS:
    %   If a struct is provided, required fields are:
    %   dataIn.timestamps
    %   dataIn.data
    %
    %   session: session struct. Defined by CellExplorer: https://cellexplorer.org/datastructure/data-structure-and-format/#session-metadata
    %
    % OUTPUT
    % data structure containing state data
    %
    % Example calls:
    %    StateExplorer
    %    dataIn = StateExplorer(dataIn)
    %    StateExplorer(dataIn,'basepath',basepath)
    %    StateExplorer(dataIn,'session',session)
    %
    % By Peter Petersen
    % % % % % % % % % % % % % % % % % % % % % % % % %

    % Global variables
% Compatibility entry point. Implementation: ce.ui.states.editStates.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = dataIn; end
ceArgs = [ceArgs, varargin];
if nargin > 0, ceArgs = [ceArgs, {'callerVariableName',inputname(1)}]; end
if nargout == 0
    ce.ui.states.editStates(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.ui.states.editStates(ceArgs{:});
    if nargout >= 1, dataIn = ceOutputs{1}; end
end
end
