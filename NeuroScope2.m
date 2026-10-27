function NeuroScope2(varargin)
% % % % % % % % % % % % % % % % % % % % % % % % %
% NeuroScope2 is a visualizer for electrophysiological recordings. It was inspired by the original Neuroscope (http://neurosuite.sourceforge.net/)
% and made to mimic its features, but built upon Matlab and the data structure of CellExplorer, making it much easier to hack/customize, 
% and faster than the original NeuroScope. NeuroScope2 is part of CellExplorer - https://CellExplorer.org/
% Learn more at: https://cellexplorer.org/interface/neuroscope2/
%
% Major features:
% - Multiple plotting styles and colors, electrode groups, channel tags, highlight, filter and hide channels
% - Live trace analysis: filters, spike and event detection, single channel spectrogram, RMS-noise-plot, CSD and spike waveforms
% - Plot multiple data streams together (ephys + analog + digital signals)
% - Plot CellExplorer/Buzcode structures: spikes, cell metrics, events, timeseries, states, behavior, trials
%
% Example calls:
%    NeuroScope2
%    NeuroScope2('basepath',basepath)
%    NeuroScope2('session',session)
%    NeuroScope2('layoutPreferencesFile',file) % optional personal layout file
%    NeuroScope2('sidebarExtensions',{struct('id','myPanel','tab','analysis','build',@myBuilder)})
%
% By Peter Petersen
% % % % % % % % % % % % % % % % % % % % % % % % %

% Each session has an isolated controller. Switching prepares the next one
% before releasing the current controller; the host loop keeps stack depth fixed.
viewer=ce.ui.neuroscope.createViewer(varargin{:});
while ~isempty(viewer)
    cleanup=onCleanup(viewer.close);
    next=viewer.run();
    delete(cleanup);
    viewer=next;
end
end
