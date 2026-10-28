function out1 = nwb_exist_path(nwb_info,nwb_path,nwb_field)
% Checks if a path exist in a HDF5 file recursively. Returns the depth of the path that exist

% By Peter Petersen
% petersen.peter@gmail.com
% Compatibility entry point. Implementation: ce.io.nwb.getPathDepth.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = nwb_info; end
if nargin >= 2, ceArgs{end+1} = nwb_path; end
if nargin >= 3, ceArgs{end+1} = nwb_field; end
if nargout == 0
    ce.io.nwb.getPathDepth(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.io.nwb.getPathDepth(ceArgs{:});
    if nargout >= 1, out1 = ceOutputs{1}; end
end
end
