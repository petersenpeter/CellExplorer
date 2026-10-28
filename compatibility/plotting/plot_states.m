function plot_states(states1,t1,t2,ylim1,ax1)

% Compatibility entry point. Implementation: ce.plotting.plotStates.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = states1; end
if nargin >= 2, ceArgs{end+1} = t1; end
if nargin >= 3, ceArgs{end+1} = t2; end
if nargin >= 4, ceArgs{end+1} = ylim1; end
if nargin >= 5, ceArgs{end+1} = ax1; end
ce.plotting.plotStates(ceArgs{:});
end
