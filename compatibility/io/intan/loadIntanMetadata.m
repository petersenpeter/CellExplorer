function session = loadIntanMetadata(session,basepathIn)
% Loads info about time series from the Intan metadatafile info.rhd
%
% dependencies: read_Intan_RHD2000_file_from_basepath

% Check the website of CellExplorer for more details: https://CellExplorer.org/

% By Peter Petersen
% petersen.peter@gmail.com
% Last updated 30-01-2020
% Compatibility entry point. Implementation: ce.io.intan.importMetadata.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = session; end
if nargin >= 2, ceArgs{end+1} = basepathIn; end
if nargout == 0
    ce.io.intan.importMetadata(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.io.intan.importMetadata(ceArgs{:});
    if nargout >= 1, session = ceOutputs{1}; end
end
end
