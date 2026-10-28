function data_out = loadIntanAnalog(varargin)
% % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % %
% Loads analog intan files into CellExplorer data containers
% Part of CellExplorer
%
% Example calls:
% temperature = loadIntanAnalog('session',session,'dataName','temperature','data_source_type','adc','container_type','timeseries','processing','thermistor') % Loads temperature data from a thermistor
% wheel = loadIntanAnalog('session',session,'dataName','WheelPosition','data_source_type','adc','container_type','behavior','processing','wheel_position','downsample_samples',200); Loads wheel data

% By Peter Petersen
% % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % % %

% Handling inputs
% Compatibility entry point. Implementation: ce.ui.imports.importIntanAnalog.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.ui.imports.importIntanAnalog(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.ui.imports.importIntanAnalog(ceArgs{:});
    if nargout >= 1, data_out = ceOutputs{1}; end
end
end
