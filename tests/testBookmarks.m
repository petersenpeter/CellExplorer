function tests=testBookmarks
tests=functiontests(localfunctions);
end
function setup(t)
root=fileparts(fileparts(mfilename('fullpath'))); t.TestData.oldPath=path;
addpath(root,fullfile(root,'toolboxes','GUI Layout Toolbox 2.3.5'));
t.TestData.folder=tempname; mkdir(t.TestData.folder);
end
function teardown(t)
if isfield(t.TestData,'figure'), delete(t.TestData.figure); end
rmdir(t.TestData.folder,'s'); path(t.TestData.oldPath);
end
function testRoundTripIdentityAndEditing(t)
s=makeStore(t,'one'); verifyFalse(t,isfile(s.File));
s.add('Start',0); s.add('Interesting interval',2.5); s.rename(2,'Ripple candidate');
r=makeStore(t,'one'); verifyEqual(t,r.Entries,s.Entries);
other=makeStore(t,'two'); verifyNotEqual(t,other.File,s.File); verifyEmpty(t,other.Entries);
folderStore=ce.ui.neuroscope.BookmarkStore(t.TestData.folder,fullfile(t.TestData.folder,'another'),'one');
verifyNotEqual(t,folderStore.File,s.File);
s.remove(1); r=makeStore(t,'one'); verifyEqual(t,r.Entries,struct('name','Ripple candidate','time',2.5));
s.remove(1); r=makeStore(t,'one'); verifyEmpty(t,r.Entries);
end
function testInvalidAndStaleEditsPreserveBytes(t)
s=makeStore(t,'one'); s.add('Start',0); stale=makeStore(t,'one'); before=ce.pipeline.fileFingerprint(s.File);
verifyError(t,@() s.add('start',2),'ce:ui:DuplicateBookmark');
verifyError(t,@() s.rename(1,''),'ce:ui:InvalidBookmarkName');
verifyEqual(t,ce.pipeline.fileFingerprint(s.File),before);
s.add('Later',5); changed=ce.pipeline.fileFingerprint(s.File);
verifyError(t,@() stale.remove(1),'ce:ui:BookmarkConflict');
verifyEqual(t,ce.pipeline.fileFingerprint(s.File),changed); verifyEqual(t,numel(stale.Entries),1);
ce.io.writeMat(s.File,struct('bookmarkVersion',99,'identity',s.Identity,'bookmarks',s.Entries));
before=ce.pipeline.fileFingerprint(s.File);
verifyError(t,@() makeStore(t,'one'),'ce:ui:InvalidBookmarks');
verifyEqual(t,ce.pipeline.fileFingerprint(s.File),before);
end
function testFailedWriteRetainsEntries(t)
s=makeStore(t,'one'); % A directory at the target is an invalid destination.
mkdir(s.File);
verifyError(t,@() s.add('Start',0),'ce:io:InvalidDestination');
verifyEmpty(t,s.Entries); verifyTrue(t,isfolder(s.File));
end
function testOverviewClipsWindowAndReusesGraphics(t)
t.TestData.figure=figure('Visible','off'); ax=axes('Parent',t.TestData.figure); clicked=[];
view=ce.ui.neuroscope.RecordingOverview(ax,@jump);
view.setWindow(9,3,10); verifyEqual(t,view.Window.XData(:)',[7 10 10 7]);
window=view.Window; cursor=view.Cursor; count=numel(ax.Children);
view.setWindow(-2,20,10); verifyEqual(t,view.Window.XData(:)',[0 10 10 0]);
verifyEqual(t,view.Window,window); verifyEqual(t,view.Cursor,cursor); verifyEqual(t,numel(ax.Children),count);
view.setBookmarks(struct('name',{'One','Two','Outside'},'time',{1,7,12}));
verifyEqual(t,view.Markers.XData,[1 7]); view.jumpNearest(6.8); verifyEqual(t,clicked,7);
view.setWindow(0,1,0); verifyEqual(t,view.Window.XData(:)',[0 0 0 0]); verifyEmpty(t,view.Markers.XData);
view.setWindow(0,.01,.02); verifyEqual(t,ax.XLim,[0 .02]);
delete(ax.Children); view.setWindow(0,1,10); verifyTrue(t,isgraphics(view.Window));
    function jump(time), clicked=time; end
end
function testPartialOverviewDeletionRecoversWithoutDuplicateCursor(t)
t.TestData.figure=figure('Visible','off'); ax=axes('Parent',t.TestData.figure);
view=ce.ui.neuroscope.RecordingOverview(ax,@(~) []); view.setWindow(0,1,10);
cursor=view.Cursor; delete(view.Window); view.setWindow(2,1,10);
verifyEqual(t,view.Cursor,cursor); verifyEqual(t,numel(ax.Children),3);
delete(view.Cursor); view.setWindow(3,1,10);
verifyTrue(t,isgraphics(view.Cursor)); verifyEqual(t,numel(ax.Children),3);
end
function testExtendedBookmarkSchemaRejectedWithoutChangingFile(t)
s=makeStore(t,'one'); s.add('Start',0);
entries=s.Entries; entries.extra='unrecognized';
ce.io.writeMat(s.File,struct('bookmarkVersion',1,'identity',s.Identity,'bookmarks',entries));
before=ce.pipeline.fileFingerprint(s.File);
verifyError(t,@() makeStore(t,'one'),'ce:ui:InvalidBookmarks');
verifyEqual(t,ce.pipeline.fileFingerprint(s.File),before);
end
function testNeighborsAtRecordingEndAndAfterManualNavigation(t)
entries=struct('name',{'Earlier','First end','Second end','Outside'},'time',{2,5.2,5.8,10});
neighbor=@(selected,time,width,direction) ce.ui.neuroscope.bookmarkNeighbor(entries,selected,time,width,6,direction);
verifyEqual(t,neighbor(2,5,1,1),3); % Both end positions share a clamped window start.
verifyEqual(t,neighbor(3,5,1,-1),2);
verifyEmpty(t,neighbor(3,5,1,1));
verifyEqual(t,neighbor(3,1,1,1),1); % Moving elsewhere uses the new viewing time.
verifyEqual(t,neighbor(1,0,6,1),2); % Full-recording windows can still navigate bookmarks.
verifyEqual(t,neighbor(4,5,1,1),2); % Out-of-range selection is not a navigation anchor.
end
function s=makeStore(t,name)
s=ce.ui.neuroscope.BookmarkStore(t.TestData.folder,t.TestData.folder,name);
end
