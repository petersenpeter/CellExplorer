function out = band_power_across_channels(varargin)
% Power in a frequency band across channels, for a time window of the recording
%
% Asks for the time window and the frequency band, and shows the power of every
% channel of the file that is shown in NeuroScope2 (the .lfp file with the LFP plot
% style, otherwise the .dat file): on the channel coordinates and in the order of
% the electrode groups.
%
% The same from a script, without NeuroScope2:
%   power = ce.lfp.bandPower(session,'band',[4 12],'interval',[0 30]);
%   ce.lfp.bandPowerFigure(power,session)
%
% This function is called from NeuroScope2 via the menu Analysis

p = inputParser;

% The inputs are NeuroScope2 variables:
addParameter(p,'ephys',[],@isstruct); % ephys: Struct with ephys data for current shown time interval, e.g. ephys.raw (raw unprocessed data), ephys.traces (processed data)
addParameter(p,'UI',[],@isstruct); % UI: struct with UI elements and settings of NeuroScope2
addParameter(p,'data',[],@isstruct); % data: contains all external data loaded like data.session, data.spikes, data.events, data.states, data.behavior
parse(p,varargin{:})

UI = p.Results.UI;
data = p.Results.data;

out = [];

% % % % % % % % % % % % % % % %
% Function content below
% % % % % % % % % % % % % % % %

answer = inputdlg({'Start time (s):','End time (s):','Low freq (Hz):','High freq (Hz):'},'Band power across channels',[1 35],{'0','1','4','12'});
if isempty(answer)
    return
end
values = str2double(answer);

% The file that is shown, in the folder that is open
session = data.session;
session.general.basePath = UI.data.basepath;
if UI.settings.plotStyle == 4
    file = 'lfp';
else
    file = 'dat';
end

try
    bandPower = ce.lfp.bandPower(session,'interval',values(1:2),'band',values(3:4),'file',file);
catch exception
    msgbox(exception.message,'NeuroScope2','warn');
    return
end
ce.lfp.bandPowerFigure(bandPower,session);
