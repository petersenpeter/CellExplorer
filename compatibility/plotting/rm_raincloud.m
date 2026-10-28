function h = rm_raincloud(data, colours, plot_top_to_bottom, density_type, bandwidth)
%% check dimensions of data
% Compatibility entry point. Implementation: ce.plotting.plotRepeatedRaincloud.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = data; end
if nargin >= 2, ceArgs{end+1} = colours; end
if nargin >= 3, ceArgs{end+1} = plot_top_to_bottom; end
if nargin >= 4, ceArgs{end+1} = density_type; end
if nargin >= 5, ceArgs{end+1} = bandwidth; end
if nargout == 0
    ce.plotting.plotRepeatedRaincloud(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.plotting.plotRepeatedRaincloud(ceArgs{:});
    if nargout >= 1, h = ceOutputs{1}; end
end
end
