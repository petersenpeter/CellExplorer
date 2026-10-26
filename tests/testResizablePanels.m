function tests=testResizablePanels
tests=functiontests(localfunctions);
end
function setup(t)
root=fileparts(fileparts(mfilename('fullpath'))); t.TestData.oldPath=path;
addpath(root,fullfile(root,'toolboxes','GUI Layout Toolbox 2.3.5'));
t.TestData.folder=tempname; mkdir(t.TestData.folder);
t.TestData.file=fullfile(t.TestData.folder,'preferences','layout.mat');
t.TestData.figure=figure('Visible','off','Position',[100 100 350 400]);
t.TestData.scroll=uix.ScrollingPanel('Parent',t.TestData.figure);
t.TestData.stack=uix.VBox('Parent',t.TestData.scroll);
end
function teardown(t)
delete(t.TestData.figure); rmdir(t.TestData.folder,'s'); path(t.TestData.oldPath);
end
function testDragPersistsOnReleaseAndKeepsNeighborHeight(t)
p=ce.ui.layout.ResizablePanel(t.TestData.stack,'Events',180,[], ...
    @(height) ce.ui.neuroscope.saveTableHeight(t.TestData.file,'events',height));
table=uitable('Parent',p.Content,'Data',{1,'draft'},'Units','normalized','Position',[0 0 1 1]);
section=ce.ui.layout.RowSection(t.TestData.stack,'Controls',10);
edit=section.addField('draft','Draft','edit','String','unsaved');
b1=ce.ui.layout.bindSection(p,t.TestData.stack,t.TestData.scroll);
b2=ce.ui.layout.bindSection(section,t.TestData.stack,t.TestData.scroll);
t.TestData.figure.Visible='on'; drawnow; b1.flush(); b2.flush(); drawnow;
neighbor=section.PreferredHeight;
motion=@(~,~) []; release=@(~,~) [];
t.TestData.figure.WindowButtonMotionFcn=motion; t.TestData.figure.WindowButtonUpFcn=release;
t.TestData.figure.Visible='off'; drawnow; % Isolate synthetic drag from native pointer events.
point=get(groot,'PointerLocation'); p.Grip.ButtonDownFcn([],[]);
p.moveDrag(point(2)-120); b1.flush(); drawnow;
verifyEqual(t,p.PreferredHeight,300); verifyFalse(t,isfile(t.TestData.file));
verifyEqual(t,section.PreferredHeight,neighbor);
verifyEqual(t,t.TestData.stack.Heights,[300;neighbor]);
verifyEqual(t,edit.String,'unsaved'); verifyEqual(t,table.Data,{1,'draft'});
p.endDrag(); saved=ce.ui.neuroscope.readTableHeights(t.TestData.file);
verifyEqual(t,saved.events,300);
verifyEqual(t,t.TestData.figure.WindowButtonMotionFcn,motion);
verifyEqual(t,t.TestData.figure.WindowButtonUpFcn,release);
p.setAutomaticHeight(600); b1.flush(); verifyEqual(t,p.PreferredHeight,300);
p.ResetMenu.Callback([],[]); b1.flush();
verifyEqual(t,p.PreferredHeight,600); verifyEmpty(t,p.UserHeight);
verifyFalse(t,isfield(ce.ui.neuroscope.readTableHeights(t.TestData.file),'events'));
end
function testGripClickAndSmallMovementKeepAutomaticHeight(t)
p=ce.ui.layout.ResizablePanel(t.TestData.stack,'Events',180,[], ...
    @(height) ce.ui.neuroscope.saveTableHeight(t.TestData.file,'events',height));
b=ce.ui.layout.bindSection(p,t.TestData.stack,t.TestData.scroll);
p.beginDrag(500); p.moveDrag(501); p.endDrag(); b.flush();
verifyEmpty(t,p.UserHeight); verifyFalse(t,isfile(t.TestData.file));
p.setAutomaticHeight(250); b.flush(); verifyEqual(t,p.PreferredHeight,250);
end
function testSavedHeightSurvivesRebuildAndDragLimits(t)
ce.ui.neuroscope.saveTableHeight(t.TestData.file,'events',315);
saved=ce.ui.neuroscope.readTableHeights(t.TestData.file);
p=ce.ui.layout.ResizablePanel(t.TestData.stack,'Events',180,saved.events,[]);
b=ce.ui.layout.bindSection(p,t.TestData.stack,t.TestData.scroll);
t.TestData.figure.Visible='on'; drawnow; b.flush();
verifyEqual(t,p.PreferredHeight,315);
p.beginDrag(500); p.moveDrag(10000); b.flush(); verifyEqual(t,p.PreferredHeight,80);
p.moveDrag(-10000); b.flush(); verifyEqual(t,p.PreferredHeight,2000);
p.endDrag(); p.setAutomaticHeight(180); verifyEqual(t,p.PreferredHeight,2000);
p.beginDrag(500); delete(p.Panel); % Release listeners/timers even during a drag.
verifyFalse(t,isvalid(p)); verifyFalse(t,isvalid(b));
verifyEmpty(t,timerfindall('Name','CellExplorer section layout'));
end
function testPreferenceMergeResetAndValidation(t)
verifyEmpty(t,fieldnames(ce.ui.neuroscope.readTableHeights(t.TestData.file)));
ce.ui.neuroscope.saveTableHeight(t.TestData.file,'events',312);
ce.ui.neuroscope.saveTableHeight(t.TestData.file,'cells',420);
ce.ui.neuroscope.saveTableHeight(t.TestData.file,'events',[]);
verifyEqual(t,ce.ui.neuroscope.readTableHeights(t.TestData.file),struct('cells',420));
ce.io.writeMat(t.TestData.file,struct('layoutVersion',1,'tableHeights', ...
    struct('events',NaN,'cells',420,'channels',[100 200],'timeSeries',Inf,'rawTimeSeries',1i)));
verifyEqual(t,ce.ui.neuroscope.readTableHeights(t.TestData.file),struct('cells',420));
ce.io.writeMat(t.TestData.file,struct('layoutVersion',99,'tableHeights',struct('cells',420)));
before=ce.pipeline.fileFingerprint(t.TestData.file);
verifyError(t,@() ce.ui.neuroscope.saveTableHeight(t.TestData.file,'events',300),'ce:ui:InvalidTableLayout');
verifyEqual(t,ce.pipeline.fileFingerprint(t.TestData.file),before);
end
