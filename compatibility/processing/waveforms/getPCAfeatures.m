function PCA_features = getPCAfeatures(session)
% The script has a high memory usage as all waveforms are loaded into memory at the same time.
% If you experience a memory error, increase your swap/cashe file, and increase the amount of
% memory MATLAB can use.
%
% 1) Waveforms are extracted from the dat file via GPU enabled filters.
% 2) Features are calculated in parfor loops.
%
% Inputs
% basepath -  location of your data / dat file. rez structure from Kilosort
% clustering_path - location of your kilosort output.
%
% By Peter Petersen
% petersen.peter@gmail.com
% Last edited: 02-12-2019
% Compatibility entry point. Implementation: ce.processing.waveforms.computePcaFeatures.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = session; end
if nargout == 0
    ce.processing.waveforms.computePcaFeatures(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.processing.waveforms.computePcaFeatures(ceArgs{:});
    if nargout >= 1, PCA_features = ceOutputs{1}; end
end
end
