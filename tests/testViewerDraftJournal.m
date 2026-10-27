function tests=testViewerDraftJournal
tests=functiontests(localfunctions);
end
function testRecoverAndRetireWithoutSourceWrites(t)
folder=tempname; mkdir(folder); cleanup=onCleanup(@() rmdir(folder,'s')); %#ok<NASGU>
file=fullfile(folder,'s.session.mat'); ce.io.writeMat(file,struct('session',struct('notes','saved')));
hash=ce.pipeline.fileFingerprint(file); a=ce.curation.ViewerDraftJournal(folder);
a.checkpoint(file,hash,struct('notes','draft')); b=ce.curation.ViewerDraftJournal(folder);
c=b.discover(file); verifyNumElements(t,c,1); verifyEmpty(t,c.error);
verifyEqual(t,b.restore(c),struct('notes','draft')); verifyEqual(t,ce.pipeline.fileFingerprint(file),hash);
b.retire(file); verifyEmpty(t,b.discover(file));
end
function testSourceAndJournalConflictsPreserveEvidence(t)
folder=tempname; mkdir(folder); cleanup=onCleanup(@() rmdir(folder,'s')); %#ok<NASGU>
file=fullfile(folder,'s.events.mat'); ce.io.writeMat(file,struct('event',1));
a=ce.curation.ViewerDraftJournal(folder); a.checkpoint(file,ce.pipeline.fileFingerprint(file),2);
b=ce.curation.ViewerDraftJournal(folder); c=b.discover(file);
ce.io.writeMat(file,struct('event',3)); candidates=b.discover(file);
verifyNotEmpty(t,candidates.error); verifyError(t,@() b.restore(c),'ce:curation:FileRevisionChanged');
verifyTrue(t,isfile(c.file));
end
function testIndependentViewersAndComponents(t)
folder=tempname; mkdir(folder); cleanup=onCleanup(@() rmdir(folder,'s')); %#ok<NASGU>
f=fullfile(folder,'session.mat'); g=fullfile(folder,'metrics.mat');
a=ce.curation.ViewerDraftJournal(folder); b=ce.curation.ViewerDraftJournal(folder);
a.checkpoint(f,'',struct('notes','a')); b.checkpoint(f,'',struct('notes','b'));
a.checkpoint(g,'',struct('UID',71)); a.retire(f);
c=ce.curation.ViewerDraftJournal(folder); verifyNumElements(t,c.discover(f),1); verifyNumElements(t,c.discover(g),1);
end

function testRejectedRecoveryIsNotRetired(t)
folder=tempname; mkdir(folder); cleanup=onCleanup(@() rmdir(folder,'s')); %#ok<NASGU>
file=fullfile(folder,'s.session.mat'); a=ce.curation.ViewerDraftJournal(folder);
a.checkpoint(file,'',struct('notes','retained'));
b=ce.curation.ViewerDraftJournal(folder); c=b.discover(file);
verifyError(t,@() b.restore(c,@(draft) error('test:InvalidDraft','Invalid candidate')),'test:InvalidDraft');
b.retire(); verifyTrue(t,isfile(c.file));
end
