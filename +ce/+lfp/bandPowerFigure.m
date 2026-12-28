function fig = bandPowerFigure(bandPower,session)
%BANDPOWERFIGURE Figure of the power in a frequency band on every channel.
%
%   power = ce.lfp.bandPower(session,'band',[4 12],'interval',[0 30]);
%   ce.lfp.bandPowerFigure(power,session)
%
% Two plots: the power on the channel coordinates, and the power with the
% channels in the order of the electrode groups. The map is above the profile
% when the channel layout is wider than tall (shanks side by side), and beside
% it when it is taller than wide (a long probe). Without channel coordinates in
% the session the profile is shown alone. Channels tagged Bad are marked and do
% not set the scales. Click in either plot to identify a channel.
%
%INPUT
%   bandPower   output of ce.lfp.bandPower
%   session     session struct: the electrode groups, channel coordinates and
%               channel tags are taken from it
%
%OUTPUT
%   fig         the figure

power_vals = reshape(bandPower.power,1,[]);
nChannels = numel(power_vals);
session_name = session.general.name;

% Channels in the order of the electrode groups
channel_order = [];
channel_group = [];
if isfield(session.extracellular, 'electrodeGroups') && isfield(session.extracellular.electrodeGroups, 'channels')
    groups = session.extracellular.electrodeGroups.channels;
    if isnumeric(groups)
        groups = {groups};
    end
    for iGroup = 1:numel(groups)
        channels = groups{iGroup}(:)';
        channels = channels(channels >= 1 & channels <= nChannels);
        channel_order = [channel_order, channels]; %#ok<AGROW>
        channel_group = [channel_group, iGroup * ones(1, numel(channels))]; %#ok<AGROW>
    end
end
if isempty(channel_order)
    channel_order = 1:nChannels;
    channel_group = ones(1, nChannels);
end
group_of_channel = nan(1, nChannels);
group_of_channel(channel_order) = channel_group;

% Channels tagged Bad are shown, but do not set the scales
bad_channels = [];
if isfield(session, 'channelTags') && isfield(session.channelTags, 'Bad')
    if isfield(session.channelTags.Bad, 'channels')
        bad_channels = session.channelTags.Bad.channels(:)';
    end
    if isfield(session.channelTags.Bad, 'electrodeGroups')
        bad_channels = [bad_channels, channel_order(ismember(channel_group, session.channelTags.Bad.electrodeGroups))];
    end
end
is_bad = ismember(1:nChannels, bad_channels);
if all(is_bad)
    power_max = max(power_vals);
else
    power_max = max(power_vals(~is_bad));
end
if ~(power_max > 0)
    power_max = 1;
end

color_line = [0.13 0.40 0.67];
color_bad = [0.55 0.55 0.55];
color_selected = [0.85 0.33 0.10];
power_unit = [char(181), 'V', char(178)];
power_label = ['Power (', power_unit, ')'];
description = sprintf('%g-%g Hz power, %g-%g s of %s', bandPower.band, bandPower.interval, bandPower.fileName);

% Channel coordinates
nCoords = 0;
if isfield(session.extracellular, 'chanCoords') && isfield(session.extracellular.chanCoords, 'x') && isfield(session.extracellular.chanCoords, 'y')
    nCoords = min([numel(session.extracellular.chanCoords.x), numel(session.extracellular.chanCoords.y), nChannels]);
end
plotData = struct();
plotData.hasCoords = nCoords > 0;

% Layout: the map above the profile when the channel layout is wider than tall
% (shanks side by side), beside it when it is taller than wide (a long probe)
if plotData.hasCoords
    x_coords = reshape(session.extracellular.chanCoords.x(1:nCoords), 1, []);
    y_coords = reshape(session.extracellular.chanCoords.y(1:nCoords), 1, []);
    x_range = max(x_coords) - min(x_coords);
    y_range = max(y_coords) - min(y_coords);
    if x_range > y_range
        fig_size = [1200 760];
        position_map = [0.07 0.61 0.84 0.28];
        position_profile = [0.07 0.09 0.84 0.36];
    elseif x_range < 0.3 * y_range
        fig_size = [1200 600];
        position_map = [0.06 0.12 0.17 0.76];
        position_profile = [0.36 0.12 0.61 0.76];
    else
        fig_size = [1200 600];
        position_map = [0.06 0.12 0.34 0.76];
        position_profile = [0.56 0.12 0.41 0.76];
    end
