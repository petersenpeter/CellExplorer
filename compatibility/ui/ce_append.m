function array3 = ce_append(array1,array2)
% Mimics Matlab's append function introduced in 2019a
%
% By Peter Petersen
% petersen.peter@gmail.com
% Compatibility entry point. Implementation: ce.ui.appendStrings.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = array1; end
if nargin >= 2, ceArgs{end+1} = array2; end
if nargout == 0
    ce.ui.appendStrings(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.ui.appendStrings(ceArgs{:});
    if nargout >= 1, array3 = ceOutputs{1}; end
end
end
