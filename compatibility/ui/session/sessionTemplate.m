function session = sessionTemplate(input1,varargin)
% This script can be used to create a session struct (the metadata structure used by CellExplorer).
% It must be called from the basepath of your dataset, or be provided with a basepath as input (first input)
% Check the website of the CellExplorer for more details: https://cellexplorer.org/
%
% It will detect and load metadata files and fill out default metadata, including:
%    - Neurosuite xml file
%    - Buzcode sessionInfo file
%    - Intan's metadata file info.rhd
%    - Determine spike data format from existance of files and folders in the basepath (if any exist: Phy,
%         Klustakwik, Klustaviewa, UltraMegaSort2000, MClust)
%    - Detect Kilosort output folder
%    - Set default animal metadata (name, species, strain)
%    - Set default extracellular metadata
%    - Other parameters specified in this script.
%
% You can create your own custom template, simply by generating a new templatescript from this file and change the defaults accordingly
% E.g. : session = sessionTemplateCustom(input1,varargin)
%
% - Example calls:
% session = sessionTemplate(session)                                % Load session from session struct
% session = sessionTemplate(basepath,'showGUI',true)                % Load from basepath and shows gui
% session = sessionTemplate(basepath,'basename','name_of_session')
% Compatibility entry point. Implementation: ce.ui.session.prepareSession.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = input1; end
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.ui.session.prepareSession(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.ui.session.prepareSession(ceArgs{:});
    if nargout >= 1, session = ceOutputs{1}; end
end
end
