function InstantaneousTheta = calcInstantaneousTheta2(session,varargin)
% Compatibility entry point. Implementation: ce.pipeline.prepareInstantaneousTheta.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = session; end
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.pipeline.prepareInstantaneousTheta(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.pipeline.prepareInstantaneousTheta(ceArgs{:});
    if nargout >= 1, InstantaneousTheta = ceOutputs{1}; end
end
end
