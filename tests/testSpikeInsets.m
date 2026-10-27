function tests=testSpikeInsets
tests=functiontests(localfunctions);
end

function testLegacyPcaCoefficientsMatchIndependentWaveformReference(t)
original=rng; restore=onCleanup(@() rng(original)); %#ok<NASGU>
rng(17); samples=randn(1000,4); sr=20000; indices=[100;250;500;800];
raster=struct('times',indices/sr,'idx',indices,'channel',[4;2;4;2]); channels=[4 2];
features=zeros(64,4);
for k=1:4
    waveform=samples(indices(k)-15:indices(k)+16,channels);
    features(:,k)=waveform(:);
end
expected=pca(features,'NumComponents',2);
actual=ce.processing.spikeWaveformPCA(samples,raster,sr,.05,channels);
verifyEqual(t,actual,expected,'AbsTol',1e-12);
% The original returns coefficients per spike, not scores per sample.
verifySize(t,actual,[4 2]);
end

function testAmplitudeReferenceAndCompleteWindowBounds(t)
sr=10000; samples=reshape(sin(1:1200),400,3)*37;
indices=[100;210;300]; channels=[3;1;3];
raster=struct('times',indices/sr,'channel',channels);
[counts,centers,amplitudes]=ce.processing.spikeAmplitudeDistribution(samples,raster,sr,.04,.001);
expected=[];
for channel=[1 3]
    for index=reshape(indices(channels==channel),1,[])
        waveform=samples(index-9:index+10,channel);
        expected(end+1)=max(waveform)-min(waveform); %#ok<AGROW>
    end
end
edges=linspace(0,ceil(max(expected)/10)*10,20);
verifyEqual(t,amplitudes,expected,'AbsTol',1e-12);
verifyEqual(t,counts,histcounts(expected,edges));
verifyEqual(t,centers,edges(1:end-1)+diff(edges(1:2))/2);
% A truncated recording must not index beyond the samples actually loaded.
raster.times=[.0005;.01;.0395]; raster.channel=[1;1;1];
[counts,~,amplitudes]=ce.processing.spikeAmplitudeDistribution(samples(1:200,:),raster,sr,.04,.001);
verifyEqual(t,sum(counts),1); verifyNumElements(t,amplitudes,1);
end

function testFlatSparseAndShortWaveforms(t)
samples=zeros(400,2); sr=10000;
raster=struct('times',[.01;.02],'idx',[100;200],'channel',[1;2]);
[counts,centers,amplitudes]=ce.processing.spikeAmplitudeDistribution(samples,raster,sr,.04,.001);
verifyEqual(t,amplitudes,[0 0]); verifyEqual(t,sum(counts),2); verifyTrue(t,all(diff(centers)>0));
value=ce.processing.spikeWaveformPCA(samples,raster,sr,.04,[1 2]);
verifySize(t,value,[2 2]); verifyTrue(t,all(isfinite(value(:))));
verifyEmpty(t,ce.processing.spikeWaveformPCA(samples,raster,sr,.04,1));
verifyEmpty(t,ce.processing.spikeWaveformPCA(samples(1:50,:),raster,sr,.04,[1 2]));
verifyEmpty(t,ce.processing.spikeAmplitudeDistribution(samples,raster,100,.04,.0008));
end

function testPcaSourcesRetainCoefficientsAndClearStaleLayer(t)
[f,trace,c]=canvas; %#ok<ASGLU>
v=ce.ui.neuroscope.SpikePcaInset(f,trace); coefficients={[2 5;4 5;3 5],[10 20;30 40]};
v.refresh(coefficients,[.5 .5 1;1 1 1],[.4 .3]); points=v.Points;
verifyEqual(t,v.Coefficients,coefficients); verifyEqual(t,points(1).XData,[0 1 .5]);
verifyEqual(t,points(1).YData,[.5 .5 .5]);
v.refresh({[],coefficients{2}},[.5 .5 1;1 1 1],[.4 .3]);
verifyEqual(t,v.Points,points); verifyTrue(t,all(isnan(points(1).XData)));
v.refresh({[],[]},ones(2,3),[.4 .3]); verifyNotEmpty(t,v.Status.String);
verifyEqual(t,v.Axes.XLim,[0 1]); verifyEqual(t,v.Axes.YLim,[0 1]);
end

