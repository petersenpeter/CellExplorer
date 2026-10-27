function tests=testSessionRecordReindex
tests=functiontests(localfunctions);
end
function testEpochReferencesFollowIdentity(t)
s=struct('epochs',{{struct('name','A'),struct('name','B'),struct('name','C')}}, ...
    'behavioralTracking',{{struct('epoch',2,'custom',42),struct('epoch',3)}});
c=ce.data.reindexSessionRecords(s,'epochs',[3 1 2]);
verifyEqual(t,c.behavioralTracking{1}.epoch,3); verifyEqual(t,c.behavioralTracking{2}.epoch,1);
c=ce.data.reindexSessionRecords(s,'epochs',[3 1]);
verifyEmpty(t,c.behavioralTracking{1}.epoch); verifyEqual(t,c.behavioralTracking{1}.custom,42);
verifyEqual(t,c.behavioralTracking{2}.epoch,1);
end
function testGroupsCarryLabelsAndRemapAssignments(t)
s=struct('extracellular',struct('nElectrodeGroups',3, ...
    'electrodeGroups',struct('channels',{{[1 3],2,4}},'label',{{'A','B','C'}},'custom',42)), ...
    'channelTags',struct('Theta',struct('channels',3,'electrodeGroups',[3 2])), ...
    'brainRegions',struct('CA1',struct('electrodeGroups',1)));
c=ce.data.reindexSessionRecords(s,'electrodeGroups',[3 1]);
verifyEqual(t,c.extracellular.electrodeGroups.channels,{4,[1 3]});
verifyEqual(t,c.extracellular.electrodeGroups.label,{'C','A'});
verifyEqual(t,c.extracellular.nElectrodeGroups,2); verifyEqual(t,c.channelTags.Theta.electrodeGroups,1);
verifyEqual(t,c.channelTags.Theta.channels,3); verifyEqual(t,c.brainRegions.CA1.electrodeGroups,2);
end
function testInvalidReferencesDoNotChangeSession(t)
s=struct('epochs',{{struct('name','A')}},'behavioralTracking',{{struct('epoch',2)}});
verifyError(t,@() ce.data.reindexSessionRecords(s,'epochs',1),'ce:data:RecordReference');
verifyError(t,@() ce.data.reindexSessionRecords(s,'epochs',[1 1]),'ce:data:RecordOrder');
verifyEqual(t,s.behavioralTracking{1}.epoch,2);
end
