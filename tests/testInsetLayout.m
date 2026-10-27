function tests=testInsetLayout
tests=functiontests(localfunctions);
end
function testAllCountsAndNarrowViewports(t)
for bounds={[10 20 1200 800],[10 20 400 900],[0 0 20 20]}
    b=bounds{1};
    for n=1:6
        boxes=ce.ui.neuroscope.insetLayout(b,repmat([380 260],n,1));
        verifyTrue(t,all(boxes(:,1)>=b(1) & boxes(:,2)>=b(2)));
        verifyTrue(t,all(boxes(:,1)+boxes(:,3)<=b(1)+b(3)+eps(2*b(3))));
        verifyTrue(t,all(boxes(:,2)+boxes(:,4)<=b(2)+b(4)+eps(2*b(4))));
        for i=1:n
            for j=i+1:n
                overlap=min(boxes(i,1:2)+boxes(i,3:4),boxes(j,1:2)+boxes(j,3:4))-max(boxes(i,1:2),boxes(j,1:2));
                verifyTrue(t,any(overlap<=0));
            end
        end
    end
end
end
function testActiveInsetsReflowAndReleaseRegistry(t)
f=figure('Visible','off','Position',[100 100 900 700]); cleanup=onCleanup(@() delete(f)); %#ok<NASGU>
a=axes(f); first=ce.ui.neuroscope.RmsInset(f,a,@(~) []); second=ce.ui.neuroscope.SpikeMatrixInset(f,a);
first.refresh(1:4,{1:4},[0 1 1],[.5 .5]); original=first.Panel.Position;
second.refresh([1 2;3 4],[1 2;3 4],[.5 .5]);
p=first.Panel.Position; q=second.Panel.Position;
verifyTrue(t,any(min(p(1:2)+p(3:4),q(1:2)+q(3:4))-max(p(1:2),q(1:2))<=0));
second.hide(); verifyEqual(t,first.Panel.Position,original,'AbsTol',1e-10);
second.refresh([1 2;3 4],[1 2;3 4],[.5 .5]); delete(second);
verifyEqual(t,first.Panel.Position,original,'AbsTol',1e-10);
verifyNumElements(t,getappdata(a,'ceInsetViews'),1);
delete(a); verifyFalse(t,isvalid(first));
end

function testExportIncludesInsetWithoutMutatingLiveView(t)
f=figure('Visible','off','Position',[100 100 600 400]); cleanup=onCleanup(@() delete(f)); %#ok<NASGU>
a=axes(f); a.Color='k'; plot(a,1:10,'Color','c'); a.Color='k';
v=ce.ui.neuroscope.SpikeMatrixInset(f,a); v.refresh([1 2;3 4],[1 2;3 4],[.5 .5]);
file=[tempname,'.png']; remove=onCleanup(@() delete(file)); %#ok<NASGU>
before=[a.Position v.Panel.Position v.Axes.Position];
ce.ui.neuroscope.exportTraceView(a,file);
info=imfinfo(file); verifyGreaterThan(t,info.Width,300); verifyGreaterThan(t,info.Height,200);
verifyEqual(t,[a.Position v.Panel.Position v.Axes.Position],before);
verifyTrue(t,isvalid(v)); verifyEqual(t,char(f.Visible),'off');
image=imread(file); yellow=image(:,:,1)>150 & image(:,:,2)>100 & image(:,:,3)<80;
verifyTrue(t,any(yellow(:)),'The inset colormap must be present in the exported image.');
pdf=[tempname,'.pdf']; removePdf=onCleanup(@() delete(pdf)); %#ok<NASGU>
ce.ui.neuroscope.exportTraceView(a,pdf); info=dir(pdf); verifyGreaterThan(t,info.bytes,1000);
end
