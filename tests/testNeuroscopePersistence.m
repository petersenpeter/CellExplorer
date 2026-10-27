function tests=testNeuroscopePersistence
tests=functiontests(localfunctions);
end
function setup(t)
t.TestData.folder=tempname; mkdir(t.TestData.folder);
end
function teardown(t)
rmdir(t.TestData.folder,'s');
end
function testEventSnapshotPreservesCompanionsAndBackup(t)
file=fullfile(t.TestData.folder,'recording.ripple.events.mat');
ripple=struct('timestamps',[1 2],'flagged',[]); extra=[1 nan 3];
ce.io.writeMat(file,struct('ripple',ripple,'extra',extra)); before=ce.pipeline.fileFingerprint(file);
ripple.flagged=1; result=ce.curation.saveEventSnapshot(ripple,file,'ripple',before);
stored=load(file); verifyEqual(t,stored.ripple,ripple); verifyEqual(t,stored.extra,extra);
verifyEqual(t,ce.pipeline.fileFingerprint(result.backup),before);
verifyEqual(t,ce.pipeline.fileFingerprint(file),result.hash);
verifyError(t,@() ce.curation.saveEventSnapshot(ripple,file,'ripple',before),'ce:curation:FileRevisionChanged');
verifyEqual(t,ce.pipeline.fileFingerprint(file),result.hash);
end
function testFailedEventBackupPreservesFile(t)
file=fullfile(t.TestData.folder,'recording.ripple.events.mat'); ripple=struct('peaks',1);
ce.io.writeMat(file,struct('ripple',ripple)); before=ce.pipeline.fileFingerprint(file);
fid=fopen(fullfile(t.TestData.folder,'revisions_events'),'w'); fclose(fid);
ripple.flagged=1;
verifyError(t,@() ce.curation.saveEventSnapshot(ripple,file,'ripple',before),'ce:curation:BackupFailed');
verifyEqual(t,ce.pipeline.fileFingerprint(file),before);
end
function testMissingEventVariableIsRejected(t)
file=fullfile(t.TestData.folder,'events.mat'); ce.io.writeMat(file,struct('other',1));
before=ce.pipeline.fileFingerprint(file);
verifyError(t,@() ce.curation.saveEventSnapshot(struct('peaks',1),file,'ripple',before),'ce:curation:InvalidEvents');
verifyEqual(t,ce.pipeline.fileFingerprint(file),before);
end
function testDirtyStateIgnoresNavigationButIncludesScientificEdits(t)
saved=struct('session',struct('general',struct('notes','A')), ...
    'events',struct('ripple',struct('peaks',1)), 'cell_metrics',struct('UID',[1 2],'labels',{{'',''}}));
data=saved; data.session.neuroScope2=struct('t0',20); data.events.ripple.flagged=[];
changes=ce.curation.neuroscopeDraftChanges(data,saved);
verifyFalse(t,changes.session); verifyFalse(t,changes.metrics); verifyEmpty(t,changes.events);
data.session.general.notes='B'; data.events.ripple.flagged=1; data.cell_metrics.labels{2}='edited';
changes=ce.curation.neuroscopeDraftChanges(data,saved);
verifyTrue(t,changes.session); verifyTrue(t,changes.metrics); verifyEqual(t,changes.events,{'ripple'});
saved.session=data.session; % A partial save clears only its own dirty state.
changes=ce.curation.neuroscopeDraftChanges(data,saved);
verifyFalse(t,changes.session); verifyTrue(t,changes.metrics); verifyEqual(t,changes.events,{'ripple'});
end
