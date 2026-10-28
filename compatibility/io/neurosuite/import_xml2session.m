function session = import_xml2session(xml_file,session)
% Imports channel groups from .xml file to sesssion struct

% By Peter Petersen
% petersen.peter@gmail.com
% Last edited: 16-03-2020
% Compatibility entry point. Implementation: ce.io.neurosuite.importSession.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = xml_file; end
if nargin >= 2, ceArgs{end+1} = session; end
if nargout == 0
    ce.io.neurosuite.importSession(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.io.neurosuite.importSession(ceArgs{:});
    if nargout >= 1, session = ceOutputs{1}; end
end
end
