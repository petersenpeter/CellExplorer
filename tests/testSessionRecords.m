function tests=testSessionRecords
tests=functiontests(localfunctions);
end
function testEpochIntervalsRejectLateInvalidField(t)
original=struct('name','old','startTime',1,'stopTime',2,'custom',42);
values=struct('name','changed','startTime','3','stopTime','2');
verifyError(t,@() ce.data.sessionRecordCandidate('epoch',original,values),'ce:data:SessionRecordInterval');
verifyEqual(t,original.name,'old');
values.stopTime='4'; candidate=ce.data.sessionRecordCandidate('epoch',original,values);
verifyEqual(t,[candidate.startTime candidate.stopTime],[3 4]); verifyEqual(t,candidate.custom,42);
verifyError(t,@() ce.data.sessionRecordCandidate('epoch',original,struct('name','  ')),'ce:data:SessionRecordRequired');
end
function testOptionalEpochTimesAndTextCanClear(t)
original=struct('name','epoch','startTime',1,'stopTime',2,'notes','old','custom',17);
candidate=ce.data.sessionRecordCandidate('epoch',original,struct('startTime','','stopTime','[]','notes',''));
verifyEmpty(t,candidate.startTime); verifyEmpty(t,candidate.stopTime); verifyEmpty(t,candidate.notes);
verifyEqual(t,candidate.name,'epoch'); verifyEqual(t,candidate.custom,17);
end
function testTrackingEpochIdentityAndRate(t)
context=struct('nEpochs',2); original=struct('filenames','track.csv','epoch',2,'framerate',30);
for value={0,1.5,[1 2],nan}
    verifyError(t,@() ce.data.sessionRecordCandidate('tracking',original,struct('epoch',value{1}),context),'ce:data:SessionRecordNumber');
end
verifyError(t,@() ce.data.sessionRecordCandidate('tracking',original,struct('epoch',3),context),'ce:data:SessionRecordEpoch');
verifyError(t,@() ce.data.sessionRecordCandidate('tracking',original,struct('framerate','0'),context),'ce:data:SessionRecordNumber');
candidate=ce.data.sessionRecordCandidate('tracking',original,struct('epoch',[],'framerate',''),struct('nEpochs',0));
verifyEmpty(t,candidate.epoch); verifyEmpty(t,candidate.framerate);
end
function testSortingPhysicalChannelsAndFlags(t)
context=struct('nChannels',8); values=struct('method','KiloSort','format','Phy','channels','8 3:4', ...
    'relativePath','sorting/phy2','cellMetrics',true,'manuallyCurated',0);
candidate=ce.data.sessionRecordCandidate('sorting',struct('custom',42),values,context);
verifyEqual(t,candidate.channels,[8 3 4]); verifyEqual(t,candidate.relativePath,'sorting/phy2'); verifyEqual(t,candidate.custom,42);
verifyError(t,@() ce.data.sessionRecordCandidate('sorting',candidate,struct('channels','9'),context),'ce:data:ChannelAssignment');
verifyError(t,@() ce.data.sessionRecordCandidate('sorting',candidate,struct('cellMetrics',2),context),'ce:data:SessionRecordBoolean');
end
function testTimeSeriesNumericContracts(t)
original=struct('fileName','data.bin','sr',2000,'custom',33);
for values={struct('sr',0),struct('sr',[1 2]),struct('nChannels',1.5),struct('nSamples',-1),struct('leastSignificantBit',inf)}
    verifyError(t,@() ce.data.sessionRecordCandidate('timeSeries',original,values{1}),'ce:data:SessionRecordNumber');
end
values=struct('nChannels','4','nSamples','0','sr','1000','leastSignificantBit','0','precision','int32');
candidate=ce.data.sessionRecordCandidate('timeSeries',original,values);
verifyEqual(t,candidate.nChannels,4); verifyEqual(t,candidate.nSamples,0);
verifyEqual(t,candidate.leastSignificantBit,0); verifyEqual(t,candidate.fileName,'data.bin'); verifyEqual(t,candidate.custom,33);
end
function testNumericExpressionsAreNotEvaluated(t)
for kind={'epoch','tracking','timeSeries'}
    fields=struct('epoch','startTime','tracking','framerate','timeSeries','sr');
    verifyError(t,@() ce.data.sessionRecordCandidate(kind{1},struct,struct(fields.(kind{1}),'1+1')),'ce:data:InvalidNumericText');
end
end
function testEveryOptionalStreamFieldCanClear(t)
original=struct('fileName','old.dat','sr',1000,'nSamples',20,'nChannels',2,'leastSignificantBit',.195,'equipment','old');
values=struct('fileName','','sr','','nSamples','','nChannels','','leastSignificantBit','','equipment','');
candidate=ce.data.sessionRecordCandidate('timeSeries',original,values);
for field=fieldnames(values)', verifyEmpty(t,candidate.(field{1})); end
end
