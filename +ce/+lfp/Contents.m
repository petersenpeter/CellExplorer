% LFP functions of CellExplorer (ce.lfp)
%
%   load               - Load channels from the LFP file of a session
%   fileName           - Name of the LFP file of a session (basename.lfp or basename.eeg)
%   powerSpectrumSlope - Slope of the power spectrum over time
%   whiten             - Whiten a signal with an autoregressive model
%   multitaperSpectrogram - Multitaper spectrogram of long signals
%   bandPower          - Power in a frequency band on every channel, for an interval of the recording
%   bandPowerFigure    - Figure of the band power on the channel coordinates and across electrode groups
%
% Channels are numbered from 1, as in the session struct.
