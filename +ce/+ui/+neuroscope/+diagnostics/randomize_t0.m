function randomize_t0(app)
%RANDOMIZE_T0 Move the window start to a random time in the recording.
%
% app: ce.ui.neuroscope.ViewerState of the viewer. Functions still nested in
% ce.ui.neuroscope.createViewer are called as app.fn.<name>.
	app.UI.t0 = rand(1)*(app.UI.t_total-app.UI.settings.windowDuration);
end
