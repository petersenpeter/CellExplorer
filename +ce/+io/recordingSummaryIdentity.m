function identity=recordingSummaryIdentity(file,channels,precision,sr,gain)
%RECORDINGSUMMARYIDENTITY Cheap identity for a derived recording overview.
% Size/mtime validation avoids hashing the full recording on every reopen.
validateattributes(channels,{'numeric'},{'scalar','integer','positive','finite'});
validateattributes(sr,{'numeric'},{'scalar','real','positive','finite'});
validateattributes(gain,{'numeric'},{'scalar','real','positive','finite'});
file=ce.io.canonicalPath(file); info=dir(file);
assert(isscalar(info) && ~info.isdir,'ce:overview:MissingSource','Summary source is unavailable.');
frameBytes=channels*ce.io.binaryPrecision(precision);
assert(info.bytes>0 && info.bytes<=flintmax && rem(info.bytes,frameBytes)==0, ...
    'ce:overview:InvalidSource','Summary source must contain complete, nonempty recording frames.');
[~,~,endian]=computer;
identity=struct('version',1,'file',file,'bytes',info.bytes,'modified',info.datenum, ...
    'channels',double(channels),'precision',char(precision),'sr',double(sr), ...
    'gain',double(gain),'endian',endian,'bins',4096);
end
