function tests = testWaveformWindows
% Binary layout and sample-offset contract independent of numerical extraction.
tests = functiontests(localfunctions);
end

function testOrderDuplicatesPrecisionAndEndpoints(testCase)
folder = tempname; mkdir(folder);
cleanup = onCleanup(@() rmdir(folder,'s')); %#ok<NASGU>
file = fullfile(folder,'layout.dat');
samples = int16(reshape(-120:119,4,60));
fid = fopen(file,'w'); fwrite(fid,samples,'int16'); fclose(fid);
recording = memmapfile(file,'Format','int16','Writable',false);
centers = [30 4 30 58];
actual = ce.io.binary.readWaveformWindows(recording,centers,2,4);
expected = cat(3,samples(:,29:32),samples(:,3:6),samples(:,29:32),samples(:,57:60));
verifyEqual(testCase,actual,expected);
verifyClass(testCase,actual,'int16');
clear recording
end

function testInvalidWindowDoesNotReadPastRecording(t)
recording = struct('Data',int16(1:240));
verifyError(t,@() ce.io.binary.readWaveformWindows(recording,[2 59],2,4),'ce:io:InvalidWaveformWindow');
verifyError(t,@() ce.io.binary.readWaveformWindows(recording,1,2,4),'ce:io:InvalidWaveformWindow');
verifyError(t,@() ce.io.binary.readWaveformWindows(recording,3.5,2,4),'ce:io:InvalidWaveformWindow');
end
