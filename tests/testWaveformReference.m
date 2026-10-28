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
