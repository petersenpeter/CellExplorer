function tests = testLegacyIOAdapters
tests = functiontests(localfunctions);
end

function setup(testCase)
root = fileparts(fileparts(mfilename('fullpath')));
testCase.TestData.oldPath = path;
addpath(fullfile(root,'compatibility','vendor','fma'),fullfile(root,'compatibility','native'));
testCase.TestData.folder = tempname; mkdir(testCase.TestData.folder);
end

function teardown(testCase)
path(testCase.TestData.oldPath);
rmdir(testCase.TestData.folder,'s');
end

function testBinaryChannelsSamplesAndPrecision(testCase)
file = fullfile(testCase.TestData.folder,'synthetic.dat');
values = reshape(1:36,3,12);
for precision = {'int16','int32'}
    fid = fopen(file,'w'); fwrite(fid,values,precision{1}); fclose(fid);
    args = {'nChannels',3,'channels',[3 1],'offset',2,'samples',4,'precision',precision{1}};
    expected = cast(values([3 1],3:6)',precision{1});
    verifyEqual(testCase,ce.io.binary.readStrict(file,args{:}),expected);
    verifyEqual(testCase,ce.io.binary.read(file,args{:}),expected);
    verifyEqual(testCase,LoadBinary(file,args{:}),expected);
    verifyEqual(testCase,ce_LoadBinary(file,args{:}),expected);
end
end

function testTimeAndSampleSelectorContractsRemainDistinct(testCase)
file = fullfile(testCase.TestData.folder,'synthetic.dat');
fid = fopen(file,'w'); fwrite(fid,1:12,'int16'); fclose(fid);
args = {'frequency',2,'start',1,'duration',2,'offset',0,'samples',1};
verifyError(testCase,@() ce.io.binary.readStrict(file,args{:}),'');
verifyError(testCase,@() LoadBinary(file,args{:}),'');
verifyEqual(testCase,ce.io.binary.read(file,args{:}),int16((3:6)'));
verifyEqual(testCase,ce_LoadBinary(file,args{:}),int16((3:6)'));
end

function testSessionDefaultsAndMemoryMap(testCase)
file = fullfile(testCase.TestData.folder,'synthetic.dat');
fid = fopen(file,'w'); fwrite(fid,reshape(1:12,2,6),'int16'); fclose(fid);
session.general = struct('name','synthetic','basePath',testCase.TestData.folder);
session.extracellular = struct('nChannels',2,'sr',2,'precision','int16');
args = {'session',session,'channels',2,'start',1,'duration',1};
verifyEqual(testCase,ce.io.binary.readSession(args{:}),int16([6;8]));
verifyEqual(testCase,loadBinaryData(args{:}),int16([6;8]));
mapped = ce.io.binary.readSession('session',session,'memmap',true);
verifyEqual(testCase,mapped.Data,int16((1:12)'));
verifyFalse(testCase,mapped.Writable);
end

function testIntervalsRetainIndexAndEmptyContracts(testCase)
values = [0;1;2;3;4;5]; intervals = [3 4;0 1];
[status,ids,indices] = ce.processing.intervals.findMembership(values,intervals);
verifyEqual(testCase,status,logical([1;1;0;1;1;0]));
verifyEqual(testCase,ids,[2;2;0;1;1;0]);
verifyEqual(testCase,indices,[1;2;0;1;2;0]);
[a,b,c] = InIntervals(values,intervals);
verifyEqual(testCase,{a,b,c},{status,ids,indices});
verifyEqual(testCase,ce.processing.intervals.findMembership(values,[]),false(size(values)));
verifyError(testCase,@() ce.processing.intervals.findMembershipLegacy(values,[]),'');
% Legacy fast traversal retains its original unsorted-interval behavior.
[a,b,c] = ce_InIntervals(values,intervals);
[x,y,z] = ce.processing.intervals.findMembershipLegacy(values,intervals);
verifyEqual(testCase,{a,b,c},{x,y,z});
end

function testXmlReaderResolvesOutsideLegacyPrivateDirectory(testCase)
file = fullfile(testCase.TestData.folder,'synthetic.xml');
content = ['<?xml version="1.0"?>', ...
    '<parameters><acquisitionSystem><nBits>16</nBits><nChannels>4</nChannels>', ...
    '<samplingRate>20000</samplingRate><voltageRange>20</voltageRange>', ...
    '<amplification>1000</amplification><offset>0</offset></acquisitionSystem>', ...
    '<fieldPotentials><lfpSamplingRate>1250</lfpSamplingRate></fieldPotentials>', ...
    '<anatomicalDescription><channelGroups><group><channel skip="0">0</channel>', ...
    '<channel skip="1">3</channel></group></channelGroups></anatomicalDescription></parameters>'];
fid = fopen(file,'w'); fwrite(fid,content); fclose(fid);
[xml,raw] = ce.io.neurosuite.readXml(file);
verifyEqual(testCase,xml.nChannels,4);
verifyEqual(testCase,xml.SampleRate,20000);
verifyEqual(testCase,xml.AnatGrps.Channels,[0 3]);
verifyEqual(testCase,xml.AnatGrps.Skip,[0 1]);
verifyEqual(testCase,raw.tag,'parameters');
session.extracellular = struct('nChannels',4,'nElectrodeGroups',0);
draft = ce.io.importBadChannelXML(session,file);
verifyEqual(testCase,draft.channelTags.Bad.channels,4);
end
