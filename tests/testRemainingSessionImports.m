function tests=testRemainingSessionImports
tests=functiontests(localfunctions);
end
function testMergeNamesPreserveAnnotationsAndTrackingIdentity(t)
f=[tempname,'.mat']; cleanup=onCleanup(@() delete(f)); %#ok<NASGU>
s=struct('epochs',{{struct('name','B','startTime',2,'stopTime',3,'notes','keep'), ...
    struct('name','A','startTime',0,'stopTime',1)}},'behavioralTracking',{{struct('epoch',1)}});
points=struct('foldernames',{{'A','B','C'}},'timestamps',[0 2;2 4;4 6]);
ce.io.writeMat(f,struct('MergePoints',points)); c=ce.io.importMergePointEpochs(s,f);
verifyEqual(t,c.epochs{1}.name,'B'); verifyEqual(t,c.epochs{1}.notes,'keep');
verifyEqual(t,c.epochs{1}.stopTime,4); verifyEqual(t,c.behavioralTracking{1}.epoch,1);
verifyEqual(t,c.epochs{3}.name,'C');
points.timestamps(3,:)=[6 4]; ce.io.writeMat(f,struct('MergePoints',points));
verifyError(t,@() ce.io.importMergePointEpochs(s,f),'ce:data:SessionRecordInterval');
verifyNumElements(t,s.epochs,2);
end
function testCoordinateGeneratorRequiresPhysicalCoverage(t)
s=struct('animal',struct,'extracellular',struct('nChannels',4,'nElectrodeGroups',2, ...
    'electrodeGroups',struct('channels',{{[1 3],[2 4]}})));
c=ce.data.generatedSessionCoordinates(s,false);
verifyNumElements(t,c.extracellular.chanCoords.x,4);
s.extracellular.electrodeGroups.channels={[1 2],[2 4]};
verifyError(t,@() ce.data.generatedSessionCoordinates(s,false),'ce:data:CoordinateChannels');
end
function testCommonCoordinatesDoNotSaveOrPlot(t)
s=struct('general',struct('name','synthetic','basePath',tempdir), ...
    'extracellular',struct('nChannels',2,'chanCoords',struct('x',[0;20],'y',[0;20])), ...
    'animal',struct('probeImplants',{{struct('nChannels',2,'ap',1,'ml',1,'depth',2,'rotation',0,'ap_angle',0,'ml_angle',0)}}));
before=findall(0,'Type','figure'); destination=fullfile(tempdir,'synthetic.ccf.channelInfo.mat');
existed=isfile(destination); c=ce.data.generatedSessionCoordinates(s,true);
verifyNumElements(t,c.extracellular.ccf.x,2); verifyEqual(t,findall(0,'Type','figure'),before);
verifyEqual(t,isfile(destination),existed);
end
