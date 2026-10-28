function file = probabilityTableFile
%PROBABILITYTABLEFILE Resolve the optional table across the compatibility folder rename.
% Wrapper relocation must not activate bundled ProbSynMat.mat or change which
% user-supplied ce_ProbSynMat.mat is used by detection and cache fingerprints.
file = ce.io.resolveCompatibilityFile('ce_ProbSynMat.mat');
end
