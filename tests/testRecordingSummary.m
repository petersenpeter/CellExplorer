function tests=testRecordingSummary
tests=functiontests(localfunctions);
end
function setup(t)
t.TestData.path=path; addpath(fileparts(fileparts(mfilename('fullpath'))));
t.TestData.folder=tempname; mkdir(t.TestData.folder);
end
function teardown(t)
if isfield(t.TestData,'figure') && isgraphics(t.TestData.figure), delete(t.TestData.figure); end
rmdir(t.TestData.folder,'s'); path(t.TestData.path);
end
function testExactRmsPeakAndWeightedPyramid(t)
values=int16(reshape(mod(1:15003,51)-25,3,[])); id=source(t,values,'int16',100,.2);
builder=ce.processing.RecordingSummaryBuilder(id); cleanup=onCleanup(@() delete(builder)); %#ok<NASGU>
while ~builder.Done, builder.step(); end
result=builder.Result; verifyGreaterThan(t,numel(result.levels),1);
for level=result.levels
    s=level{1}; verifyEqual(t,sum(s.count),numel(values));
    for bin=[1 ceil(numel(s.rms)/2) numel(s.rms)]
        first=round(s.edges(bin)*id.sr)+1; last=round(s.edges(bin+1)*id.sr);
        expected=double(values(:,first:last))*.2;
        verifyEqual(t,s.rms(bin),sqrt(mean(expected(:).^2)),'AbsTol',1e-12);
        verifyEqual(t,s.peak(bin),max(abs(expected(:))),'AbsTol',1e-12);
    end
