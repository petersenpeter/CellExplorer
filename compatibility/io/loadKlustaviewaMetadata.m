function session = loadKlustaviewaMetadata(session,kwik_file)
% Loads metadata from Klustaviewa's kwik file into the session struct
% Check the website of CellExplorer for more details: https://cellexplorer.org/

% By Peter Petersen
% petersen.peter@gmail.com
% Last updated 20-03-2022
% Compatibility entry point. Implementation: ce.io.importKlustaviewaMetadata.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = session; end
if nargin >= 2, ceArgs{end+1} = kwik_file; end
if nargout == 0
    ce.io.importKlustaviewaMetadata(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.io.importKlustaviewaMetadata(ceArgs{:});
    if nargout >= 1, session = ceOutputs{1}; end
end
end
