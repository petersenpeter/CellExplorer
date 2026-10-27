function tests=testSessionBookmarks
tests=functiontests(localfunctions);
end
function setup(t)
t.TestData.folder=tempname; mkdir(t.TestData.folder);
t.TestData.file=fullfile(t.TestData.folder,'recording.session.mat');
end
function teardown(t)
rmdir(t.TestData.folder,'s');
end
function testRoundTripAndRelocation(t)
file=t.TestData.file; session=struct('general',struct('notes','original'));
s=ce.curation.SessionBookmarkStore(file,session);
verifyFalse(t,isfile(file)); s.add('Theta',1.25); s.rename(1,'Theta peak');
stored=load(file); verifyEqual(t,stored.session.bookmarks,s.Entries);
verifyEqual(t,stored.session.general,session.general);
other=fullfile(t.TestData.folder,'moved.session.mat'); copyfile(file,other);
moved=ce.curation.SessionBookmarkStore(other,struct); verifyEqual(t,moved.Entries,s.Entries);
s.remove(1); stored=load(file); verifyEmpty(t,stored.session.bookmarks);
reopened=ce.curation.SessionBookmarkStore(file,struct); verifyTrue(t,reopened.HasBookmarks);
end
function testPatchPreservesExternalMetadataAndCompanionVariables(t)
file=t.TestData.file; session=struct('general',struct('notes','original'));
ce.io.writeMat(file,struct('session',session,'companion',[1 nan 3]));
s=ce.curation.SessionBookmarkStore(file,struct);
session.general.notes='External metadata'; session.custom=struct('untouched',42);
ce.io.writeMat(file,struct('session',session,'companion',[1 nan 3]));
before=ce.pipeline.fileFingerprint(file);
draft=session; draft.general.notes='Unsaved viewer draft';
s.add('Sharp wave',2,draft);
stored=load(file); verifyEqual(t,stored.session.general.notes,'External metadata');
verifyEqual(t,stored.session.custom,session.custom); verifyEqual(t,stored.companion,[1 nan 3]);
verifyEqual(t,s.PreviousRevision,before);
backups=dir(fullfile(t.TestData.folder,'revisions_session','*.mat'));
verifyEqual(t,numel(backups),1);
verifyEqual(t,ce.pipeline.fileFingerprint(fullfile(backups.folder,backups.name)),before);
end
function testStaleBookmarksAndFullMetadataSaveRejected(t)
file=t.TestData.file; a=ce.curation.SessionBookmarkStore(file,struct); a.add('First',1);
b=ce.curation.SessionBookmarkStore(file,struct); baseline=b.Revision;
draft=load(file,'session'); a.rename(1,'External'); before=ce.pipeline.fileFingerprint(file);
opened=ce.curation.SessionBookmarkStore(file,draft.session);
verifyEqual(t,opened.Entries(1).name,'External'); % Saved metadata is authoritative.
verifyError(t,@() b.rename(1,'Stale'),'ce:ui:BookmarkConflict');
verifyError(t,@() ce.curation.saveSessionSnapshot(draft.session,file,baseline),'ce:curation:FileRevisionChanged');
verifyEqual(t,ce.pipeline.fileFingerprint(file),before); verifyEqual(t,b.Entries(1).name,'First');
b.reload(); b.rename(1,'Reloaded'); verifyEqual(t,b.Entries(1).name,'Reloaded');
end
function testExplicitLegacyImportAndEmptyDoesNotReimport(t)
file=t.TestData.file;
legacy=ce.ui.neuroscope.BookmarkStore(t.TestData.folder,t.TestData.folder,'recording');
legacy.add('Old position',4); legacyHash=ce.pipeline.fileFingerprint(legacy.File);
s=ce.curation.SessionBookmarkStore(file,struct,t.TestData.folder);
verifyTrue(t,s.CanImport); verifyEmpty(t,s.Entries); verifyFalse(t,isfile(file));
s.importPersonal(); verifyEqual(t,s.Entries,legacy.Entries); verifyFalse(t,s.CanImport);
verifyEqual(t,ce.pipeline.fileFingerprint(legacy.File),legacyHash);
s.remove(1);
s=ce.curation.SessionBookmarkStore(file,struct,t.TestData.folder);
verifyFalse(t,s.CanImport); verifyEmpty(t,s.Entries);
verifyError(t,@() s.importPersonal(),'ce:ui:BookmarkConflict');
end
function testLegacyImportDoesNotOverwriteNewSessionBookmarks(t)
file=t.TestData.file;
legacy=ce.ui.neuroscope.BookmarkStore(t.TestData.folder,t.TestData.folder,'recording'); legacy.add('Old',4);
s=ce.curation.SessionBookmarkStore(file,struct,t.TestData.folder);
other=ce.curation.SessionBookmarkStore(file,struct); other.add('Shared',2);
before=ce.pipeline.fileFingerprint(file);
verifyError(t,@() s.importPersonal(),'ce:ui:BookmarkConflict');
verifyEqual(t,ce.pipeline.fileFingerprint(file),before); verifyEmpty(t,s.Entries);
end
function testInvalidEntriesAndWriteFailurePreserveState(t)
file=t.TestData.file; s=ce.curation.SessionBookmarkStore(file,struct); s.add('First',1);
before=ce.pipeline.fileFingerprint(file);
verifyError(t,@() s.add('first',2),'ce:ui:DuplicateBookmark');
verifyError(t,@() s.rename(1,' '),'ce:ui:InvalidBookmarkName');
verifyEqual(t,ce.pipeline.fileFingerprint(file),before);
% A blocked backup directory must leave destination bytes and entries intact.
fid=fopen(fullfile(t.TestData.folder,'revisions_session'),'w'); fclose(fid);
verifyError(t,@() s.add('Second',2),'ce:curation:BackupFailed');
verifyEqual(t,ce.pipeline.fileFingerprint(file),before); verifyEqual(t,numel(s.Entries),1);
end
function testDeletedFileCannotBeResurrectedByStaleViewer(t)
s=ce.curation.SessionBookmarkStore(t.TestData.file,struct); s.add('First',1); delete(s.File);
verifyError(t,@() s.add('Second',2),'ce:ui:BookmarkConflict'); verifyFalse(t,isfile(s.File));
end
function testDraftForNewSessionAndUnsupportedSchema(t)
file=t.TestData.file; s=ce.curation.SessionBookmarkStore(file,struct('notes','initial'));
s.add('First',1,struct('notes','latest draft')); stored=load(file);
verifyEqual(t,stored.session.notes,'latest draft');
stored.session.bookmarks(1).unexpected=true; ce.io.writeMat(file,stored);
verifyError(t,@() ce.curation.SessionBookmarkStore(file,struct),'ce:ui:InvalidBookmarks');
before=s.Entries; revision=s.Revision;
verifyError(t,@() s.reload(),'ce:ui:InvalidBookmarks');
verifyEqual(t,s.Entries,before); verifyEqual(t,s.Revision,revision);
end
