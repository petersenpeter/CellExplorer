function intanDig = loadIntanDigital(session)
% function gives out the digital inputs as raw datapoints. Also saves the imported data
% Documentation for Intantech data file formats: http://intantech.com/files/Intan_RHD2000_data_file_formats.pdf
%
% INPUT
% session: session struct
%
% OUTPUTS
% intanDig.on: on-state changes for each channel [in seconds]
% intanDig.off: off-state changes for each channel [in seconds]
%
% By Peter Petersen
% petersen.peter@gmail.com
% Compatibility entry point. Implementation: ce.pipeline.importIntanDigital.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = session; end
if nargout == 0
    ce.pipeline.importIntanDigital(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.pipeline.importIntanDigital(ceArgs{:});
    if nargout >= 1, intanDig = ceOutputs{1}; end
end
end
