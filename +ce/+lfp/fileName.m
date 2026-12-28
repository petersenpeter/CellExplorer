function name = fileName(session)
%FILENAME Name of the LFP file of a session: basename.lfp, or basename.eeg.
%
%   name = ce.lfp.fileName(session)
%
% An error is raised when the session folder holds neither. Create the file
% with ce_LFPfromDat(session).

basepath = session.general.basePath;
basename = session.general.name;
if exist(fullfile(basepath,[basename,'.lfp']),'file')
    name = [basename,'.lfp'];
elseif exist(fullfile(basepath,[basename,'.eeg']),'file')
    name = [basename,'.eeg'];
else
    error('ce:lfp:noFile','No %s.lfp or %s.eeg in %s. Create it with ce_LFPfromDat(session).',basename,basename,basepath)
end

end
