function data_out = loadBinaryData(varargin)
% loadBinaryData - Load data from a binary file.
%
% https://cellexplorer.org/datastructure/data-structure-and-format/#raw-data-file-format
%
% Example calls
% data_out = loadBinaryData('session',session,'channels',1,'start',100,'duration',200);
% data_out = loadBinaryData('session',session,'memmap',true);
%
%  Reading a subset of the data can be done in two different manners: either
%  by specifying start time and duration (more intuitive), or by indicating
%  the position and size of the subset in terms of number of samples per
%  channel (more accurate).
% Compatibility entry point. Implementation: ce.io.binary.readSession.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.io.binary.readSession(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.io.binary.readSession(ceArgs{:});
    if nargout >= 1, data_out = ceOutputs{1}; end
end
end
