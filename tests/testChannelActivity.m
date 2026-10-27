function tests=testChannelActivity
tests=functiontests(localfunctions);
end
function testThetaPowerSeparatesFrequencyAndAmplitude(t)
sr=1000; time=(0:1999)'/sr;
samples=[3*sin(2*pi*8*time),6*sin(2*pi*8*time),10*sin(2*pi*80*time),ones(size(time))*100];
r=ce.processing.channelActivity(samples,sr,2);
verifyEqual(t,r.values,[4.5;18;0;0],'AbsTol',1e-10);
r=ce.processing.channelActivity(samples(1:100,:),sr,2); verifyTrue(t,all(isnan(r.values))); verifyTrue(t,contains(r.message,'three cycles'));
end
function testSpikeBandAndThresholdRate(t)
sr=10000; time=(0:9999)'/sr;
samples=[100*sin(2*pi*1000*time),zeros(size(time)),5*sin(2*pi*8*time)];
r=ce.processing.channelActivity(samples,sr,3); verifyEqual(t,r.values,[100/sqrt(2);0;0],'AbsTol',1e-9);
% Independent direct filtered-excursion reference, including boundary trimming.
r=ce.processing.channelActivity(samples,sr,1,50);
[b,a]=butter(3,[300 3000]/(sr/2),'bandpass'); x=filtfilt(b,a,samples(:,1));
index=find(diff(x<-50)==1)+1; index=index(index>100 & index<=9900);
accepted=index(1); for k=2:numel(index), if index(k)-accepted(end)>=10, accepted(end+1)=index(k); end; end %#ok<AGROW>
verifyEqual(t,r.values,[numel(accepted)/.98;0;0],'AbsTol',1e-12);
verifyGreaterThan(t,r.values(1),500); verifyEqual(t,r.usableDuration,.98);
high=ce.processing.channelActivity(samples,sr,1,200); verifyEqual(t,high.values,zeros(3,1));
end
function testUnavailableAndMissingAreNotZeroActivity(t)
x=zeros(100,3); x(50,2)=nan; x(30,3)=inf;
r=ce.processing.channelActivity(x,10000,1); verifyTrue(t,all(isnan(r.values)));
r=ce.processing.channelActivity(zeros(2000,2),1250,1); verifyTrue(t,all(isnan(r.values))); verifyTrue(t,contains(r.message,'6000'));
x=zeros(10000,3); x(50,2)=nan; x(30,3)=inf;
for mode=[1 2 3]
    r=ce.processing.channelActivity(x,10000,mode); verifyEqual(t,r.values(1),0); verifyTrue(t,all(isnan(r.values(2:3))));
end
r=ce.processing.channelActivity(x,10000,6); verifyEqual(t,r.values,[0;.01;.01]);
r=ce.processing.channelActivity([3 nan;4 5],100,4); verifyEqual(t,r.values,[sqrt(12.5);5]);
r=ce.processing.channelActivity([3 nan;4 5],100,5); verifyEqual(t,r.values,[1;0]);
end
function testInsetSelectionCacheAndLockedScale(t)
owner=figure('Visible','off','Position',[100 100 1000 650]); cleanup=onCleanup(@() delete(owner)); %#ok<NASGU>
trace=axes(owner); selected=[]; inset=ce.ui.neuroscope.ChannelActivityInset(owner,trace,@choose);
coords=struct('x',[0 nan 20 40],'y',[0 0 10 0]); x=repmat([1 2 3 4],100,1);
inset.refresh(x,1,100,4,50,coords,[1 3],true,'test');
verifyEqual(t,inset.Points.UserData,[1;3;4]); limits=inset.Axes.CLim;
inset.Points.ButtonDownFcn(inset.Points,struct('IntersectionPoint',[20 10 0])); verifyEqual(t,selected,3);
inset.Points.ButtonDownFcn(inset.Points,struct('IntersectionPoint',[20 10 0]));
verifyEmpty(t,selected); verifyEmpty(t,inset.SelectedChannel); verifyEmpty(t,inset.Status.String); verifyTrue(t,isnan(inset.Selection.XData));
inset.selectChannel(3,false); inset.selectChannel(3,false); verifyEqual(t,inset.SelectedChannel,3);
inset.refresh(x,1,100,4,50,coords,1:4,true,'test'); verifyEqual(t,inset.Computations,1);
inset.refresh(x*2,2,100,4,50,coords,1:4,true,'test'); verifyEqual(t,inset.Computations,2); verifyEqual(t,inset.Axes.CLim,limits);
verifyEqual(t,inset.SelectedChannel,3);
inset.refresh(x*2,2,100,4,50,coords,1:4,false,'test'); verifyGreaterThan(t,inset.Axes.CLim(2),limits(2));
inset.refresh(x,3,100,4,50,struct,1:4,false,'test'); verifyEqual(t,inset.Points.UserData,(1:4)');
verifyTrue(t,contains(inset.Panel.UserData.layout,'no coordinates'));
verifyEqual(t,inset.Background.FaceAlpha,.8); verifyEqual(t,inset.Background.FaceColor,[0 0 0]);
verifyEmpty(t,inset.Axes.XLabel.String); verifyEqual(t,inset.Status.String,'Ch 3: 3 | highlighted');
inset.hide(); verifyEqual(t,char(inset.Points.Visible),'off'); verifyEqual(t,char(inset.Background.Visible),'off');
inset.clear(); verifyEmpty(t,inset.Result); verifyEmpty(t,inset.SelectedChannel); verifyEqual(t,char(inset.Panel.Visible),'off');
delete(trace); verifyFalse(t,isvalid(inset));
    function choose(channel), selected=channel; end
end
function testDetectionPolarity(t)
sr=10000; x=zeros(sr,1); x(1000:1000:9000)=-500;
negative=ce.processing.channelActivity(x,sr,1,100,'negative');
positive=ce.processing.channelActivity(x,sr,1,100,'positive');
inverted=ce.processing.channelActivity(-x,sr,1,100,'positive');
both=ce.processing.channelActivity(x,sr,1,100,'both');
verifyGreaterThan(t,negative.values,positive.values);
verifyEqual(t,negative.values,inverted.values);
verifyGreaterThanOrEqual(t,both.values,negative.values);
end

function testPaletteSwitchPreservesDataSelectionAndLockedScale(t)
owner=figure('Visible','off'); cleanup=onCleanup(@() delete(owner)); %#ok<NASGU>
inset=ce.ui.neuroscope.ChannelActivityInset(owner,axes(owner),@(~) []);
x=repmat([1 3 8],100,1);
inset.refresh(x,1,100,4,50,struct,1:3,true,'test'); inset.selectChannel(2);
points=inset.Points; result=inset.Result; limits=inset.Axes.CLim; previous=colormap(inset.Axes);
for choice=2:5
    inset.setPalette(choice); current=colormap(inset.Axes);
    verifyFalse(t,isequal(current,previous)); verifyEqual(t,size(current),[256 3]);
    verifyTrue(t,all(isfinite(current(:)) & current(:)>=0 & current(:)<=1));
    verifyEqual(t,inset.Result,result); verifyEqual(t,inset.Computations,1);
    verifyEqual(t,inset.Axes.CLim,limits); verifyEqual(t,inset.Points,points);
    verifyEqual(t,inset.SelectedChannel,2); previous=current;
end
inset.refresh(x*2,2,100,4,50,struct,1:3,true,'next');
verifyEqual(t,inset.Axes.CLim,limits); verifyEqual(t,inset.Palette,5); verifyEqual(t,colormap(inset.Axes),previous);
end
