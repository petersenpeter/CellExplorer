function tests=testOverviewLanes
tests=functiontests(localfunctions);
end
function setup(t)
t.TestData.path=path; addpath(fileparts(fileparts(mfilename('fullpath'))));
t.TestData.figure=figure('Visible','off'); t.TestData.axes=axes('Parent',t.TestData.figure);
end
function teardown(t)
delete(t.TestData.figure); path(t.TestData.path);
end
function testLoadedAnnotationsAndEditsRemainDistinct(t)
event=struct('timestamps',[1 2;4 5],'peaks',[1.5;4.5], ...
    'added',[2.2;2.7],'added_intervals',[3 3.5],'flagged',[2 NaN 0 1.2 99]);
states=struct('ints',struct('Rest',[0 1;5 6],'Run',[2 4]),'idx',struct);
before=event; lanes=ce.ui.neuroscope.overviewLanes(struct('ripples',event),states);
verifyEqual(t,{lanes.Name},{'Events: ripples','Added: ripples','Flags: ripples','State: Rest','State: Run'});
verifyEqual(t,lanes(1).Targets,[1.5;4.5]);
verifyEqual(t,lanes(2).Intervals,[2.2 2.2;2.7 2.7;3 3.5]);
verifyEqual(t,lanes(3).Intervals,[4 5]); verifyEqual(t,lanes(3).Targets,4.5);
colored=ce.ui.neuroscope.overviewLanes(struct,states,@hsv);
verifyEqual(t,vertcat(colored.Color),hsv(2));
verifyEqual(t,event,before);
end
function testUnsupportedMetadataAndTimestampOnlyEvents(t)
events=struct('points',struct('time',[1 3]),'empty',struct('foo',1), ...
    'bad',struct('timestamps',{{'bad'}},'peaks','text'),'other','bad');
states=struct('idx',struct('timestamps',[1 2],'states',[1 2]),'processinginfo',struct);
lanes=ce.ui.neuroscope.overviewLanes(events,states);
verifyEqual(t,numel(lanes),1); verifyEqual(t,lanes.Intervals,[1 1;3 3]);
end
function testInvalidRowsClippedAndNavigationUsesOriginalTargets(t)
events=struct('r',struct('timestamps',[-1 .5;2 3;4 3;NaN 5;8 9],'peaks',[.1;2.5;3.5;4;8.5]));
lanes=ce.ui.neuroscope.overviewLanes(events,struct); before=lanes; selected=[];
view=ce.ui.neuroscope.RecordingOverview(t.TestData.axes,@jump);
view.setWindow(0,1,6); view.setLanes(lanes);
verifyEqual(t,view.Lanes.Intervals,[0 .5;2 3]); verifyEqual(t,lanes,before);
view.jumpLane(1,2.9); verifyEqual(t,selected,2.5);
view.jumpLane(1,5); verifyEqual(t,selected,2.5);
view.setWindow(0,1,2.2); verifyEqual(t,view.Lanes.Intervals,[0 .5;2 2.2]);
view.jumpLane(1,2.1); verifyEqual(t,selected,2); % Target beyond recording falls back to onset.
    function jump(time), selected=time; end
end
function testSparseGapsGraphicsReuseAndRecovery(t)
lanes=ce.ui.neuroscope.overviewLanes(struct,struct('Rest',[.5 1;4 5]));
view=ce.ui.neuroscope.RecordingOverview(t.TestData.axes,@(~) []);
view.setWindow(0,1,6); view.setLanes(lanes);
verifyEqual(t,view.PreferredHeight,91); verifyFalse(t,view.Aggregated);
verifyEqual(t,view.LaneGraphics.XData,[.5 4;1 5;1 5;.5 4]);
verifyEqual(t,view.Window.YData(:)',[-1 -1 1 1]);
handle=view.LaneGraphics; count=numel(t.TestData.axes.Children);
for k=1:25, view.setWindow(k/10,1,6); end
verifyEqual(t,view.LaneGraphics,handle); verifyEqual(t,numel(t.TestData.axes.Children),count);
delete(handle); view.setWindow(0,1,6); verifyTrue(t,isgraphics(view.LaneGraphics));
delete(t.TestData.axes.Children); view.setWindow(0,1,6);
verifyEqual(t,numel(t.TestData.axes.Children),count);
view.setLanes(lanes([])); view.setWindow(0,1,6);
verifyEqual(t,view.PreferredHeight,65); verifyEmpty(t,view.LaneGraphics);
verifyEqual(t,t.TestData.axes.YLim,[0 1]); verifyEqual(t,numel(t.TestData.axes.Children),3);
end
function testDenseGeometryBoundedWithExactNavigation(t)
times=linspace(1,2,100001)'; selected=[];
lanes=ce.ui.neuroscope.overviewLanes(struct('dense',struct('time',times)),struct);
view=ce.ui.neuroscope.RecordingOverview(t.TestData.axes,@jump);
view.setWindow(0,1,10); view.setLanes(lanes);
verifyTrue(t,view.Aggregated); verifyLessThanOrEqual(t,numel(view.LaneGraphics.XData),4096);
verifyEqual(t,numel(view.Lanes.Targets),numel(times));
view.jumpLane(1,times(50123)); verifyEqual(t,selected,times(50123));
verifyLessThan(t,max(view.LaneGraphics.XData(:)),2.02); % Empty time stays empty.
    function jump(time), selected=time; end
end
function testZeroDurationAndOutOfRangeLanes(t)
lanes=ce.ui.neuroscope.overviewLanes(struct,struct('Outside',[8 9],'Inside',[1 2]));
view=ce.ui.neuroscope.RecordingOverview(t.TestData.axes,@(~) []);
view.setLanes(lanes); verifyEmpty(t,view.Lanes);
view.setWindow(0,1,6); verifyEqual(t,{view.Lanes.Name},{'State: Inside'});
view.setWindow(0,1,0); verifyEmpty(t,view.Lanes); verifyEqual(t,view.PreferredHeight,65);
end
