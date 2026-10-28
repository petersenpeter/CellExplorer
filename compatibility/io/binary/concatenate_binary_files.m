function concatenate_binary_files(inputFiles,outputFile)
% Creates a concatenated binary dat file
%
% Inputs:
% inputFiles: full path to input files (cell array)
% outputFile: full path to output file (char)
%
% By Peter Petersen
% petersen.peter@gmail.com

% Creating the command
% Compatibility entry point. Implementation: ce.io.binary.concatenateFiles.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = inputFiles; end
if nargin >= 2, ceArgs{end+1} = outputFile; end
ce.io.binary.concatenateFiles(ceArgs{:});
end
