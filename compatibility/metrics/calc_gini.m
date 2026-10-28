function gini = calc_gini(bined_data)
% Calculates the gini coefficient
%
% bined_data = ones(1,100);     % Perfect equality: gini=0
% bined_data = [zeros(1,99) 1]; % Perfect inequality: gini~=1 (0.98 due to binning)

% Compatibility entry point; implementation: ce.metrics.calc_gini.
% Compatibility entry point. Implementation: ce.metrics.computeGini.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = bined_data; end
if nargout == 0
    ce.metrics.computeGini(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.metrics.computeGini(ceArgs{:});
    if nargout >= 1, gini = ceOutputs{1}; end
end
end
