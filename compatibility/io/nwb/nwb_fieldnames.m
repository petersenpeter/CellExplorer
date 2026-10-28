function out1 = nwb_fieldnames(nwb_info,nwb_path)
% Return list of fields for a nwb internal path

% By Peter Petersen
% petersen.peter@gmail.com
% Compatibility entry point. Implementation: ce.io.nwb.getFieldNames.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = nwb_info; end
if nargin >= 2, ceArgs{end+1} = nwb_path; end
if nargout == 0
    ce.io.nwb.getFieldNames(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.io.nwb.getFieldNames(ceArgs{:});
    if nargout >= 1, out1 = ceOutputs{1}; end
end
end
