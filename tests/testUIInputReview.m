function tests=testUIInputReview
tests=functiontests(localfunctions);
end
function testScalarInputsRejectFractionalIndicesAndNonfiniteValues(t)
for text={'1.5','0','NaN','Inf','1 2','[]','1+1','1e100'}
    verifyTrue(t,fails(@() ce.data.parseScalarInput(text{1},'Index',1,10,true)));
end
verifyEqual(t,ce.data.parseScalarInput('2','Index',1,10,true),2);
verifyEqual(t,ce.data.parseScalarInput('0.25','Window',realmin,inf,false),.25);
end
function testFiltersHandleOrChainsAndPreserveLegacyGrouping(t)
m=metrics;
verifyEqual(t,ce.data.filterCellMetrics(m,'alpha OR beta OR gamma'),1:3);
verifyEqual(t,ce.data.filterCellMetrics(m,'alpha OR beta & .rate > 1'),2);
verifyEqual(t,ce.data.filterCellMetrics(m,'1:3'),1:3);
verifyEqual(t,ce.data.filterCellMetrics(m,'.rate > 1'),[2 3]);
verifyEmpty(t,ce.data.filterCellMetrics(m,'no matching text'));
verifyEqual(t,ce.data.filterCellMetrics(m,'.brainRegion CA1',{},@(name) {name,'CA1a'}),[1 2]);
end
function testMalformedFiltersCannotEvaluateOrIndexUnexpectedData(t)
m=metrics; m.custom={struct('x',1),struct('x',2),struct('x',3)}; m.matrix=ones(3,2);
for text={'1.5','4','1;2;4','alpha OR ','.rate > abc','.rate > 1:2','.matrix > 0','.missing > 0','.brainRegion'}
    verifyTrue(t,fails(@() ce.data.filterCellMetrics(m,text{1})),text{1});
end
verifyEmpty(t,ce.data.filterCellMetrics(m,'error(''not evaluated'')'));
[ids,cache]=ce.data.filterCellMetrics(m,'beta'); verifyEqual(t,ids,2);
verifyEqual(t,ce.data.filterCellMetrics(m,'gamma',cache),3);
end
function testTemplateMergesDraftAndProtectsIdentity(t)
draft=struct('general',struct('name','recording','basePath','/recording','notes','draft','duration',2), ...
    'animal',struct('name','mouse','custom',[1 nan]),'custom',struct('field',42));
template=struct('general',struct('name','other','basePath','/other','notes','import','location','lab','duration',99), ...
    'animal',struct('name','new mouse'),'custom',struct('added',7));
candidate=ce.data.mergeSessionTemplate(draft,template);
verifyEqual(t,candidate.general.name,draft.general.name); verifyEqual(t,candidate.general.basePath,draft.general.basePath);
verifyEqual(t,candidate.general.duration,2); verifyEqual(t,candidate.general.notes,'import');
verifyEqual(t,candidate.animal.custom,[1 nan]); verifyEqual(t,candidate.custom,struct('field',42,'added',7));
verifyError(t,@() ce.data.mergeSessionTemplate(draft,struct('general',[])),'ce:data:InvalidTemplate');
end
function testIndexListsAndCoordinateImportsRetainPhysicalIdentity(t)
verifyEqual(t,ce.data.parseIndexList('3 1:3',4),[3 1 2]);
verifyEmpty(t,ce.data.parseIndexList('[]',4));
for text={'1.5','0','5','1;error(''unexpected'')'}
    verifyTrue(t,fails(@() ce.data.parseIndexList(text{1},4)));
end
folder=tempname; mkdir(folder); cleanup=onCleanup(@() rmdir(folder,'s')); %#ok<NASGU>
file=fullfile(folder,'map.mat'); chanMap=[4;1]; xcoords=[40;10]; ycoords=[4;1]; save(file,'chanMap','xcoords','ycoords');
draft=struct('extracellular',struct('nChannels',4)); result=ce.io.importSessionCoordinates(draft,file,true);
verifyEqual(t,result.extracellular.chanCoords.x,[10;nan;nan;40]);
verifyFalse(t,isfield(draft.extracellular,'chanCoords'));
chanMap=[1;1]; save(file,'chanMap','xcoords','ycoords');
verifyError(t,@() ce.io.importSessionCoordinates(draft,file,true),'ce:data:InvalidChannelMap');
end
function testDiffUsesAllValuesAndDistinguishesEmptyFromAbsent(t)
a=struct('array',1:100,'nested',struct('x',nan),'epochs',{{struct('name','one')}});
b=a; b.array(100)=0; b.nested.y=[]; b.epochs{1}.name='two';
changes=ce.data.sessionChanges(a,b);
verifyEqual(t,changes(:,1),{'array';'nested.y';'epochs{1}.name'});
verifyEqual(t,changes{2,2},'<absent>'); verifyNotEqual(t,changes{2,2},changes{2,3});
verifyEmpty(t,ce.data.sessionChanges(a,a));
end
function testEpochFileDurationsRespectPrecisionAndRejectPartialImport(t)
folder=tempname; mkdir(folder); cleanup=onCleanup(@() rmdir(folder,'s')); %#ok<NASGU>
s=struct('general',struct('basePath',folder),'extracellular',struct('nChannels',2,'sr',100,'precision','int32'), ...
    'epochs',{{struct('name','one','startTime',9,'stopTime',10),struct('name','two','startTime',10,'stopTime',11)}});
for name={'one','two'}
    mkdir(fullfile(folder,name{1})); file=fullfile(folder,name{1},'amplifier.dat');
    fid=fopen(file,'w'); fwrite(fid,zeros(2,100),'int32'); fclose(fid);
end
c=ce.io.importEpochFileTimes(s,true); verifyEqual(t,c.epochs{1}.stopTime,1); verifyEqual(t,c.epochs{2}.startTime,1); verifyEqual(t,c.epochs{2}.stopTime,2);
verifyEqual(t,s.epochs{1}.startTime,9);
delete(file); verifyError(t,@() ce.io.importEpochFileTimes(s,true),'ce:io:MissingEpochFile');
fid=fopen(file,'w'); fwrite(fid,1,'int8'); fclose(fid);
verifyError(t,@() ce.io.importEpochFileTimes(s,true),'ce:io:InvalidEpochFile');
end
function m=metrics
m=struct('general',struct('cellCount',3),'rate',[1;2;3],'labels',{{'alpha','beta','gamma'}},'brainRegion',{{'CA1','CA1a','CA3'}});
end
function yes=fails(action)
yes=false; try, action(); catch, yes=true; end
end
