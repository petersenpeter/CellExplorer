function session = loadNeurosuiteMetadata(session)
% % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % %
% Loading channel group parameters from xml
% % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % %
% Compatibility entry point. Implementation: ce.io.neurosuite.importMetadata.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = session; end
if nargout == 0
    ce.io.neurosuite.importMetadata(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.io.neurosuite.importMetadata(ceArgs{:});
    if nargout >= 1, session = ceOutputs{1}; end
end
end
