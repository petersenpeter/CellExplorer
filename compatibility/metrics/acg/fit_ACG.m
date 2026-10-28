function fit_params_out = fit_ACG(acg_narrow,plots,useParallel)
% This function is part of CellExplorer
    % Fits a tripple exponential to the autocorrelogram with 0.5ms bins from -50ms -> 50ms
    % This function requires the Curve Fitting Toolbox
    %
    % By Peter Petersen
    % Last edited: 21-09-2021;
% Compatibility entry point. Implementation: ce.metrics.acg.fitModel.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = acg_narrow; end
if nargin >= 2, ceArgs{end+1} = plots; end
if nargin >= 3, ceArgs{end+1} = useParallel; end
if nargout == 0
    ce.metrics.acg.fitModel(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.metrics.acg.fitModel(ceArgs{:});
    if nargout >= 1, fit_params_out = ceOutputs{1}; end
end
end