else
    fig_size = [1200 500];
    position_profile = [0.07 0.13 0.90 0.70];
end

fig = figure('Name', ['Band power across channels. Session: ', session_name], 'NumberTitle', 'off', 'Position', [50, 50, fig_size], 'visible', 'off');

% Power on the channel coordinates
if plotData.hasCoords
    ax1 = axes(fig, 'Position', position_map);
    hold(ax1, 'on');
    good = ~is_bad(1:nCoords);
    map_pixels = position_map(3:4) .* fig_size;

    % One hue from light to dark, and markers sized to the space a channel has
    marker_area = max(14, min(110, 0.25 * prod(map_pixels) / nCoords));
    if nCoords > 200
        marker_edge = 'none';
    else
        marker_edge = [0.65 0.65 0.65];
    end
    scatter(ax1, x_coords(good), y_coords(good), marker_area, power_vals(good), 'filled', 'MarkerEdgeColor', marker_edge, 'HitTest', 'off');
    if any(~good)
        plot(ax1, x_coords(~good), y_coords(~good), 'x', 'Color', color_bad, 'MarkerSize', 7, 'LineWidth', 1.2, 'HitTest', 'off');
    end
    colormap(ax1, interp1([0; 0.5; 1], [0.80 0.88 0.96; 0.36 0.60 0.82; 0.03 0.19 0.42], linspace(0, 1, 256)'));
    % The colours span the channels that are not tagged Bad
    color_limits = [min(power_vals(good)), max(power_vals(good))];
    if isempty(color_limits) || ~(color_limits(2) > color_limits(1))
        color_limits = [0 power_max];
    end
    set(ax1, 'CLim', color_limits);
    cb = colorbar(ax1);
    ylabel(cb, power_label);

    % Coordinates on the same scale when that fits the panel; otherwise the layout fills it
    x_pad = max(0.04 * x_range, 10);
    y_pad = max(0.04 * y_range, 10);
    fit = (max(x_range, eps) / max(y_range, eps)) / (map_pixels(1) / map_pixels(2));
    if fit > 0.4 && fit < 2.5
        axis(ax1, 'equal');
    end
    xlim(ax1, [min(x_coords) - x_pad, max(x_coords) + x_pad]);
    ylim(ax1, [min(y_coords) - y_pad, max(y_coords) + y_pad]);
    box(ax1, 'on');
    xlabel(ax1, ['X (', char(181), 'm)']);
    ylabel(ax1, ['Y (', char(181), 'm)']);
    plotData.hSelected1 = plot(ax1, nan, nan, 'o', 'Color', color_selected, 'MarkerSize', 14, 'LineWidth', 2, 'HitTest', 'off');
    plotData.x_coords = x_coords;
    plotData.y_coords = y_coords;
    plotData.coord_scale = [max(x_range, eps), max(y_range, eps)];
    plotData.ax1 = ax1;
    title(ax1, {session_name, description}, 'Interpreter', 'none');
    plotData.readout_heading = {};
else
    % Without coordinates the profile is the figure
    plotData.readout_heading = {[session_name, ': ', description]};
end

% Power in the order of the electrode groups
ax2 = axes(fig, 'Position', position_profile);
hold(ax2, 'on');
nOrdered = numel(channel_order);
ordered_power = power_vals(channel_order);
ordered_bad = is_bad(channel_order);
y_max = 1.05 * power_max;
nGroups = max(channel_group);
group_centers = zeros(1, nGroups);
for iGroup = 1:nGroups
    in_group = find(channel_group == iGroup);
    if isempty(in_group)
        continue
    end
    group_centers(iGroup) = mean(in_group);
    if in_group(1) > 1
        line(ax2, in_group(1) - [0.5 0.5], [0 y_max], 'Color', [0.85 0.85 0.85], 'HitTest', 'off', 'HandleVisibility', 'off');
    end
    % A line for each group, so that groups are not joined
    in_group = in_group(~ordered_bad(in_group));
    if nOrdered > 128
        plot(ax2, in_group, ordered_power(in_group), '-', 'Color', color_line, 'LineWidth', 1.5, 'HitTest', 'off');
    else
        plot(ax2, in_group, ordered_power(in_group), '-o', 'Color', color_line, 'LineWidth', 1.5, 'MarkerSize', 4, 'MarkerFaceColor', color_line, 'HitTest', 'off');
    end
end
if any(ordered_bad)
    plot(ax2, find(ordered_bad), zeros(1, sum(ordered_bad)), 'x', 'Color', color_bad, 'MarkerSize', 7, 'LineWidth', 1.2, 'HitTest', 'off', 'Clipping', 'off');
    bad_note = sprintf('   (%s tagged Bad, not on the scale)', char(215));
else
    bad_note = '';
end
xlim(ax2, [0.5, nOrdered + 0.5]);
ylim(ax2, [0 y_max]);
set(ax2, 'YGrid', 'on', 'TickDir', 'out');
if nGroups > 1
    shown = group_centers > 0;
    group_numbers = 1:nGroups;
    set(ax2, 'XTick', group_centers(shown), 'XTickLabel', group_numbers(shown), 'TickLength', [0 0]);
    xlabel(ax2, ['Electrode group', bad_note]);
else
    xlabel(ax2, ['Channels, in the order of the electrode group', bad_note]);
end
ylabel(ax2, power_label);
plotData.hSelected2 = plot(ax2, nan, nan, 'o', 'Color', color_selected, 'MarkerSize', 10, 'LineWidth', 2, 'HitTest', 'off', 'Clipping', 'off');
if plotData.hasCoords
    hint = 'Click a channel in either plot';
else
    hint = 'Click a channel';
end
plotData.hReadout = title(ax2, [plotData.readout_heading, {hint}], 'FontWeight', 'normal', 'Interpreter', 'none');

% For the click
plotData.ax2 = ax2;
plotData.power_vals = power_vals;
plotData.channel_order = channel_order;
plotData.group_of_channel = group_of_channel;
plotData.is_bad = is_bad;
plotData.y_max = y_max;
set(fig, 'UserData', plotData, 'WindowButtonDownFcn', @selectChannel);
movegui(fig, 'center'), set(fig, 'visible', 'on')
end


function selectChannel(src, ~)
% Marks the channel nearest to a click in either plot, and shows its power
plotData = get(src, 'UserData');
clicked_axes = get(src, 'CurrentAxes');
if isempty(plotData) || isempty(clicked_axes)
    return
end
point = get(clicked_axes, 'CurrentPoint');
if clicked_axes == plotData.ax2
    position = min(max(round(point(1,1)), 1), numel(plotData.channel_order));
    channel = plotData.channel_order(position);
elseif plotData.hasCoords && clicked_axes == plotData.ax1
    distance = ((plotData.x_coords - point(1,1)) / plotData.coord_scale(1)).^2 + ((plotData.y_coords - point(1,2)) / plotData.coord_scale(2)).^2;
    [~, channel] = min(distance);
else
    return
end

position = find(plotData.channel_order == channel, 1);
if ~isempty(position)
    if plotData.is_bad(channel)
        set(plotData.hSelected2, 'XData', position, 'YData', 0);
    else
        set(plotData.hSelected2, 'XData', position, 'YData', min(plotData.power_vals(channel), plotData.y_max));
    end
end
if plotData.hasCoords && channel <= numel(plotData.x_coords)
    set(plotData.hSelected1, 'XData', plotData.x_coords(channel), 'YData', plotData.y_coords(channel));
end

readout = sprintf('Channel %d', channel);
if ~isnan(plotData.group_of_channel(channel))
    readout = sprintf('%s, electrode group %d', readout, plotData.group_of_channel(channel));
end
readout = sprintf('%s: %.4g %sV%s', readout, plotData.power_vals(channel), char(181), char(178));
if plotData.is_bad(channel)
    readout = [readout, ' (tagged Bad)'];
end
set(plotData.hReadout, 'String', [plotData.readout_heading, {readout}]);
end
