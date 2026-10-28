function data = LoadBinaryChunk(fid,varargin)
% Default values
% Compatibility entry point. Implementation: ce.io.binary.readChunk.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = fid; end
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.io.binary.readChunk(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.io.binary.readChunk(ceArgs{:});
    if nargout >= 1, data = ceOutputs{1}; end
end
end
