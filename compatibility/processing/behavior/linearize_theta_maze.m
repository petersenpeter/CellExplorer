function behavior = linearize_theta_maze(behavior,maze)
% Linearize a 2D trajectory on the theta maze to a linear representation.
%
% Peter Petersen
% petersen.peter@gmail.com

% This is the circular track as used by Peter and Viktor
% The origin has to be the center of the maze


% Defining Arm and rim as states
% Compatibility entry point. Implementation: ce.processing.behavior.linearizeThetaMaze.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = behavior; end
if nargin >= 2, ceArgs{end+1} = maze; end
if nargout == 0
    ce.processing.behavior.linearizeThetaMaze(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.processing.behavior.linearizeThetaMaze(ceArgs{:});
    if nargout >= 1, behavior = ceOutputs{1}; end
end
end
