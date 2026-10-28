function [xml, rxml] = LoadXml(fbasename,varargin)

% Compatibility entry point. Implementation: ce.io.neurosuite.readXml.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = fbasename; end
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.io.neurosuite.readXml(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.io.neurosuite.readXml(ceArgs{:});
    if nargout >= 1, xml = ceOutputs{1}; end
    if nargout >= 2, rxml = ceOutputs{2}; end
end
end
