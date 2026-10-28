function waveform_metrics = calc_waveform_metrics(spikes,sr_in,varargin)
% Extracts waveform metrics
    %
    % INPUT:
    % spikes structure
    %   .filtWaveform : Waveforms (in µV; cell-array [1x nCells])
    % 	.timeWaveform : Time axis (in ms; cell-array [1x nCells])
    %
    % OUTPUT:
    % waveform_metrics
    % Metrics for the waveforms: peaktoTrough, troughtoPeak,
    % derivative_TroughtoPeak, peakA, peakB, ab_ratio, trough
    
    % By Peter Petersen
    % petersen.peter@gmail.com
    
% Compatibility entry point; implementation: ce.metrics.calc_waveform_metrics.
% Compatibility entry point. Implementation: ce.metrics.computeWaveformMetrics.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = spikes; end
if nargin >= 2, ceArgs{end+1} = sr_in; end
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.metrics.computeWaveformMetrics(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.metrics.computeWaveformMetrics(ceArgs{:});
    if nargout >= 1, waveform_metrics = ceOutputs{1}; end
end
end
