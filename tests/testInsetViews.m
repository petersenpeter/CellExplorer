function tests=testInsetViews
tests=functiontests(localfunctions);
end
function testNativeValuesIdentityAndReuse(t)
f=figure('Visible','off'); cleanup=onCleanup(@() delete(f)); %#ok<NASGU>
parent=uipanel(f); trace=axes(parent); picked=[];
v=ce.ui.neuroscope.RmsInset(f,trace,@select);
values=[10 20 30 40 50]; groups={[5 2],[1 4]}; colors=[1 0 0;0 1 0];
v.refresh(values,groups,colors,[.4 .3]); points=v.Points;
verifyEqual(t,points(1).XData,[1 2]); verifyEqual(t,points(1).YData,[50 20]);
points(1).ButtonDownFcn(points(1),struct('IntersectionPoint',[2 20 0]));
verifyEqual(t,picked,2); verifyEqual(t,v.Selection.XData,2);
verifyEqual(t,v.Status.String,sprintf('Ch 2: 20 %sV | highlighted',char(181)));
points(1).ButtonDownFcn(points(1),struct('IntersectionPoint',[2 20 0]));
verifyEmpty(t,picked); verifyEmpty(t,v.SelectedChannel); verifyEmpty(t,v.Status.String); verifyTrue(t,isnan(v.Selection.XData));
v.selectChannel(2,false); v.selectChannel(2,false); verifyEqual(t,v.SelectedChannel,2);
verifyEqual(t,char(v.Selection.HitTest),'on'); verifyEqual(t,char(v.Selection.PickableParts),'visible');
v.Selection.ButtonDownFcn([],[]); verifyEmpty(t,v.SelectedChannel); verifyEmpty(t,picked);
v.selectChannel(2,false);
v.refresh(values+2,fliplr(groups),colors,[.4 .3]);
verifyEqual(t,v.Points,points); verifyEqual(t,v.Selection.XData,4); verifyEqual(t,v.Selection.YData,22);
v.selectChannel(3,false); verifyTrue(t,isnan(v.Selection.XData)); verifyTrue(t,contains(v.Status.String,'hidden'));
v.selectChannel([],false); verifyEmpty(t,v.Status.String);
v.refresh(zeros(1,5),groups,colors,[.4 .3]); verifyEqual(t,v.Axes.YLim,[0 1]);
v.clear(); verifyEmpty(t,v.Values); verifyEqual(t,char(v.Points(1).Visible),'off');
    function select(ch), picked=ch; end
end
function testTraceLimitsLayoutAndLifecycleAreIndependent(t)
f=figure('Visible','off','Position',[50 50 900 650]); cleanup=onCleanup(@() delete(f)); %#ok<NASGU>
parent=uipanel(f); trace=axes(parent); plot(trace,1:10);
v=ce.ui.neuroscope.RmsInset(f,trace,@(~) []); v.refresh([2 4],{[2 1]},[1 0 0],[.4 .3]);
limits=[v.Axes.XLim v.Axes.YLim]; points=v.Points;
trace.XLim=[3 7]; trace.YLim=[-10 10]; trace.Position=[.1 .1 .8 .75]; drawnow; v.resize();
verifyEqual(t,[v.Axes.XLim v.Axes.YLim],limits); verifyEqual(t,v.Points,points);
verifyEqual(t,v.Axes.Parent,trace.Parent); verifyEqual(t,v.Background.FaceAlpha,.6);
bounds=getpixelposition(trace); box=getpixelposition(v.Panel);
verifyGreaterThanOrEqual(t,box(1),bounds(1)); verifyLessThanOrEqual(t,box(1)+box(3),bounds(1)+bounds(3));
v.hide(); verifyEqual(t,char(v.Background.Visible),'off'); verifyEqual(t,char(v.UpperLabel.Visible),'off');
v.refresh([2 4],{[2 1]},[1 0 0],[.4 .3]); verifyEqual(t,char(v.UpperLabel.Visible),'on');
ax=v.Axes; panel=v.Panel; delete(trace); verifyFalse(t,isvalid(v)); verifyFalse(t,isgraphics(ax)); verifyFalse(t,isgraphics(panel));
end
