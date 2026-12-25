function tests = testMetadataImport
% Metadata import from acquisition files, through the readers shipped in +ce.
tests = functiontests(localfunctions);
end

function setup(testCase)
folder = tempname; basepath = fullfile(folder,'animal','recording'); mkdir(basepath);
testCase.TestData.folder = folder; testCase.TestData.basepath = basepath;
testCase.TestData.cwd = pwd;
end

function teardown(testCase)
cd(testCase.TestData.cwd);
rmdir(testCase.TestData.folder,'s');
end

function testNeurosuiteXmlIsImported(testCase)
% Two electrode groups (zero-based channels 0 1 | 2 3), one spike group (0 1).
writeNeurosuiteXml(fullfile(testCase.TestData.basepath,'recording.xml'));
session.general.basePath = testCase.TestData.basepath; session.general.name = 'recording';
session = ce.io.neurosuite.importMetadata(session);
verifyEqual(testCase,session.extracellular.nChannels,4);
verifyEqual(testCase,session.extracellular.sr,30000);
verifyEqual(testCase,session.extracellular.srLfp,1250);
verifyEqual(testCase,session.extracellular.nElectrodeGroups,2);
verifyEqual(testCase,session.extracellular.electrodeGroups.channels,{[1 2],[3 4]}); % One-based
verifyEqual(testCase,session.extracellular.nSpikeGroups,1);
verifyEqual(testCase,session.extracellular.spikeGroups.channels,{[1 2]});
end

function testSessionTemplateReadsNeurosuiteXml(testCase)
% Without the xml the template keeps its 64-channel default, so these values
% can only come from the file.
basepath = testCase.TestData.basepath;
verifyEqual(testCase,getfield(ce.pipeline.prepareSession(basepath),'extracellular').nChannels,64);
cd(testCase.TestData.cwd);
writeNeurosuiteXml(fullfile(basepath,'recording.xml'));
session = ce.pipeline.prepareSession(basepath);
verifyEqual(testCase,session.extracellular.nChannels,4);
verifyEqual(testCase,session.extracellular.sr,30000);
verifyEqual(testCase,session.extracellular.srLfp,1250);
verifyEqual(testCase,session.extracellular.electrodeGroups.channels,{[1 2],[3 4]});
verifyEqual(testCase,session.extracellular.spikeGroups.channels,{[1 2]});
% Channel 3 (one-based) is marked skip; 3 and 4 are in no spike group.
verifyEqual(testCase,session.channelTags.Bad.channels,[3 4]);
verifyEqual(testCase,sessionTemplate(basepath),session);
end

function testIntanInfoIsImported(testCase)
basepath = testCase.TestData.basepath;
writeIntanInfo(fullfile(basepath,'info.rhd'),20000,2);
session.general.basePath = basepath; session.general.name = 'recording';
session = ce.io.intan.importMetadata(session);
verifyEqual(testCase,session.timeSeries.adc.nChannels,2);
verifyEqual(testCase,double(session.timeSeries.adc.sr),20000);
verifyEqual(testCase,session.timeSeries.adc.fileName,'analogin.dat');
verifyEqual(testCase,session.timeSeries.adc.nSamples,0); % No analogin.dat in the folder
% No info.rhd: the session is returned unchanged.
delete(fullfile(basepath,'info.rhd'));
empty.general = session.general;
verifyEqual(testCase,ce.io.intan.importMetadata(empty),empty);
end

function writeNeurosuiteXml(file)
lines = { ...
    '<?xml version=''1.0''?>'
    '<parameters version="1.0" creator="neuroscope-2.0.0">'
    ' <generalInfo>'
    '  <date>2020-01-02</date>'
    '  <experimenters>tester</experimenters>'
    '  <description>synthetic</description>'
    '  <notes>none</notes>'
    ' </generalInfo>'
    ' <acquisitionSystem>'
    '  <nBits>16</nBits>'
    '  <nChannels>4</nChannels>'
    '  <samplingRate>30000</samplingRate>'
    '  <voltageRange>20</voltageRange>'
    '  <amplification>1000</amplification>'
    '  <offset>0</offset>'
    ' </acquisitionSystem>'
    ' <fieldPotentials>'
    '  <lfpSamplingRate>1250</lfpSamplingRate>'
    ' </fieldPotentials>'
    ' <anatomicalDescription>'
    '  <channelGroups>'
    '   <group>'
    '    <channel skip="0">0</channel>'
    '    <channel skip="0">1</channel>'
    '   </group>'
    '   <group>'
    '    <channel skip="1">2</channel>'
    '    <channel skip="0">3</channel>'
    '   </group>'
    '  </channelGroups>'
    ' </anatomicalDescription>'
    ' <spikeDetection>'
    '  <channelGroups>'
    '   <group>'
    '    <channels>'
    '     <channel>0</channel>'
    '     <channel>1</channel>'
    '    </channels>'
    '    <nSamples>32</nSamples>'
    '    <peakSampleIndex>16</peakSampleIndex>'
    '    <nFeatures>3</nFeatures>'
    '   </group>'
    '  </channelGroups>'
    ' </spikeDetection>'
    '</parameters>'};
fid = fopen(file,'w'); fprintf(fid,'%s\n',lines{:}); fclose(fid);
end

function writeIntanInfo(file,sampleRate,adcChannels)
% Header of an Intan RHD2000 file (version 1.3) with board ADC channels and no data.
fid = fopen(file,'w'); cleanup = onCleanup(@() fclose(fid)); %#ok<NASGU>
fwrite(fid,hex2dec('c6912702'),'uint32');
fwrite(fid,[1 3],'int16');                  % File version
fwrite(fid,sampleRate,'single');
fwrite(fid,0,'int16');                      % DSP enabled
fwrite(fid,[1 1 7500 1 1 7500],'single');   % Actual and desired filter settings
fwrite(fid,0,'int16');                      % Notch filter mode
fwrite(fid,[1000 1000],'single');           % Impedance test frequencies
fwrite(fid,[0 0 0],'uint32');               % Three empty notes
fwrite(fid,0,'int16');                      % Temperature sensor channels
fwrite(fid,0,'int16');                      % Board mode
fwrite(fid,1,'int16');                      % Signal groups
writeQString(fid,'Board ADC Inputs'); writeQString(fid,'ADC');
fwrite(fid,[1 adcChannels 0],'int16');      % Enabled, channels, amplifier channels
for channel = 0:adcChannels-1
    name = sprintf('ADC-%02d',channel);
    writeQString(fid,name); writeQString(fid,name);
    % Native and custom order, signal type 3 (board ADC), enabled, chip channel,
    % board stream, four spike-trigger fields
    fwrite(fid,[channel channel 3 1 channel 0 0 0 0 0],'int16');
    fwrite(fid,[0 0],'single');             % Impedance magnitude and phase
end
end

function writeQString(fid,text)
fwrite(fid,2*numel(text),'uint32'); fwrite(fid,double(text),'uint16');
end
