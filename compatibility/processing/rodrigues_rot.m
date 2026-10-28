function v_rot = rodrigues_rot(v,k,theta)

% Compatibility entry point. Implementation: ce.processing.rotateRodrigues.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = v; end
if nargin >= 2, ceArgs{end+1} = k; end
if nargin >= 3, ceArgs{end+1} = theta; end
if nargout == 0
    ce.processing.rotateRodrigues(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.processing.rotateRodrigues(ceArgs{:});
    if nargout >= 1, v_rot = ceOutputs{1}; end
end
end
