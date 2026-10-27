function tests=testPopulationViewCache
tests=functiontests(localfunctions);
end
function setup(t)
t.TestData.path=path; addpath(fileparts(fileparts(mfilename('fullpath'))));
t.TestData.figure=figure('Visible','off'); t.TestData.axes=axes('Parent',t.TestData.figure);
end
function teardown(t)
delete(t.TestData.figure); path(t.TestData.path);
end
function testReuseRestoresLimitsAndRemovesTransientGraphics(t)
ax=t.TestData.axes; background=line(ax,[1 2],[3 4]); marker=line(ax,1,3);
key=struct('values',[1 2],'classes',[1 1],'ids',[9 42]);
cache=ce.ui.PopulationViewCache; cache.capture(key,ax); limits=ax.XLim;
hover=text(ax,1,3,'temporary'); ax.XLim=[-10 20];
verifyTrue(t,cache.restore(key,ax)); verifyFalse(t,isgraphics(hover));
verifyTrue(t,all(isgraphics([background marker]))); verifyEqual(t,ax.XLim,limits);
verifyEqual(t,cache.Hits,1); verifyEqual(t,cache.Builds,1);
end
function testSameCountsCannotHideDataColorOrIdentityChanges(t)
ax=t.TestData.axes; line(ax,1:3,4:6); cache=ce.ui.PopulationViewCache;
key=struct('values',[NaN 2 3],'classes',[1 1 2],'ids',[5 9 42]); cache.capture(key,ax);
verifyTrue(t,cache.restore(key,ax));
changed=key; changed.values(2)=4; verifyFalse(t,cache.restore(changed,ax));
changed=key; changed.classes=[1 2 1]; verifyFalse(t,cache.restore(changed,ax));
changed=key; changed.ids=[5 42 9]; verifyFalse(t,cache.restore(changed,ax));
cache.invalidate(); verifyFalse(t,cache.restore(key,ax));
end
function testMissingReparentedOrReplacedGraphicsForceRebuild(t)
ax=t.TestData.axes; item=line(ax,1:3,4:6); cache=ce.ui.PopulationViewCache; cache.capture(1,ax);
delete(item); verifyFalse(t,cache.restore(1,ax));
other=axes('Parent',t.TestData.figure); item=line(ax,1:3,4:6); cache.capture(1,ax);
item.Parent=other; verifyFalse(t,cache.restore(1,ax));
verifyFalse(t,cache.restore(1,other));
delete(ax); verifyFalse(t,cache.restore(1,ax));
end
function testGroupedOverlaysDoNotInvalidateBackground(t)
ax=t.TestData.axes; background=line(ax,1:3,4:6); layer=hggroup('Parent',ax);
old=line('Parent',layer,'XData',[1 2],'YData',[4 5]);
cache=ce.ui.PopulationViewCache; cache.capture(1,ax);
delete(old); line('Parent',layer,'XData',[2 3],'YData',[5 6]);
verifyTrue(t,cache.restore(1,ax)); verifyTrue(t,isgraphics(background));
end
