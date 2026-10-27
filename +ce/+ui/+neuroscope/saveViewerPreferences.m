function hash=saveViewerPreferences(file,preferences,previous)
%SAVEVIEWERPREFERENCES Guard personal-file writes independently of metadata.
folder=fileparts(file);
if ~isfolder(folder)
    [ok,message]=mkdir(folder); if ~ok, error('ce:ui:PreferencesWrite','%s',message); end
end
ce.curation.verifyFileRevision(file,previous);
ce.io.writeAtomic(file,@(temporary) ce.io.writeMat(temporary,struct('preferences',preferences)), ...
    @(temporary) ce.curation.verifyFileRevision(file,previous));
hash=ce.pipeline.fileFingerprint(file);
end
