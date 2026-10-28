function s1 = num2strCommaSeparated(n)

% Compatibility entry point. Implementation: ce.ui.formatCommaSeparated.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = n; end
if nargout == 0
    ce.ui.formatCommaSeparated(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.ui.formatCommaSeparated(ceArgs{:});
    if nargout >= 1, s1 = ceOutputs{1}; end
end
end
