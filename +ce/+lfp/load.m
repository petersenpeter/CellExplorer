function lfp = load(session,channels,varargin)
%LOAD Load channels from the LFP file of a session.
%
%   lfp = ce.lfp.load(session,channels)
%   lfp = ce.lfp.load(session,channels,'downsample',5,'interval',[0 3600])
%
%INPUTS
%   session     session struct; the file is basename.lfp (or basename.eeg) in
%               session.general.basePath
%   channels    channels to load, numbered from 1 as in the session struct
%
%   (optional)
%   'downsample'    keep every n-th sample (default: 1). No filter is applied,
%                   as in Buzcode.
%   'interval'      [start stop] in seconds (default: [0 Inf])
%
%OUTPUT
%   lfp
%       .data           [Nt x Nchannels] int16
%       .timestamps     [Nt x 1] seconds
%       .channels       the channels, numbered from 1
%       .samplingRate   Hz, after downsampling
%       .interval       [start stop] of what was loaded
%       .Filename       name of the file read
%
% Takes the place of bz_GetLFP from Buzcode, with the session struct in place of
% sessionInfo and channels numbered from 1.

p = inputParser;
addParameter(p,'downsample',1,@isnumeric);
addParameter(p,'interval',[0 Inf],@isnumeric);
parse(p,varargin{:})
downsamplefactor = p.Results.downsample;
interval = p.Results.interval;
if isempty(interval)
    interval = [0 Inf];
end
assert(isequal(size(interval),[1 2]),'ce:lfp:load:interval','One interval, [start stop], is expected.')

lfp.Filename = ce.lfp.fileName(session);
samplingRate = session.extracellular.srLfp;
samplingRateOut = samplingRate./downsamplefactor;
if mod(samplingRateOut,1)~=0
    error('ce:lfp:load:downsample','The LFP sampling rate divided by ''downsample'' must be a whole number.')
end

lfp.interval = interval;
lfp.data = ce_LoadBinary(fullfile(session.general.basePath,lfp.Filename),...
    'duration',double(diff(interval)),...
    'frequency',samplingRate,'nchannels',session.extracellular.nChannels,...
    'start',double(interval(1)),'channels',channels,...
    'downsample',downsamplefactor);
lfp.timestamps = (interval(1):(1/samplingRateOut):...
    (interval(1)+(size(lfp.data,1)-1)/samplingRateOut))';
lfp.channels = channels;
lfp.samplingRate = samplingRateOut;
if isinf(lfp.interval(2))
    lfp.interval(2) = lfp.interval(1)+length(lfp.timestamps)/lfp.samplingRate;
end

end
