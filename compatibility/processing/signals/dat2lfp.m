function dat2lfp(session,show_waitbar)
% Creates a basename.lfp file from a basename.dat file (downsamples to 1250Hz)
%
% By Peter Petersen
% petersen.peter@gmail.com
% Last edited: 12-11-2019
% Compatibility entry point. Implementation: ce.processing.signals.convertDatToLfpChunked.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = session; end
if nargin >= 2, ceArgs{end+1} = show_waitbar; end
ce.processing.signals.convertDatToLfpChunked(ceArgs{:});
end
