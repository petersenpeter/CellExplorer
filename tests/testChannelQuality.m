function tests=testChannelQuality
tests=functiontests(localfunctions);
end
function setup(t)
t.TestData.path=path; addpath(fileparts(fileparts(mfilename('fullpath'))));
t.TestData.owner=figure('Visible','off');
end
function teardown(t)
if isgraphics(t.TestData.owner), delete(t.TestData.owner); end
path(t.TestData.path);
end
function testNumericalReferenceAndMissingSamples(t)
values=[-3 5 NaN NaN;4 5 Inf 7;0 5 -Inf NaN];
s=ce.processing.channelQuality(values);
verifyEqual(t,s.channel,(1:4)');
verifyEqual(t,s.rms([1 2 4]),[sqrt(25/3);5;7],'AbsTol',1e-14);
verifyEqual(t,s.peakToPeak([1 2 4]),[7;0;0]);
verifyTrue(t,isnan(s.rms(3))); verifyTrue(t,isnan(s.peakToPeak(3)));
verifyEqual(t,s.missingCount,[0;0;3;2]);
verifyEqual(t,s.missingPercent,[0;0;100;200/3],'AbsTol',1e-13);
verifyEqual(t,s.constant,[false;true;false;false]);
end
function testEmptyZeroAndExtremeAmplitudes(t)
s=ce.processing.channelQuality(zeros(0,3)); verifyTrue(t,all(isnan(s.rms))); verifyFalse(t,any(s.constant));
s=ce.processing.channelQuality([0 1e200 1e-200;0 -1e200 -1e-200]);
verifyEqual(t,s.rms,[0;1e200;1e-200],'RelTol',1e-14); verifyEqual(t,s.constant,[true;false;false]);
end
function testSortingAndMapSelectionPreservePhysicalChannel(t)
selected=[]; view=ce.ui.neuroscope.ChannelQualityView(t.TestData.owner,@choose,10);
view.refresh([1 9 NaN;1 -9 Inf],1,'Raw test',struct('x',[0;20;40],'y',[1;1;1]),[1 3]);
view.Sort.Value=2; view.Direction.Value=2; view.Sort.Callback([],[]);
verifyEqual(t,view.RowChannels,[2;1;3]);
view.Table.CellSelectionCallback([],struct('Indices',[1 3])); verifyEqual(t,selected,2);
verifyTrue(t,contains(view.Status.String,'hidden'));
view.MissingPoints.ButtonDownFcn(view.MissingPoints,struct('IntersectionPoint',[40 1 0]));
verifyEqual(t,selected,3); verifyEqual(t,view.Selection.XData,40);
view.MissingPoints.ButtonDownFcn(view.MissingPoints,struct('IntersectionPoint',[40 1 0]));
verifyEmpty(t,selected); verifyEmpty(t,view.SelectedChannel); verifyTrue(t,isnan(view.Selection.XData));
view.selectChannel(3,false); view.selectChannel(3,false); verifyEqual(t,view.SelectedChannel,3);
view.Metric.Value=3; view.Metric.Callback([],[]); verifyEqual(t,view.Points.CData(:),[0;0;100]);
verifyEqual(t,view.Axes.CLim,[0 100]);
view.Direction.Value=1; view.Sort.Callback([],[]); verifyEqual(t,view.RowChannels,[1;2;3]);
    function choose(channel), selected=channel; end
end
function testCacheMetadataRefreshAndMissingCoordinates(t)
view=ce.ui.neuroscope.ChannelQualityView(t.TestData.owner,@(~) [],10);
values=reshape(1:12,4,3);
view.refresh(values,1,'Raw',struct,1:3); verifyEqual(t,view.Computations,1);
points=view.Points; view.refresh(values,1,'Filtered display',struct('x',[0 1],'y',[2 NaN]),1);
verifyEqual(t,view.Computations,1); verifyEqual(t,view.Points,points); verifyEqual(t,view.Points.UserData,1);
view.refresh(values*2,2,'Gain changed',struct,1); verifyEqual(t,view.Computations,2);
verifyEqual(t,view.Statistics.rms,sqrt(mean((values*2).^2))','AbsTol',1e-14);
view.selectChannel(3); view.clear('Unavailable'); verifyEmpty(t,view.Statistics); verifyEmpty(t,view.SelectedChannel);
view.refresh(values,2,'Reopened',struct,1); verifyEqual(t,view.Computations,3);
end
function testOwnerAndManualCloseCleanup(t)
selected=99; view=ce.ui.neuroscope.ChannelQualityView(t.TestData.owner,@choose,10); fig=view.Figure;
fig.CloseRequestFcn([],[]); verifyFalse(t,isvalid(view)); verifyEmpty(t,selected); verifyFalse(t,isgraphics(fig));
view=ce.ui.neuroscope.ChannelQualityView(t.TestData.owner,@choose,10);
delete(view.Figure); verifyFalse(t,isvalid(view));
view=ce.ui.neuroscope.ChannelQualityView(t.TestData.owner,@choose,10); fig=view.Figure;
delete(t.TestData.owner); verifyFalse(t,isvalid(view)); verifyFalse(t,isgraphics(fig));
    function choose(channel), selected=channel; end
end
