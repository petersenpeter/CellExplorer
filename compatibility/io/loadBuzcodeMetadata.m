function session = loadBuzcodeMetadata(session)
% % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % %
    % Loading channel group parameters from sessionInfo
    % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % %
% Compatibility entry point. Implementation: ce.io.importBuzcodeMetadata.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = session; end
if nargout == 0
    ce.io.importBuzcodeMetadata(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.io.importBuzcodeMetadata(ceArgs{:});
    if nargout >= 1, session = ceOutputs{1}; end
end
end
