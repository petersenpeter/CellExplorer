function tests=testSessionDialogCandidates
tests=functiontests(localfunctions);
end

function testAnimalRequiredFieldsDoNotProducePartialRecord(t)
schema=surgerySchema; original=struct('date','old','start','10:00','weight',25,'custom',struct('keep',42));
values=struct('date','changed','start','   ','weight','30');
verifyError(t,@() ce.data.animalMetadataCandidate(original,schema,values),'ce:data:AnimalMetadataRequired');
verifyEqual(t,original.date,'old'); verifyEqual(t,original.weight,25);
values.start='11:00'; candidate=ce.data.animalMetadataCandidate(original,schema,values);
verifyEqual(t,candidate.date,'changed'); verifyEqual(t,candidate.weight,30); verifyEqual(t,candidate.custom,original.custom);
end

function testAnimalNumbersAreLiteralsAndOptionalClears(t)
schema=surgerySchema; original=struct('weight',25);
for value={'NaN','Inf','1+1','error(''executed'')'}
    verifyError(t,@() ce.data.animalMetadataCandidate(original,schema,struct('weight',value{1})),'ce:data:InvalidNumericText');
end
verifyError(t,@() ce.data.animalMetadataCandidate(original,schema,struct('weight',nan)),'ce:data:AnimalMetadataNumber');
candidate=ce.data.animalMetadataCandidate(original,schema,struct('weight',''));
verifyEmpty(t,candidate.weight);
candidate=ce.data.animalMetadataCandidate(original,schema,struct('weight','[1; 2]'));
verifyEqual(t,candidate.weight,[1;2]);
end

function testRelatedMetadataRetainsLocalFieldsAndExcludesDatabaseId(t)
schema=struct('field_names',{{'probe','depth'}},'field_title',{{'Probe','Depth'}}, ...
    'field_required',[true false],'field_style',{{'popup','edit'}}, ...
    'field_relationship',{{'probes','text'}},'column_format',{{'char','numeric'}});
original=struct('id',123,'custom','keep','depth',1);
selected=struct('probe','test','supplier','Lab','id',999,'depth',20);
candidate=ce.data.animalMetadataCandidate(original,schema,struct('probe',selected,'depth','2'));
verifyEqual(t,candidate.id,123); verifyEqual(t,candidate.custom,'keep');
verifyEqual(t,candidate.supplier,'Lab'); verifyEqual(t,candidate.depth,2);
fresh=ce.data.animalMetadataCandidate(struct,schema,struct('probe',selected));
verifyFalse(t,isfield(fresh,'id'));
verifyError(t,@() ce.data.animalMetadataCandidate(original,schema,struct('probe',struct('probe',''))),'ce:data:AnimalMetadataRequired');
end

function testChannelAssignmentIdentityAndMultilineText(t)
original=struct('channels',1,'electrodeGroups',1,'notes','keep','custom',17);
values=struct; values.channels={'4 2';'1'}; values.electrodeGroups='2 1';
candidate=ce.data.channelAssignmentCandidate(original,values,4,2);
verifyEqual(t,candidate.channels,[4 2 1]); verifyEqual(t,candidate.electrodeGroups,[2 1]);
verifyEqual(t,candidate.notes,'keep'); verifyEqual(t,candidate.custom,17);
values.channels=char('4 2','1');
verifyEqual(t,ce.data.channelAssignmentCandidate(original,values,4,2),candidate);
end

function testBadLaterAssignmentDoesNotReturnPartialCandidate(t)
original=struct('channels',[1 2],'electrodeGroups',1);
for text={'0','3','1.5','1 1','[1 2;1 2]'}
    values=struct('channels','4 3','electrodeGroups',text{1});
    verifyError(t,@() ce.data.channelAssignmentCandidate(original,values,4,2),'ce:data:ChannelAssignment');
end
verifyEqual(t,original.channels,[1 2]);
verifyError(t,@() ce.data.channelAssignmentCandidate(original,struct('channels','NaN'),4,2),'ce:data:InvalidNumericText');
verifyError(t,@() ce.data.channelAssignmentCandidate(original,struct('channels','5'),4,2),'ce:data:ChannelAssignment');
end

function testEmptyAssignmentsClearOnlySuppliedFields(t)
original=struct('channels',[3 1],'electrodeGroups',2,'notes','keep');
candidate=ce.data.channelAssignmentCandidate(original,struct('channels',''),4,2);
verifyEmpty(t,candidate.channels); verifyEqual(t,candidate.electrodeGroups,2);
candidate=ce.data.channelAssignmentCandidate(candidate,struct('electrodeGroups','[]'),4,2);
verifyEmpty(t,candidate.electrodeGroups); verifyEqual(t,candidate.notes,'keep');
end

function schema=surgerySchema
schema=struct('field_names',{{'date','start','weight'}},'field_title',{{'Date','Start','Weight'}}, ...
    'field_required',[true true false],'field_style',{{'edit','edit','edit'}}, ...
    'field_relationship',{{'text','text','text'}},'column_format',{{'char','char','numeric'}});
end
