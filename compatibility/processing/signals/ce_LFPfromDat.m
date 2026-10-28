function ce_LFPfromDat(session,varargin)
% perform lowpass (2 X output Fs) sinc filter on wideband data
% subsample the filtered data and save as a new flat binary
% basename must have basename.dat and basename.xml
% basepath is the full path for basename.dat
%
% note that sincFilter was altered to accomodate GPU filtering
%
%INPUTS
%   session     CellExplorer session meta data struct
%
%               Assumes presence of the following files:
%                   basePath/baseName.dat
%
%   (options)
%       'lopass'        (default: 450) low pass filter frequency
%       'outFs'         (default: session.extracellular.srLfp) sampling rate of the .lfp file;
%                       must divide session.extracellular.sr. Update session.extracellular.srLfp
%                       to the same value and save the session struct.
%       'overwrite'     (default: [] = ask with a dialog) what to do when basename.lfp exists:
%                       true deletes and recreates it, false stops with an error. Without a
%                       desktop (e.g. matlab -batch) and no explicit value it stops with an error.
%
%
% OUTPUT
%   Creates file:   basePath/baseName.lfp
%
%   If no sessionInfo.mat file previously exists, creates one with
%   the information from the .xml file, with the .lfp sampling frequency
%   and the lowpass filter used.
%
%
% Dependency: iosr tool box https://github.com/IoSR-Surrey/MatlabToolbox
%
% SMckenzie, BWatson, DLevenstein 2018,
% 12-11-2019: Peter Petersen: remamed script and made it compatible with the CellExplorer (and independent of buzcode)

%% Input handling
% Compatibility entry point. Implementation: ce.processing.signals.convertDatToLfp.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = session; end
ceArgs = [ceArgs, varargin];
ce.processing.signals.convertDatToLfp(ceArgs{:});
end