function testAmplitudeKeepsNativeCoordinatesAndReusesCurve(t)
[f,trace,c]=canvas; %#ok<ASGLU>
v=ce.ui.neuroscope.SpikeAmplitudeInset(f,trace);
v.refresh([1 5 2],[10 20 30],[1 1 1],[.4 .3],'uV'); curve=v.Curve;
verifyEqual(t,curve.XData,[10 20 30]); verifyEqual(t,curve.YData,[1 5 2]);
trace.XLim=[0 100]; v.refresh([],[],[1 1 1],[.4 .3],'uV');
verifyEqual(t,v.Curve,curve); verifyEmpty(t,curve.XData); verifyNotEmpty(t,v.Status.String);
verifyEqual(t,v.Axes.YLim,[0 1]);
end

function testCountPhysicalIdentitySelectionAndEmptyWindow(t)
[f,trace,c]=canvas; %#ok<ASGLU>
picked=[]; v=ce.ui.neuroscope.SpikeCountInset(f,trace,@select);
v.refresh([2 0 4 9 3],{[5 2],[4 1]},[1 0 0;0 1 0],[.4 .3]); points=v.Points;
points(1).ButtonDownFcn(points(1),struct('IntersectionPoint',[1 3 0]));
verifyEqual(t,picked,5); verifyEqual(t,v.Selection.XData,1);
verifyEqual(t,v.Status.String,'Ch 5: 3 spikes | highlighted');
points(1).ButtonDownFcn(points(1),struct('IntersectionPoint',[1 3 0])); verifyEmpty(t,picked);
v.selectChannel(4,false); v.Selection.ButtonDownFcn([],[]); verifyEmpty(t,picked);
v.selectChannel(4,false); v.refresh(zeros(1,5),{[4 1],[5 2]},[1 0 0;0 1 0],[.4 .3]);
verifyEqual(t,v.Points,points); verifyEqual(t,v.Selection.XData,1); verifyEqual(t,v.Selection.YData,0);
verifyEqual(t,v.Axes.YLim,[0 1]);
v.selectChannel(3,false); verifyTrue(t,contains(v.Status.String,'hidden'));
    function select(channel), picked=channel; end
end

function testMatrixIdentityScaleAndTraceIsolation(t)
[f,trace,c]=canvas; %#ok<ASGLU>
traceMap=gray(20); colormap(trace,traceMap); caxis(trace,[-4 4]);
v=ce.ui.neuroscope.SpikeMatrixInset(f,trace);
counts=[3 8 0;7 2 0]; ids=[4 5 0;1 2 3];
v.refresh(counts,ids,[.4 .3]); im=v.Image;
verifyEqual(t,im.CData,counts); verifyEqual(t,im.UserData,ids);
verifyEqual(t,im.AlphaData,double(counts>0)); verifyEqual(t,v.Axes.YDir,'normal');
verifyEqual(t,v.Axes.CLim,[0 8]); verifyEqual(t,trace.CLim,[-4 4]); verifyEqual(t,colormap(trace),traceMap);
delete(trace.Children); v.refresh(zeros(2,3),ids,[.4 .3]);
verifyEqual(t,v.Image,im); verifyEqual(t,v.Axes.CLim,[0 1]); verifyNotEmpty(t,v.Status.String);
end

function testAllInsetLifetimesAndResize(t)
[f,trace,c]=canvas; %#ok<ASGLU>
views={ce.ui.neuroscope.SpikePcaInset(f,trace),ce.ui.neuroscope.SpikeAmplitudeInset(f,trace), ...
    ce.ui.neuroscope.SpikeCountInset(f,trace,@(~) []),ce.ui.neuroscope.SpikeMatrixInset(f,trace)};
panels=gobjects(1,4); axesHandles=gobjects(1,4);
for k=1:4
    v=views{k}; v.setRelativeSize(.5,.4); trace.Position=[.1 .1 .7 .6]; v.resize();
    box=getpixelposition(v.Panel); bounds=getpixelposition(trace);
    verifyGreaterThanOrEqual(t,box(1),bounds(1)); verifyLessThanOrEqual(t,box(1)+box(3),bounds(1)+bounds(3));
    v.hide(); verifyEqual(t,char(v.Background.Visible),'off');
    panels(k)=v.Panel; axesHandles(k)=v.Axes;
end
delete(trace);
verifyFalse(t,any(isgraphics(panels))); verifyFalse(t,any(isgraphics(axesHandles)));
for k=1:4, verifyFalse(t,isvalid(views{k})); end
end

function [f,trace,cleanup]=canvas
f=figure('Visible','off','Position',[50 50 900 650]); cleanup=onCleanup(@() delete(f));
parent=uipanel(f); trace=axes(parent); plot(trace,1:10);
end
