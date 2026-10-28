function acg = calc_logACGs(spikes_times,varargin)
% Calculates the log distributed ACG of the spikes and displays them.

    % By Peter Petersen
    % petersen.peter@gmail.com
    % Last edited: 21-09-2021
% Compatibility entry point. Implementation: ce.metrics.acg.computeLogAcg.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = spikes_times; end
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.metrics.acg.computeLogAcg(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.metrics.acg.computeLogAcg(ceArgs{:});
    if nargout >= 1, acg = ceOutputs{1}; end
end
end
