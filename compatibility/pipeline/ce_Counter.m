function [  ] = ce_Counter(current,total,name)
%bz_Counter(current,total,name) counts up loop indices, given current index
%and the total number of indices. Displays a name of what's being counted.

%Add.... capability or fix for parforloop...
% Compatibility entry point. Implementation: ce.pipeline.showProgress.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = current; end
if nargin >= 2, ceArgs{end+1} = total; end
if nargin >= 3, ceArgs{end+1} = name; end
ce.pipeline.showProgress(ceArgs{:});
end
