function summary = runNeuroscopeSelfTest(nChannels,sr)
%RUNNEUROSCOPESELFTEST Run NeuroScope2's built-in test suite on a synthetic recording.
% Opt-in and hidden: start it with tests/run_background.sh, never in an active
% MATLAB session. It is not part of the unit suite. The recording, its metadata,
% the personal layout file and every write are temporary.
%
% The built-in suite (ce.ui.neuroscope.diagnostics.performTestSuite) changes plot
% styles, filters, channel selections, spike and event detection and the insets,
% and replots after each change, so it calls most plotting and control functions
% of the viewer. An error anywhere in them fails this harness.
%
% runNeuroscopeSelfTest(nChannels,sr) sets the size of the recording (default 16
% channels at 2000 Hz; nChannels a multiple of 8, sr a multiple of 2000), e.g. to
% compare timings: summary.suiteSeconds is the duration of the built-in suite.
if nargin < 1, nChannels = 16; end
if nargin < 2, sr = 2000; end
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
oldPath = path; oldDirectory = pwd;
folder = tempname; basepath = fullfile(folder,'synthetic'); stubs = fullfile(folder,'stubs');
mkdir(basepath); mkdir(stubs);
cleanup = onCleanup(@() finish(oldPath,oldDirectory,folder)); %#ok<NASGU>
addpath(genpath(root));

% No usage tracking, and no dialog may wait for an answer in a hidden process.
writeMigrationStub(stubs,'trackGoogleAnalytics','function trackGoogleAnalytics(varargin); end');
for name = {'questdlg','inputdlg','listdlg','uigetfile','uiputfile','uigetdir'}
    writeMigrationStub(stubs,name{1},sprintf( ...
        'function varargout = %s(varargin); error(''ce:test:UnexpectedDialog'',''%s was called.''); end',name{1},name{1}));
end
for name = {'msgbox','warndlg','helpdlg','errordlg'}
    writeMigrationStub(stubs,name{1},sprintf('function value = %s(varargin); disp(varargin{1}); value = []; end',name{1}));
end
addpath(stubs); cd(stubs); clear NeuroScope2; rehash;
% The current folder outranks the path for package functions: check, do not assume.
assert(startsWith(which('ce.integrations.trackUsage'),stubs),'Usage tracking is not stubbed.');
assert(startsWith(which('ce.ui.neuroscope.createViewer'),root),'The viewer under test is not the one in this repository.');

% Electrode groups of 4 channels, 20 s: theta-band signal with a phase gradient
% across channels, a 120 Hz component, and negative deflections that the spike
% detection finds on every channel.
duration = 20; n = sr*duration; time = (1:n)/sr; nGroups = nChannels/4;
samples = round(120*sin(2*pi*8*time+(0:nChannels-1)'*pi/8)+30*cos(2*pi*120*time));
for channel = 1:nChannels
    samples(channel,round((0.1:0.05:duration-0.1)*sr)+channel) = -400;
end
session = ce.data.applySessionDefaults([],basepath,'synthetic');
session.general.duration = duration;
session.extracellular.sr = sr; session.extracellular.srLfp = 1000;
session.extracellular.nChannels = nChannels; session.extracellular.nSamples = n;
session.extracellular.nElectrodeGroups = nGroups; session.extracellular.nSpikeGroups = nGroups;
session.extracellular.electrodeGroups = struct('channels',{mat2cell(1:nChannels,1,4*ones(1,nGroups))});
session.extracellular.spikeGroups = session.extracellular.electrodeGroups;
session.extracellular.chanCoords = struct('x',repelem(0:nGroups-1,4)*200,'y',repmat(0:3,1,nGroups)*25);
session.extracellular.leastSignificantBit = 1; session.extracellular.precision = 'int16';
session.extracellular.fileName = 'synthetic.dat'; session.extracellular.fileNameLFP = 'synthetic.lfp';
session.brainRegions = struct('CA1',struct('channels',1:nChannels/2,'electrodeGroups',1:nGroups/2), ...
    'CA3',struct('channels',nChannels/2+1:nChannels,'electrodeGroups',nGroups/2+1:nGroups));
session.channelTags = struct('Bad',struct('channels',3,'electrodeGroups',[]), ...
    'Theta',struct('channels',5,'electrodeGroups',[]));
session.epochs = {struct('name','synthetic','startTime',0,'stopTime',duration)};
fid = fopen(fullfile(basepath,'synthetic.dat'),'w'); fwrite(fid,samples,'int16'); fclose(fid);
fid = fopen(fullfile(basepath,'synthetic.lfp'),'w'); fwrite(fid,samples(:,1:sr/1000:end),'int16'); fclose(fid);
ce.io.writeMat(fullfile(basepath,'synthetic.session.mat'),struct('session',session));
% Events, states and behavior with trials, so that the suite reaches those parts.
% (The built-in suite stops with an error on a recording without trial data.)
ripples.timestamps = (1:2:17)'+[0 0.05]; ripples.peaks = ripples.timestamps(:,1)+0.02;
ce.io.writeMat(fullfile(basepath,'synthetic.ripples.events.mat'),struct('ripples',ripples));
SleepState.ints = struct('WAKEstate',[0 8],'NREMstate',[8 14],'REMstate',[14 20]);
ce.io.writeMat(fullfile(basepath,'synthetic.SleepState.states.mat'),struct('SleepState',SleepState));
track.timestamps = (0:0.01:duration-0.01)'; track.sr = 100;
track.position = struct('x',50+40*cos(2*pi*track.timestamps/5),'y',50+40*sin(2*pi*track.timestamps/5), ...
    'linearized',mod(track.timestamps,5)*20);
track.trials.laps = struct('start',(0:5:15)','end',(5:5:20)','nTrials',4);
ce.io.writeMat(fullfile(basepath,'synthetic.track.behavior.mat'),struct('track',track));
before = ce.pipeline.fileFingerprint(fullfile(basepath,'synthetic.dat'));

figures = findall(0,'Type','figure');
timer = tic;
output = evalc(['NeuroScope2(''basepath'',basepath,''basename'',''synthetic'',''performTestSuite'',true,', ...
    '''layoutPreferencesFile'',fullfile(folder,''layout.mat''));']);
summary.seconds = toc(timer);
% The suite reports its own duration, without opening and closing the viewer.
reported = regexp(output,'Finished test suite \(duration: ([\d.]+)','tokens','once');
assert(~isempty(reported),'The built-in suite did not finish:\n%s',output);
summary.suiteSeconds = str2double(reported{1});
summary.recordingUnchanged = isequal(ce.pipeline.fileFingerprint(fullfile(basepath,'synthetic.dat')),before);
summary.figuresLeftOpen = numel(setdiff(findall(0,'Type','figure'),figures));
assert(summary.recordingUnchanged,'The recording was modified.');
fprintf('NeuroScope2 self-test passed in %.1f s (built-in suite %.1f s, %d channels at %d Hz).\n', ...
    summary.seconds,summary.suiteSeconds,nChannels,sr);
end

function finish(oldPath,oldDirectory,folder)
cd(oldDirectory); path(oldPath);
clear NeuroScope2 questdlg inputdlg listdlg uigetfile uiputfile uigetdir msgbox warndlg helpdlg errordlg
delete(findall(0,'Type','figure'));
if isfolder(folder), rmdir(folder,'s'); end
end
