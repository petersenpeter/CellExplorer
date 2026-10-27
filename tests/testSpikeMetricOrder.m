function tests=testSpikeMetricOrder
tests=functiontests(localfunctions);
end
function testReorderedNonconsecutiveIdentity(t)
s=struct('UID',[71 13 90],'cluID',[9 0 52],'times',{{[1 2],3,4}},'numcells',3);
m=struct('UID',[90 71 13],'cluID',[52 9 0],'general',struct('cellCount',3));
[a,b]=ce.data.spikeMetricOrder(s,m);
verifyEqual(t,a,[3 1 2]); verifyEqual(t,b,[2 3 1]);
verifyEqual(t,m.UID(b),s.UID); verifyEqual(t,s.cluID(a),m.cluID);
end
function testAmbiguousIdentitiesRejected(t)
s=struct('UID',[1 2],'cluID',[9 10],'times',{{1,2}},'numcells',2);
m=struct('UID',[1 2],'cluID',[10 9],'general',struct('cellCount',2));
verifyError(t,@() ce.data.spikeMetricOrder(s,m),'ce:pipeline:CellImportIdentity');
m.cluID=[9 10]; m.UID=[1 1];
verifyError(t,@() ce.data.spikeMetricOrder(s,m),'ce:pipeline:CellImportIdentity');
m.UID=[1 3]; verifyError(t,@() ce.data.spikeMetricOrder(s,m),'ce:pipeline:CellImportIdentity');
m=rmfield(m,'UID'); verifyError(t,@() ce.data.spikeMetricOrder(s,m),'ce:data:SpikeMetricIdentity');
end
function testClusterNumbersMayRepeatAcrossShanks(t)
s=struct('UID',[10 20],'cluID',[2 2],'shankID',[1 2],'times',{{1,2}},'numcells',2);
m=struct('UID',[20 10],'cluID',[2 2],'shankID',[2 1],'general',struct('cellCount',2));
[a,b]=ce.data.spikeMetricOrder(s,m); verifyEqual(t,a,[2 1]); verifyEqual(t,b,[2 1]);
m.shankID=[1 2]; verifyError(t,@() ce.data.spikeMetricOrder(s,m),'ce:pipeline:CellImportIdentity');
m=rmfield(m,'shankID'); verifyError(t,@() ce.data.spikeMetricOrder(s,m),'ce:pipeline:CellImportIdentity');
end
function testSortingRevisionIsCheckedWhenDeclared(t)
s=struct('UID',[1 2],'cluID',[0 2],'sr',20000,'times',{{1,2}},'numcells',2);
m=struct('UID',[1 2],'cluID',[0 2],'general',struct('cellCount',2,'sortingRevision',repmat('a',1,64)));
verifyError(t,@() ce.data.spikeMetricOrder(s,m),'ce:data:SpikeMetricRevision');
s.processinginfo=struct('sortingRevision',repmat('a',1,64),'sortingIdentityHash',ce.pipeline.spikeIdentityHash(s));
[a,~]=ce.data.spikeMetricOrder(s,m); verifyEqual(t,a,[1 2]);
s.times{1}=3; verifyError(t,@() ce.data.spikeMetricOrder(s,m),'ce:pipeline:InvalidSortingRevision');
end
