function tests=testRemainingSessionRecords
tests=functiontests(localfunctions);
end
function testInputUsesStreamBoundsAndClears(t)
s=struct('extracellular',struct('nChannels',4),'timeSeries',struct('adc',struct('nChannels',8)));
o=struct('channels',1,'inputType','adc','equipment','old','description','old','custom',19);
v=struct('channels','8 3','equipment','','description',''); c=ce.data.inputRecordCandidate(o,v,s);
verifyEqual(t,c.channels,[8 3]); verifyEmpty(t,c.equipment); verifyEqual(t,c.custom,19);
verifyError(t,@() ce.data.inputRecordCandidate(c,struct('inputType','dat'),s),'ce:data:ChannelAssignment');
verifyError(t,@() ce.data.inputRecordCandidate(o,struct('channels','1 1'),s),'ce:data:ChannelAssignment');
end
function testExplicitTagTypes(t)
verifyEqual(t,ce.data.analysisTagValue('1e-3','Numeric'),.001);
verifyEqual(t,ce.data.analysisTagValue('001','Text'),'001');
verifyEmpty(t,ce.data.analysisTagValue('','Numeric'));
verifyEmpty(t,ce.data.analysisTagValue('','Text'));
verifyError(t,@() ce.data.analysisTagValue('1+1','Numeric'),'ce:data:InvalidNumericText');
end
function testGroupsPreserveLabelsAndRejectInvalidChannels(t)
o=struct('channels',{{[1 3],[2 4]}},'label',{{'left','right'}},'custom',42);
c=ce.data.channelGroupCandidate(o,2,'4 2','',4);
verifyEqual(t,c.channels{2},[4 2]); verifyEmpty(t,c.label{2}); verifyEqual(t,c.custom,42);
verifyEqual(t,c.label{1},'left');
verifyError(t,@() ce.data.channelGroupCandidate(o,1,'','x',4),'ce:data:EmptyChannelGroup');
verifyError(t,@() ce.data.channelGroupCandidate(o,1,'5','x',4),'ce:data:ChannelAssignment');
end
