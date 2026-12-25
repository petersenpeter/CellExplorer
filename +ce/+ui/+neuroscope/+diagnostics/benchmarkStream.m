function benchmarkStream(app,~,~)
%BENCHMARKSTREAM Time plotting against channel count and window duration, with figures.
%
% app: ce.ui.neuroscope.ViewerState of the viewer. Functions still nested in
% ce.ui.neuroscope.createViewer are called as app.fn.<name>.
    ce.ui.neuroscope.diagnostics.benchmarkChannelCount(app,true)
    ce.ui.neuroscope.diagnostics.benchmarkDuration(app,true)
end
