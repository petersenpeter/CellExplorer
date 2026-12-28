function bandPower = bandPower(session,varargin)
%BANDPOWER Power in a frequency band on every channel, for an interval of the recording.
%
%   power = ce.lfp.bandPower(session,'band',[4 12],'interval',[0 30])
%   power = ce.lfp.bandPower(session,'band',[300 600],'file','dat')
%   ce.lfp.bandPowerFigure(power,session)
%
% Every channel is band-pass filtered (3rd order Butterworth, forwards and
% backwards) and the mean of the squared signal is taken. The recording is read
% in pieces, so the interval can be as long as the recording.
%
%INPUT
%   session         session struct
%
%   (optional)
%   'band'          [low high] in Hz (default: [4 12]); above 0 Hz and below
%                   half the sampling rate of the file
%   'interval'      [start stop] in seconds (default: [0 Inf], the whole
%                   recording)
%   'file'          'lfp' (default): basename.lfp (or basename.eeg), or 'dat':
%                   the wideband file, basename.dat
%   'chunkDuration' seconds that are read at a time (default: set from the
%                   number of channels, about 1 GB of the file)
%
%OUTPUT
%   bandPower
%       .channels       [1 x nChannels] the channels, numbered from 1
%       .power          [1 x nChannels] mean power in the band (uV^2)
%       .band           [low high] (Hz)
%       .interval       [start stop] that was read (s)
%       .samplingRate   of the file (Hz)
%       .fileName       name of the file that was read
%
% See also ce.lfp.bandPowerFigure, ce.lfp.channelSpectra

p = inputParser;
addParameter(p,'band',[4 12],@isnumeric);
addParameter(p,'interval',[0 Inf],@isnumeric);
addParameter(p,'file','lfp',@(x) any(strcmpi(x,{'lfp','dat'})));
addParameter(p,'chunkDuration',[],@isnumeric);
parse(p,varargin{:})
band = double(p.Results.band(:)');
interval = double(p.Results.interval(:)');

% The file and its sampling rate
basepath = session.general.basePath;
nChannels = session.extracellular.nChannels;
if strcmpi(p.Results.file,'lfp')
    sr = session.extracellular.srLfp;
    if isfield(session.extracellular,'fileNameLFP') && ~isempty(session.extracellular.fileNameLFP)
        fileName = session.extracellular.fileNameLFP;
    else
        fileName = ce.lfp.fileName(session);
    end
else
    sr = session.extracellular.sr;
    if isfield(session.extracellular,'fileName') && ~isempty(session.extracellular.fileName)
        fileName = session.extracellular.fileName;
    else
        fileName = [session.general.name,'.dat'];
    end
end
file = fullfile(basepath,fileName);
info = dir(file);
if isempty(info)
    error('ce:lfp:bandPower:noFile','%s was not found in %s.',fileName,basepath)
end
samplesInFile = floor(info.bytes/(nChannels*2));

% The band
if numel(band) ~= 2 || any(isnan(band)) || band(1) <= 0 || band(2) <= band(1)
    error('ce:lfp:bandPower:band','The frequency band is not valid: the low frequency must be above 0 Hz and below the high frequency.')
elseif band(2) >= sr/2
    error('ce:lfp:bandPower:band','The frequency band is not valid: the high frequency must be below %g Hz, half the sampling rate of %s.',sr/2,fileName)
end

% The interval has to lie within the recording: fseek gives no error for a position
% outside the file, and fread would then read from wherever the file was left
if numel(interval) ~= 2 || any(isnan(interval)) || interval(1) < 0 || interval(2) <= interval(1)
    error('ce:lfp:bandPower:interval','The time interval is not valid.')
end
firstSample = round(interval(1)*sr);
if isinf(interval(2))
    lastSample = samplesInFile;
else
    lastSample = round(interval(2)*sr);
end
if lastSample > samplesInFile || firstSample >= samplesInFile
    error('ce:lfp:bandPower:interval','The time interval is not valid: the recording is %.2f s long.',samplesInFile/sr)
end
nSamples = lastSample-firstSample;
% filtfilt needs more samples than three times the order of the filter, which is 6
if nSamples <= 18
    error('ce:lfp:bandPower:interval','The time interval is not valid: at least %g s are needed at %g Hz.',19/sr,sr)
end

% 3rd order Butterworth bandpass, as second-order sections: as a transfer function
% it is unstable for low bands at wideband sampling rates
[z,poles,gain] = butter(3,band/(sr/2),'bandpass');
[sos,g] = zp2sos(z,poles,gain);

% The interval is read a chunk at a time, in the precision of the file (2 bytes per
% sample). Each chunk is read with a margin at either side, which is filtered but
% not counted, so that the result does not depend on where the chunks are cut.
margin = ceil(max(1,5/band(1))*sr);
if isempty(p.Results.chunkDuration)
    chunk = max(4*margin,min(floor(1e9/(nChannels*2)),floor(250e6/8)));
else
    chunk = max(1,round(p.Results.chunkDuration*sr));
end
precision = 'int16';
if isfield(session.extracellular,'precision') && ~isempty(session.extracellular.precision)
    precision = regexprep(session.extracellular.precision,'^\*|=>.*$','');
end
leastSignificantBit = 0.195; % uV per step of the converter (Intan)
if isfield(session.extracellular,'leastSignificantBit') && ~isempty(session.extracellular.leastSignificantBit)
    leastSignificantBit = session.extracellular.leastSignificantBit;
end

fid = fopen(file,'r');
closeFile = onCleanup(@() fclose(fid));
sumOfSquares = zeros(1,nChannels);
first = firstSample;
while first < lastSample
    last = min(first+chunk,lastSample);
    readFirst = max(first-margin,firstSample);
    readLast = min(last+margin,lastSample);
    if fseek(fid,readFirst*nChannels*2,'bof') ~= 0
        error('ce:lfp:bandPower:read','%s could not be read at %g s.',fileName,readFirst/sr)
    end
    raw = fread(fid,[nChannels,readLast-readFirst],[precision,'=>',precision]);
    if size(raw,2) < readLast-readFirst
        error('ce:lfp:bandPower:read','%s could not be read in full from %g s to %g s.',fileName,readFirst/sr,readLast/sr)
    end
    counted = (first-readFirst+1):(last-readFirst);
    % A block of channels at a time as doubles (samples x channels), without the DC offset
    blockSize = max(1,floor(250e6/(size(raw,2)*8)));
    for firstChannel = 1:blockSize:nChannels
        block = firstChannel:min(firstChannel+blockSize-1,nChannels);
        traces = double(raw(block,:)')*leastSignificantBit;
        traces = traces-mean(traces,1);
        traces = filtfilt(sos,g,traces);
        sumOfSquares(block) = sumOfSquares(block)+sum(traces(counted,:).^2,1);
    end
    first = last;
end

bandPower.channels = 1:nChannels;
bandPower.power = sumOfSquares/nSamples;
bandPower.band = band;
bandPower.interval = [firstSample,lastSample]/sr;
bandPower.samplingRate = sr;
bandPower.fileName = fileName;

end