end
verifyEqual(t,builder.FramesRead,size(values,2)); verifyEqual(t,result.invalidCount,0);
end
function testBoundedReadsAndOwnedReader(t)
values=int32(reshape(1:1200000,4,[])); id=source(t,values,'int32',2000,1);
hash=ce.pipeline.fileFingerprint(id.file); other=fopen(id.file,'r'); cleanup=onCleanup(@() fclose(other)); %#ok<NASGU>
fseek(other,17,'bof');
builder=ce.processing.RecordingSummaryBuilder(id); cleanupBuilder=onCleanup(@() delete(builder)); %#ok<NASGU>
builder.step(); verifyFalse(t,builder.Done); verifyGreaterThan(t,builder.Progress,0);
builder.step(); verifyTrue(t,builder.Done); verifyLessThanOrEqual(t,builder.MaxReadValues,2^20);
verifyEqual(t,ftell(other),17); verifyEqual(t,ce.pipeline.fileFingerprint(id.file),hash);
end
function testCacheReuseInvalidationAndCorruptionPreservesFile(t)
id=source(t,int16([1 2 3;4 5 6]),'int16',10,1); builder=ce.processing.RecordingSummaryBuilder(id);
cleanup=onCleanup(@() delete(builder)); %#ok<NASGU>
builder.step(); directory=fullfile(t.TestData.folder,'cache');
[~,file]=ce.io.recordingSummaryCache(directory,id,builder.Result);
before=ce.pipeline.fileFingerprint(file); loaded=ce.io.recordingSummaryCache(directory,id);
verifyEqual(t,loaded,builder.Result); verifyEqual(t,ce.pipeline.fileFingerprint(file),before);
different=id; different.gain=2; verifyEmpty(t,ce.io.recordingSummaryCache(directory,different));
stored=load(file); stored.summary.levels{1}.rms(1)=999; ce.io.writeMat(file,stored);
before=ce.pipeline.fileFingerprint(file);
verifyError(t,@() ce.io.recordingSummaryCache(directory,id),'ce:overview:InvalidCache');
verifyEqual(t,ce.pipeline.fileFingerprint(file),before);
end
function testCancellationAndChangedSourceDoNotPublish(t)
id=source(t,zeros(4,300000,'int16'),'int16',1000,1);
builder=ce.processing.RecordingSummaryBuilder(id); builder.step(); builder.cancel(); builder.step();
verifyTrue(t,builder.Cancelled); verifyFalse(t,builder.Done); verifyEmpty(t,builder.Result); delete(builder);
builder=ce.processing.RecordingSummaryBuilder(id); cleanup=onCleanup(@() delete(builder)); %#ok<NASGU>
fid=fopen(id.file,'a'); fwrite(fid,int16(ones(4,1)),'int16'); fclose(fid);
verifyError(t,@() builder.step(),'ce:overview:SourceChanged'); verifyTrue(t,builder.Cancelled); verifyEmpty(t,builder.Result);
new=ce.io.recordingSummaryIdentity(id.file,id.channels,id.precision,id.sr,id.gain);
verifyNotEqual(t,new,id);
end
function testInvalidSourceAndNonfiniteBins(t)
id=source(t,[NaN 0 2;Inf 0 -4],'double',2,1);
builder=ce.processing.RecordingSummaryBuilder(id); builder.step(); result=builder.Result; delete(builder);
verifyTrue(t,isnan(result.levels{1}.rms(1))); verifyTrue(t,isnan(result.levels{1}.peak(1)));
verifyEqual(t,result.levels{1}.rms(2),0); verifyEqual(t,result.invalidCount,2);
fid=fopen(id.file,'a'); fwrite(fid,1,'uint8'); fclose(fid);
verifyError(t,@() ce.io.recordingSummaryIdentity(id.file,2,'double',2,1),'ce:overview:InvalidSource');
end
function testCacheSaveFailureRetainsPreviousBytes(t)
id=source(t,int16([1 2 3]),'int16',10,1); builder=ce.processing.RecordingSummaryBuilder(id); builder.step();
result=builder.Result; delete(builder); directory=fullfile(t.TestData.folder,'cache');
[~,file]=ce.io.recordingSummaryCache(directory,id,result); before=ce.pipeline.fileFingerprint(file);
fid=fopen(id.file,'a'); fwrite(fid,int16(4),'int16'); fclose(fid);
verifyError(t,@() ce.io.recordingSummaryCache(directory,id,result),'ce:overview:SourceChanged');
verifyError(t,@() ce.io.recordingSummaryCache(directory,id),'ce:overview:SourceChanged');
verifyEqual(t,ce.pipeline.fileFingerprint(file),before);
end
function testSpikeRateIncludesAllUnitsAndExcludesInvalidTimes(t)
activity=ce.processing.spikeActivitySummary({[0 .5 1 NaN -1 2],[.5]},1);
verifyEqual(t,sum(activity.rate.*diff(activity.edges)),4,'AbsTol',1e-12);
verifyEqual(t,activity.excluded,3); verifyEqual(t,activity.units,2);
verifyEqual(t,activity.rate(end)*diff(activity.edges(end-1:end)),1);
end
function testSummaryGraphicsReuseAndRecovery(t)
t.TestData.figure=figure('Visible','off'); ax=axes('Parent',t.TestData.figure); selected=[];
view=ce.ui.neuroscope.RecordingOverview(ax,@jump); view.setWindow(0,.1,1);
activity=ce.processing.spikeActivitySummary({[.1 .2 .5]},1);
rows=ce.ui.neuroscope.summarySeries([],'Raw',activity); view.setSeries(rows);
verifyEqual(t,view.PreferredHeight,91); handles=view.SeriesGraphics;
for k=1:10, view.setWindow(k/20,.1,1); end
verifyEqual(t,view.SeriesGraphics,handles); verifyEqual(t,numel(ax.Children),5);
view.jumpTime(.7); verifyEqual(t,selected,.7);
delete(handles(1)); view.setWindow(0,.1,1); verifyEqual(t,numel(ax.Children),5);
lanes=ce.ui.neuroscope.overviewLanes(struct,struct('Rest',[.2 .4])); view.setLanes(lanes);
verifyEqual(t,view.PreferredHeight,117); verifyLessThan(t,max(view.LaneGraphics.YData(:)),-1);
view.jumpLane(1,.3); verifyEqual(t,selected,.2);
view.setSeries(rows([])); verifyEqual(t,view.PreferredHeight,91); verifyEqual(t,numel(ax.Children),4);
verifyGreaterThan(t,min(view.LaneGraphics.YData(:)),-1);
view.setLanes(lanes([])); verifyEqual(t,view.PreferredHeight,65); verifyEqual(t,numel(ax.Children),3);
    function jump(time), selected=time; end
end
function testOwnerDeletionCancelsJobAndClosesReader(t)
id=source(t,zeros(2,600000,'int16'),'int16',1000,1);
t.TestData.figure=figure('Visible','off'); before=fopen('all'); timers=timerfindall;
job=ce.ui.neuroscope.SummaryJob(t.TestData.figure,id,@(~) [],@(~) [],@(~) []);
job.start(); delete(t.TestData.figure);
verifyFalse(t,isvalid(job)); verifyEqual(t,fopen('all'),before); verifyEqual(t,timerfindall,timers);
end
function id=source(t,values,precision,sr,gain)
file=fullfile(t.TestData.folder,'signal.dat'); fid=fopen(file,'w'); fwrite(fid,values,precision); fclose(fid);
id=ce.io.recordingSummaryIdentity(file,size(values,1),precision,sr,gain);
end
