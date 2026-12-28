% Run the CellExplorer test suite. Start it without figure windows from a shell:
%   MATLAB_BIN=/path/to/matlab sh tests/run_background.sh
% The tests need no network, no recordings and no BrainSTEM account.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(root,fullfile(root,'calc_CellMetrics'),fullfile(root,'tests'));
results = runtests(fullfile(root,'tests'));
disp(table(results));
assert(all([results.Passed]),'%d test(s) did not pass.',nnz(~[results.Passed]));
