function session = loadKiloSortMetadata(session,rezFile)
% Loads metadata from KiloSort's rez structure into session struct
%
% Check the website of CellExplorer for more details: https://cellexplorer.org/

% By Peter Petersen
% petersen.peter@gmail.com
% Last updated 19-10-2020
% Compatibility entry point. Implementation: ce.io.importKilosortMetadata.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = session; end
if nargin >= 2, ceArgs{end+1} = rezFile; end
if nargout == 0
    ce.io.importKilosortMetadata(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.io.importKilosortMetadata(ceArgs{:});
    if nargout >= 1, session = ceOutputs{1}; end
end
end
