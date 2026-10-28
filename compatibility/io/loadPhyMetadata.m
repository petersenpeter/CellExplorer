function session = loadPhyMetadata(session,clusteringpath_full)
% Loads metadata from Phy's npy files into session struct
    % Check the website of CellExplorer for more details: https://cellexplorer.org/

    % By Peter Petersen
    % petersen.peter@gmail.com
    % Last updated 06-09-2021

    % Todo
    % params.py (sr, nChannels, precision)
% Compatibility entry point. Implementation: ce.io.importPhyMetadata.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = session; end
if nargin >= 2, ceArgs{end+1} = clusteringpath_full; end
if nargout == 0
    ce.io.importPhyMetadata(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.io.importPhyMetadata(ceArgs{:});
    if nargout >= 1, session = ceOutputs{1}; end
end
end
