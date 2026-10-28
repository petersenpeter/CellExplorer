function tests = testImportBoundaries
tests = functiontests(localfunctions);
end

function setup(t)
t.TestData.cwd = pwd;
t.TestData.folder = tempname; mkdir(t.TestData.folder);
t.TestData.session.general = struct('name','synthetic','basePath',t.TestData.folder);
t.TestData.session.extracellular = struct('sr',1000,'nChannels',2, ...
    'nElectrodeGroups',1,'leastSignificantBit',.195, ...
    'electrodeGroups',struct('channels',{{[1 2]}}));
end

function teardown(t)
cd(t.TestData.cwd);
rmdir(t.TestData.folder,'s');
end

function testDigitalReaderAndLegacyPersistence(t)
s = t.TestData.session;
s.timeSeries.dig = struct('fileName','digitalin.dat','sr',1000,'nChannels',2);
fid = fopen(fullfile(t.TestData.folder,'digitalin.dat'),'w');
fwrite(fid,uint16([0 1 1 3 2 0]),'uint16'); fclose(fid);
before = dir(t.TestData.folder); figures = findall(0,'Type','figure');
d = ce.io.intan.readDigital(s);
verifyEqual(t,d.on,{.001,.003}); verifyEqual(t,d.off,{.004,.005});
verifyEqual(t,{dir(t.TestData.folder).name},{before.name});
verifyEqual(t,findall(0,'Type','figure'),figures);
legacy = loadIntanDigital(s);
verifyEqual(t,legacy.on,d.on); verifyEqual(t,legacy.off,d.off);
file = fullfile(t.TestData.folder,'synthetic.intanDig.digitalseries.mat');
saved = load(file); verifyEqual(t,saved.intanDig,legacy);
end

function testAnalogReadPreservesScaleAndDownsamplingWithoutPlotting(t)
s = t.TestData.session;
s.timeSeries.adc = struct('nChannels',2,'sr',1000,'leastSignificantBit',2,'precision','int16');
values = reshape(1:32,2,16);
fid = fopen(fullfile(t.TestData.folder,'analogin.dat'),'w');
fwrite(fid,values,'int16'); fclose(fid);
before = dir(t.TestData.folder); figures = findall(0,'Type','figure');
[d,context] = ce.io.intan.readAnalog('session',s,'dataName','signal', ...
    'data_source_type','adc','channels',[2 1],'container_type','timeseries', ...
    'downsample_samples',4,'saveMat',true,'plot_on',1);
expected = [mean(reshape(values(2,:),4,[]));mean(reshape(values(1,:),4,[]))]';
verifyEqual(t,d.data,expected*2e-6,'AbsTol',1e-18);
verifyEqual(t,d.sr,250);
% Preserve the old generic branch's timestamp shape; correcting it is separate.
verifyEqual(t,d.timestamps,(1:2)'/250);
verifyTrue(t,context.parameters.saveMat);
verifyEqual(t,{dir(t.TestData.folder).name},{before.name});
verifyEqual(t,findall(0,'Type','figure'),figures);
end

function testRoyerAdapterRetainsClusterAndSampleIdentity(t)
s = t.TestData.session;
spk = struct('g',[7;2;7;2],'t',[300;100;800;600]);
spkinfo.waveform = reshape(1:12,2,3,2);
save(fullfile(t.TestData.folder,'synthetic.mat'),'spk','spkinfo');
d = ce.io.spikes.readRoyer(s,t.TestData.folder,'synthetic');
verifyEqual(t,d.cluID,[2 7]); verifyEqual(t,d.ts,{[100;600],[300;800]});
verifyEqual(t,d.times,{[.1;.6],[.3;.8]});
verifyEqual(t,d.filtWaveform_all{1},spkinfo.waveform(:,:,1));
legacy = loadSpikes('session',s,'format','sebastienroyer','clusteringpath','', ...
    'forceReload',true,'saveMat',false,'getWaveformsFromDat',false,'showGUI',false);
verifyEqual(t,legacy.times,d.times); verifyEqual(t,legacy.cluID,d.cluID);
verifyEqual(t,legacy.UID,[1 2]);
verifyFalse(t,isfile(fullfile(t.TestData.folder,'synthetic.spikes.cellinfo.mat')));
end

function testSpykingAdapterConvertsSamplesToSeconds(t)
s = t.TestData.session;
file = fullfile(t.TestData.folder,'synthetic.result.hdf5');
h5create(file,'/spiketimes/temp_4',[1 3]); h5write(file,'/spiketimes/temp_4',[10 40 90]);
h5create(file,'/amplitudes/temp_4',[1 3]); h5write(file,'/amplitudes/temp_4',[2 3 4]);
d = ce.io.spikes.readSpykingCircus(s,t.TestData.folder,'synthetic');
verifyEqual(t,d.times,{[.01;.04;.09]}); verifyEqual(t,d.amplitudes,{[2;3;4]});
verifyEqual(t,d.cluID,1); verifyEqual(t,d.total,3);
end

function testEmbeddingAssemblyAndPositionalSubset(t)
m = struct('UID',[90 2 13 7], 'a',[1 4 3 6], 'b',[0 3 1 5], ...
    'curves',struct('x',[2 0 4 2]));
X = ce.data.buildEmbeddingMatrix(m,{'curves.x';'a';'b'});
verifyEqual(t,X,[m.a;m.b;m.curves.x]);
preferences = struct('algorithm','PCA','filter',true);
before = findall(0,'Type','figure');
result = ce.processing.computeMetricEmbedding(X,preferences,[4 1 3],4);
expected = nan(4,2); expected([4 1 3],:) = pca(X(:,[4 1 3]),'NumComponents',2);
verifyEqual(t,result.plot,expected,'AbsTol',1e-12);
verifyEqual(t,findall(0,'Type','figure'),before);
end

function testNativeFamilyWorksWithOnlyRepositoryRoot(t)
original = path; cleanup = onCleanup(@() path(original)); %#ok<NASGU>
root = fileparts(fileparts(mfilename('fullpath')));
restoredefaultpath; addpath(root);
[~,~,extension] = fileparts(which('ce.native.CCGHeart'));
verifyEqual(t,extension,['.',mexext]);
verifyEqual(t,ce.native.FindInInterval((0:5)',[1 3],1),[2;4]);
times = [.01;.03;.05;.08]; ids = [1;2;1;2];
[counts,bins] = ce.native.CCG(times,ids,'binSize',.01,'duration',.1);
verifySize(t,counts,[11 2 2]); verifyNumElements(t,bins,11);
addpath(fullfile(root,'compatibility','native'));
[legacyCounts,legacyBins] = CCG(times,ids,'binSize',.01,'duration',.1);
verifyEqual(t,legacyCounts,counts); verifyEqual(t,legacyBins,bins);
verifyEqual(t,FindInInterval((0:5)',[1 3],1),[2;4]);
end
