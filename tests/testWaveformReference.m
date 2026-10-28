function tests = testWaveformReference
tests = functiontests(localfunctions);
end

function setup(t)
root = fileparts(fileparts(mfilename('fullpath')));
t.TestData.path = path; t.TestData.rng = rng;
folder = tempname; mkdir(folder); t.TestData.folder = folder;
for name = {'waveformExtractionReference','waveformNoiseReference'}
    copyfile(fullfile(root,'tests','fixtures','waveforms',[name{1},'.m.txt']), ...
        fullfile(folder,[name{1},'.m']));
end
addpath(folder);
s.general = struct('name','synthetic','basePath',folder);
s.animal.name = 'synthetic';
s.extracellular = struct('sr',20000,'nChannels',8,'precision','int16', ...
    'leastSignificantBit',.195,'nElectrodeGroups',2,'nSpikeGroups',2, ...
    'electrodeGroups',struct('channels',{{[1 3 5 7],[2 4 6 8]}}), ...
    'spikeGroups',struct('channels',{{[1 3 7],[2 4 6 8]}}));
s.channelTags.Bad.channels = [1 8]; s.analysisTags = struct();
spikes = struct('times',{{[0;.001;(.03:.035:.94)';.9999], ...
    [.13;.27;.51],(.04:.047:.95)'}},'UID',[41 7 88],'cluID',[9 2 9], ...
    'shankID',[1 2 1],'notes',{{'first','second','third'}});
data = repmat(3*sin((1:20000)*.023),8,1);
window = -40:39;
wave = -800*exp(-(window/3).^2)+300*exp(-((window-9)/5).^2);
peaks = [3 6 7];
for row=1:3
    amplitude = exp(-abs((1:8)'-peaks(row))/2);
    for time=spikes.times{row}'
        samples=round(time*20000)+window;
        if min(samples)>0 && max(samples)<=size(data,2)
            data(:,samples)=data(:,samples)+amplitude*wave;
        end
    end
end
fid=fopen(fullfile(folder,'synthetic.dat'),'w'); fwrite(fid,int16(data),'int16'); fclose(fid);
t.TestData.session=s; t.TestData.spikes=spikes;
end

function teardown(t)
path(t.TestData.path); rng(t.TestData.rng);
rmdir(t.TestData.folder,'s');
end

function testFrozenFixturesHaveRecordedHashes(t)
root=fileparts(fileparts(mfilename('fullpath')));
folder=fullfile(root,'tests','fixtures','waveforms');
manifest=jsondecode(fileread(fullfile(folder,'reference-manifest.json')));
for item=manifest.sources'
    verifyEqual(t,ce.pipeline.fileFingerprint(fullfile(folder,item.fixture)),item.fixtureSha256);
end
end

function testTimesSamplingAndAllWaveformsMatchExactly(t)
actual=compare(t,t.TestData.spikes,'nPull',5,'keepWaveforms_raw',true,'keepWaveforms_filt',true);
verifyEqual(t,actual.UID,[41 7 88]); verifyEqual(t,actual.cluID,[9 2 9]);
verifyEqual(t,actual.maxWaveformCh,actual.maxWaveformCh1-1);
verifyFalse(t,any(ismember(actual.maxWaveformCh1,[1 5 8])));
verifyEqual(t,actual.channels_all{1},1:8);
verifySize(t,actual.waveforms.raw{1},[8 32 5]);
verifyNumElements(t,actual.waveforms.times{2},3);
verifyTrue(t,all(actual.waveforms.times{1}>.004/1.8));
end

function testSampleTimestampsTakePrecedenceAndSubsetOrderIsPositional(t)
spikes=t.TestData.spikes;
spikes.ts=cellfun(@(v) round(v*20000)+3,spikes.times,'UniformOutput',false);
actual=compare(t,spikes,'unitsToProcess',[3 1],'nPull',4,'getBadChannelsFromDat',false, ...
    'keepWaveforms_raw',true,'keepWaveforms_filt',true);
verifyEqual(t,actual.times,spikes.times); verifyEqual(t,actual.ts,spikes.ts);
verifyEqual(t,actual.UID,spikes.UID); verifyEqual(t,actual.notes,spikes.notes);
verifyEmpty(t,actual.rawWaveform{2});
verifyEqual(t,actual.shankID(2),spikes.shankID(2));
verifyTrue(t,all(ismember(actual.waveforms.times{3}*20000,double(spikes.ts{3}))));
end

function testNoSubsamplingAndSeparateRetainedOptions(t)
for options={{'keepWaveforms_raw',true},{'keepWaveforms_filt',true},{}}
    compare(t,t.TestData.spikes,'nPull',100,'getBadChannelsFromDat',false,options{1}{:});
end
end

function testNoiseStatisticsTagsAndRandomDrawsMatchExactly(t)
s=t.TestData.session;
args={'saveMat',false,'showFig',false,'nPull',31,'noiseStdThreshold',15,'noiseRangeThreshold',2};
rng(79); [expected,expectedNoise]=waveformNoiseReference(s,args{:}); after=rng;
rng(79); [actual,noise]=ce.processing.waveforms.detectBadChannels(s,args{:});
verifyEqual(t,actual,expected); verifyEqual(t,noise,expectedNoise); verifyEqual(t,rng,after);
verifyTrue(t,all(ismember([1 8],actual.channelTags.Bad.channels)));
verifyFalse(t,isfile(fullfile(t.TestData.folder,'synthetic.noiseLevel.channelInfo.mat')));
end

function actual=compare(t,spikes,varargin)
s=t.TestData.session;
args=[{'showWaveforms',false,'saveMat',false,'saveFig',false,'saveSummaryFigure',false, ...
    'strictBadChannels',true,'wfWin_sec',.004,'wfWinKeep',.0008,'filtFreq',[500 8000]},varargin];
figures=findall(0,'Type','figure'); files=dir(t.TestData.folder);
rng(23); expected=waveformExtractionReference(spikes,s,args{:}); expectedRng=rng;
rng(23); actual=ce.processing.waveforms.extractFromDat(spikes,s,args{:});
verifyEqual(t,actual,expected); verifyEqual(t,rng,expectedRng);
verifyEqual(t,findall(0,'Type','figure'),figures);
verifyEqual(t,{dir(t.TestData.folder).name},{files.name});
end

function testHiddenPreviewMatchesHeadlessAndPreservesOtherFigures(t)
visibility = get(groot,'DefaultFigureVisible');
cleanup = onCleanup(@() set(groot,'DefaultFigureVisible',visibility)); %#ok<NASGU>
set(groot,'DefaultFigureVisible','off');
other = figure('Visible','off','Tag','unrelatedWaveformTest');
figureCleanup = onCleanup(@() cleanupPreview(other)); %#ok<NASGU>
args = {'nPull',5,'saveMat',false,'saveFig',false,'saveSummaryFigure',false, ...
    'getBadChannelsFromDat',false};
rng(23); expected = ce.pipeline.extractWaveforms(t.TestData.spikes,t.TestData.session,args{:},'showWaveforms',false);
expectedRng = rng;
lineCallback = get(groot,'DefaultLineCreateFcn');
callbackCleanup = onCleanup(@() set(groot,'DefaultLineCreateFcn',lineCallback)); %#ok<NASGU>
set(groot,'DefaultLineCreateFcn',@(~,~) rand(1,20));
rng(23); actual = ce.pipeline.extractWaveforms(t.TestData.spikes,t.TestData.session,args{:},'showWaveforms',true);
verifyEqual(t,actual,expected); verifyEqual(t,rng,expectedRng);
verifyTrue(t,isgraphics(other));
preview = findall(groot,'Tag','ceWaveformExtraction');
verifyNumElements(t,preview,1); verifyEqual(t,char(preview.Visible),'off');
verifyNotEmpty(t,findall(preview,'Type','axes'));
end

function cleanupPreview(other)
delete(findall(groot,'Tag','ceWaveformExtraction'));
if isgraphics(other), delete(other); end
end

function testInvalidRequestsFailBeforeFiguresWritesOrRandomDraws(t)
noiseFile = seedNoiseFile(t); before = ce.pipeline.fileFingerprint(noiseFile);
figures = findall(groot,'Type','figure'); beforeRng = rng;
s = t.TestData.session; spikes = t.TestData.spikes;
cases = {{'unitsToProcess',[1 4]},'ce:waveforms:InvalidUnits'; ...
    {'nPull',0},'ce:waveforms:InvalidSampleCount'; ...
    {'wfWinKeep',.004},'ce:waveforms:InvalidWindow'; ...
    {'filtFreq',500},'ce:waveforms:InvalidFilter'};
for k=1:size(cases,1)
    verifyError(t,@() ce.pipeline.extractWaveforms(spikes,s,cases{k,1}{:}),cases{k,2});
end
missing = s; missing.extracellular.fileName = 'missing.dat';
verifyError(t,@() ce.pipeline.extractWaveforms(spikes,missing),'ce:waveforms:MissingRecording');
invalid = s; invalid.channelTags.Bad.channels = 0;
verifyError(t,@() ce.pipeline.extractWaveforms(spikes,invalid),'ce:waveforms:InvalidChannels');
emptySpikes = spikes; emptySpikes.times{2} = [0;.00001];
verifyError(t,@() ce.pipeline.extractWaveforms(emptySpikes,s),'ce:waveforms:NoEligibleSpikes');
file = fullfile(t.TestData.folder,'partial.dat');
fid=fopen(file,'w'); fwrite(fid,int16(1:17),'int16'); fclose(fid);
partial=s; partial.extracellular.fileName='partial.dat';
verifyError(t,@() ce.pipeline.extractWaveforms(spikes,partial),'ce:waveforms:InvalidRecordingSize');
verifyEqual(t,ce.pipeline.fileFingerprint(noiseFile),before);
verifyEqual(t,rng,beforeRng); verifyEqual(t,findall(groot,'Type','figure'),figures);
end

function testScientificEdgeFailuresAreExplicitAndDoNotReplaceNoise(t)
noiseFile=seedNoiseFile(t); before=ce.pipeline.fileFingerprint(noiseFile);
s=t.TestData.session; spikes=t.TestData.spikes;
args={'showWaveforms',false,'saveMat',true,'saveSummaryFigure',false,'nPull',5};
allBad=s; allBad.channelTags.Bad.channels=1:8;
verifyError(t,@() ce.pipeline.extractWaveforms(spikes,allBad,args{:}),'ce:waveforms:NoGoodChannels');
small=s; small.extracellular.electrodeGroups.channels={1:2,3:4,5:6,7:8};
small.extracellular.nElectrodeGroups=4;
% The frozen code also rejects an underdetermined three-coefficient fit.
try
    waveformExtractionReference(spikes,small,'showWaveforms',false,'saveMat',false,'nPull',5);
    verifyFail(t,'Reference should reject the underdetermined fit.');
catch exception
    verifyNotEmpty(t,exception.message);
end
verifyError(t,@() ce.pipeline.extractWaveforms(spikes,small,args{:}),'ce:waveforms:InsufficientFitChannels');
verifyEqual(t,ce.pipeline.fileFingerprint(noiseFile),before);
actual=ce.pipeline.extractWaveforms(spikes,s,args{:});
verifyEqual(t,actual.UID,spikes.UID);
verifyNotEqual(t,ce.pipeline.fileFingerprint(noiseFile),before);
end

function testSuccessfulNoiseSaveKeepsSchemaAndNeverWritesSpikes(t)
seedNoiseFile(t);
spikesFile=fullfile(t.TestData.folder,'synthetic.spikes.cellinfo.mat');
ce.io.writeMat(spikesFile,struct('spikes',t.TestData.spikes));
before=ce.pipeline.fileFingerprint(spikesFile);
rng(42); [~,expected]=waveformNoiseReference(t.TestData.session,'saveMat',false);
rng(42); ce.pipeline.extractWaveforms(t.TestData.spikes,t.TestData.session, ...
    'showWaveforms',false,'saveMat',true,'nPull',5);
saved=load(fullfile(t.TestData.folder,'synthetic.noiseLevel.channelInfo.mat'));
verifyEqual(t,fieldnames(saved),{'noiseLevel'});
verifyEqual(t,rmfield(saved.noiseLevel,'processinginfo'),expected);
verifyEqual(t,saved.noiseLevel.processinginfo.function,'getBadChannelsFromDat');
verifyEqual(t,saved.noiseLevel.processinginfo.version,1);
verifyEqual(t,ce.pipeline.fileFingerprint(spikesFile),before);
end

function testKernelFailureClosesOwnedPreviewAndAllowsRetry(t)
noiseFile=seedNoiseFile(t); before=ce.pipeline.fileFingerprint(noiseFile);
visibility=get(groot,'DefaultFigureVisible');
cleanup=onCleanup(@() set(groot,'DefaultFigureVisible',visibility)); %#ok<NASGU>
set(groot,'DefaultFigureVisible','off');
other=figure('Visible','off'); figureCleanup=onCleanup(@() cleanupPreview(other)); %#ok<NASGU>
s=t.TestData.session;
s.extracellular.electrodeGroups.channels={1:2,3:4,5:6,7:8}; s.extracellular.nElectrodeGroups=4;
verifyError(t,@() ce.pipeline.extractWaveforms(t.TestData.spikes,s,'nPull',5, ...
    'showWaveforms',true,'saveMat',true,'saveSummaryFigure',false),'ce:waveforms:InsufficientFitChannels');
verifyEmpty(t,findall(groot,'Tag','ceWaveformExtraction')); verifyTrue(t,isgraphics(other));
verifyEqual(t,ce.pipeline.fileFingerprint(noiseFile),before);
actual=ce.pipeline.extractWaveforms(t.TestData.spikes,t.TestData.session,'nPull',5, ...
    'showWaveforms',true,'saveMat',false,'saveSummaryFigure',false);
verifyEqual(t,actual.UID,t.TestData.spikes.UID);
end

function testReaderFailureAfterNoisePreservesExistingFile(t)
noiseFile=seedNoiseFile(t); before=ce.pipeline.fileFingerprint(noiseFile);
originalPath=path; originalFolder=pwd;
stubFolder=fullfile(t.TestData.folder,'readerFailure');
packageFolder=fullfile(stubFolder,'+ce','+io','+binary'); mkdir(packageFolder);
fid=fopen(fullfile(packageFolder,'readWaveformWindows.m'),'w');
fprintf(fid,'function windows=readWaveformWindows(varargin)\nerror(''test:ReaderFailure'',''Injected reader failure'');\nend\n'); fclose(fid);
cleanup=onCleanup(@() restoreStub(originalPath,originalFolder,'ce.io.binary.readWaveformWindows')); %#ok<NASGU>
addpath(stubFolder,'-begin'); cd(stubFolder); clear ce.io.binary.readWaveformWindows; rehash;
verifyError(t,@() ce.pipeline.extractWaveforms(t.TestData.spikes,t.TestData.session, ...
    'showWaveforms',false,'saveMat',true,'nPull',5),'test:ReaderFailure');
verifyEqual(t,ce.pipeline.fileFingerprint(noiseFile),before);
clear cleanup
ce.pipeline.extractWaveforms(t.TestData.spikes,t.TestData.session,'showWaveforms',false,'saveMat',false,'nPull',5);
end

function testAtomicReplacementFailurePreservesNoiseAndRemovesTemporary(t)
noiseFile=seedNoiseFile(t); before=ce.pipeline.fileFingerprint(noiseFile);
originalPath=path; originalFolder=pwd;
stubFolder=fullfile(t.TestData.folder,'writeFailure'); mkdir(stubFolder);
fid=fopen(fullfile(stubFolder,'movefile.m'),'w');
fprintf(fid,'function [success,message]=movefile(varargin)\nsuccess=false; message=''Injected replacement failure'';\nend\n'); fclose(fid);
cleanup=onCleanup(@() restoreStub(originalPath,originalFolder,'movefile')); %#ok<NASGU>
addpath(stubFolder,'-begin'); cd(stubFolder); clear movefile; rehash;
files=dir(t.TestData.folder);
verifyError(t,@() ce.pipeline.extractWaveforms(t.TestData.spikes,t.TestData.session, ...
    'showWaveforms',false,'saveMat',true,'nPull',5),'ce:io:ReplaceFailed');
verifyEqual(t,ce.pipeline.fileFingerprint(noiseFile),before);
verifyEqual(t,{dir(t.TestData.folder).name},{files.name});
clear cleanup
ce.pipeline.extractWaveforms(t.TestData.spikes,t.TestData.session,'showWaveforms',false,'saveMat',true,'nPull',5);
verifyNotEqual(t,ce.pipeline.fileFingerprint(noiseFile),before);
end

function file=seedNoiseFile(t)
file=fullfile(t.TestData.folder,'synthetic.noiseLevel.channelInfo.mat');
ce.io.writeMat(file,struct('noiseLevel',struct('sentinel',123)));
end

function restoreStub(originalPath,originalFolder,name)
cd(originalFolder); path(originalPath); clear(name); rehash;
end

function testPreviewFailureBeforeCompletionPreservesNoise(t)
noiseFile=seedNoiseFile(t); before=ce.pipeline.fileFingerprint(noiseFile);
visibility=get(groot,'DefaultFigureVisible'); lineCallback=get(groot,'DefaultLineCreateFcn');
cleanup=onCleanup(@() restoreGraphicsDefaults(visibility,lineCallback)); %#ok<NASGU>
set(groot,'DefaultFigureVisible','off');
other=figure('Visible','off'); figureCleanup=onCleanup(@() cleanupPreview(other)); %#ok<NASGU>
set(groot,'DefaultLineCreateFcn',@closeExtractionPreview);
verifyError(t,@() ce.pipeline.extractWaveforms(t.TestData.spikes,t.TestData.session,'nPull',5, ...
    'showWaveforms',true,'saveMat',true,'saveSummaryFigure',false),'ce:waveforms:Cancelled');
verifyEmpty(t,findall(groot,'Tag','ceWaveformExtraction')); verifyTrue(t,isgraphics(other));
verifyEqual(t,ce.pipeline.fileFingerprint(noiseFile),before);
set(groot,'DefaultLineCreateFcn',lineCallback);
ce.pipeline.extractWaveforms(t.TestData.spikes,t.TestData.session,'nPull',5, ...
    'showWaveforms',true,'saveMat',false,'saveSummaryFigure',false);
end

function closeExtractionPreview(~,~)
set(groot,'DefaultLineCreateFcn',[]);
delete(findall(groot,'Tag','ceWaveformExtraction'));
end

function restoreGraphicsDefaults(visibility,lineCallback)
set(groot,'DefaultFigureVisible',visibility,'DefaultLineCreateFcn',lineCallback);
end

function testIncompleteInitialShankAssignmentsStillResolvePhysicalGroups(t)
spikes=t.TestData.spikes;
spikes.shankID=1;
compare(t,spikes,'nPull',5,'getBadChannelsFromDat',false);
end

function testStandaloneNoisePreviewKeepsValuesAndRandomState(t)
visibility=get(groot,'DefaultFigureVisible'); lineCallback=get(groot,'DefaultLineCreateFcn');
cleanup=onCleanup(@() restoreGraphicsDefaults(visibility,lineCallback)); %#ok<NASGU>
set(groot,'DefaultFigureVisible','off');
figureCleanup=onCleanup(@() delete(findall(groot,'Tag','ceWaveformNoise'))); %#ok<NASGU>
args={'nPull',31,'saveMat',false,'noiseStdThreshold',15,'noiseRangeThreshold',2};
rng(79); [expected,expectedNoise]=waveformNoiseReference(t.TestData.session,args{:}); expectedRng=rng;
set(groot,'DefaultLineCreateFcn',@(~,~) rand(1,20));
rng(79); [actual,actualNoise]=getBadChannelsFromDat(t.TestData.session,args{:},'showFig',true);
verifyEqual(t,actual,expected); verifyEqual(t,actualNoise,expectedNoise); verifyEqual(t,rng,expectedRng);
preview=findall(groot,'Tag','ceWaveformNoise');
verifyNumElements(t,preview,1); verifyEqual(t,char(preview.Visible),'off');
verifyNumElements(t,findall(preview,'Type','axes'),5);
end
