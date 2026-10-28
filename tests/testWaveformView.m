function tests = testWaveformView
tests = functiontests(localfunctions);
end

function setup(t)
t.TestData.visibility = get(groot,'DefaultFigureVisible');
set(groot,'DefaultFigureVisible','off');
t.TestData.other = figure('Visible','off');
t.TestData.params = struct('saveSummaryFigure',false);
end

function teardown(t)
delete(findall(groot,'Tag','ceWaveformExtraction'));
if isgraphics(t.TestData.other), delete(t.TestData.other); end
set(groot,'DefaultFigureVisible',t.TestData.visibility);
end

function testAbortOnlyClosesOwnedIncompleteView(t)
view = ce.ui.waveforms.ExtractionView(tempdir,'synthetic',t.TestData.params);
view.abort(); view.abort();
verifyFalse(t,isgraphics(view.Figure));
verifyTrue(t,isgraphics(t.TestData.other));
end

function testCompletedPreviewStaysOpen(t)
view = ce.ui.waveforms.ExtractionView(tempdir,'synthetic',t.TestData.params);
view.finish(3,12); view.abort();
verifyTrue(t,view.Completed); verifyTrue(t,isgraphics(view.Figure));
verifyTrue(t,contains(view.Figure.Name,'3 cells processed'));
end

function testClosedViewCancelsAtUpdate(t)
view = ce.ui.waveforms.ExtractionView(tempdir,'synthetic',t.TestData.params);
delete(view.Figure);
try
    view.update([],1,[],[],[]);
    verifyFail(t,'Closed view must cancel the operation.');
catch exception
    verifyTrue(t,contains(exception.message,'canceled by user'));
end
view.abort();
verifyTrue(t,isgraphics(t.TestData.other));
end
