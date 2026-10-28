function lfpExtension = exist_LFP(session)
% Checks for an existing LFP file
%
% By Peter Petersen
% petersen.peter@gmail.com
% Last edited: 12-11-2019
% Compatibility entry point. Implementation: ce.pipeline.ensureLfp.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = session; end
if nargout == 0
    ce.pipeline.ensureLfp(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.pipeline.ensureLfp(ceArgs{:});
    if nargout >= 1, lfpExtension = ceOutputs{1}; end
end
end
