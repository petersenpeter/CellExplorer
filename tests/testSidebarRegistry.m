function tests=testSidebarRegistry
tests=functiontests(localfunctions);
end
function setup(t)
root=fileparts(fileparts(mfilename('fullpath'))); t.TestData.oldPath=path;
addpath(root,fullfile(root,'toolboxes','GUI Layout Toolbox 2.3.5'));
t.TestData.folder=tempname; mkdir(t.TestData.folder); t.TestData.file=fullfile(t.TestData.folder,'layout.mat');
t.TestData.fig=figure('Visible','off','Position',[100 100 350 600]);
scroll=uix.ScrollingPanel('Parent',t.TestData.fig); t.TestData.stack=uix.VBox('Parent',scroll);
t.TestData.registry=ce.ui.neuroscope.SidebarRegistry(t.TestData.fig,t.TestData.file,struct('analysis',t.TestData.stack));
end
function teardown(t)
delete(t.TestData.fig); rmdir(t.TestData.folder,'s'); path(t.TestData.oldPath);
end
function testCollapseRestoreAndTableWritesPreserveEachOther(t)
ce.ui.neuroscope.saveTableHeight(t.TestData.file,'events',320);
s=t.TestData.registry.add('myPanel','analysis',@builder,struct('fontSize',10));
s.Panel.MinimizeFcn([],[]); t.TestData.registry.flush();
layout=ce.ui.neuroscope.readLayoutPreferences(t.TestData.file);
verifyTrue(t,layout.collapsedSections.myPanel); verifyEqual(t,layout.tableHeights.events,320);
ce.ui.neuroscope.saveTableHeight(t.TestData.file,'events',400);
layout=ce.ui.neuroscope.readLayoutPreferences(t.TestData.file); verifyTrue(t,layout.collapsedSections.myPanel);
before=ce.pipeline.fileFingerprint(t.TestData.file);
delete(t.TestData.registry); delete(s);
r=ce.ui.neuroscope.SidebarRegistry(t.TestData.fig,t.TestData.file,struct('analysis',t.TestData.stack));
s=r.add('myPanel','analysis',@builder,struct('fontSize',10));
verifyTrue(t,s.Panel.Minimized); verifyEqual(t,ce.pipeline.fileFingerprint(t.TestData.file),before);
s.Panel.MinimizeFcn([],[]); r.flush();
layout=ce.ui.neuroscope.readLayoutPreferences(t.TestData.file);
verifyFalse(t,layout.collapsedSections.myPanel); verifyEqual(t,layout.tableHeights.events,400);
end
function testFailedSavePreservesFileAndVisibleState(t)
r=t.TestData.registry; s=r.add('myPanel','analysis',@builder,struct('fontSize',10));
ce.io.writeMat(t.TestData.file,struct('layoutVersion',99,'tableHeights',struct));
before=ce.pipeline.fileFingerprint(t.TestData.file);
verifyWarning(t,@() s.setCollapsed(true),'ce:ui:LayoutSave');
r.flush(); verifyTrue(t,s.Panel.Minimized);
verifyEqual(t,ce.pipeline.fileFingerprint(t.TestData.file),before);
end
function testLegacyPreferencesAndInvalidCollapseValues(t)
ce.io.writeMat(t.TestData.file,struct('layoutVersion',1,'tableHeights',struct('events',200)));
layout=ce.ui.neuroscope.readLayoutPreferences(t.TestData.file); verifyEmpty(t,fieldnames(layout.collapsedSections));
ce.io.writeMat(t.TestData.file,struct('layoutVersion',1,'tableHeights',struct, ...
    'collapsedSections',struct('valid',true,'bad',[true false],'numeric',1,'text','true')));
layout=ce.ui.neuroscope.readLayoutPreferences(t.TestData.file);
verifyEqual(t,layout.collapsedSections,struct('valid',true));
end
function testExtensionSizingDuplicateAndFailureCleanup(t)
r=t.TestData.registry; s=r.add('one','analysis',@builder,struct('fontSize',10));
second=r.add('two','analysis',@builder,struct('fontSize',10));
t.TestData.fig.Visible='on'; drawnow; r.flush();
verifyEqual(t,t.TestData.stack.Heights,[s.PreferredHeight;second.PreferredHeight]);
verifyError(t,@() r.add('one','analysis',@builder,struct('fontSize',10)),'ce:ui:DuplicateSection');
verifyError(t,@() r.add('bad','missing',@builder,struct('fontSize',10)),'ce:ui:UnknownSidebarTab');
verifyError(t,@() r.add('broken','analysis',@brokenBuilder,struct),'test:BrokenBuilder');
verifyEqual(t,numel(t.TestData.stack.Contents),2); verifyEqual(t,r.keys(),{'one';'two'});
field=s.addField('extra','A longer optional setting','edit','String','draft');
t.TestData.fig.Position(3)=220; drawnow; r.flush();
s.setCollapsed(true); r.flush(); s.setCollapsed(false); r.flush();
verifyEqual(t,field.String,'draft');
r.remove('two'); verifyFalse(t,isvalid(second)); verifyEqual(t,numel(t.TestData.stack.Contents),1);
delete(t.TestData.fig); verifyFalse(t,isvalid(r));
verifyEmpty(t,timerfindall('Name','CellExplorer section layout'));
end
function testRemovingLastSectionReleasesScrollExtent(t)
r=t.TestData.registry; r.add('only','analysis',@builder,struct('fontSize',10));
r.flush(); scroll=t.TestData.stack.Parent; verifyGreaterThan(t,scroll.MinimumHeights,1);
r.remove('only'); verifyEmpty(t,r.keys()); verifyEqual(t,scroll.MinimumHeights,1);
end
function section=builder(parent,context)
section=ce.ui.layout.RowSection(parent,'Example',context.fontSize);
section.addField('value','Value','edit','String','5');
end
function section=brokenBuilder(parent,~)
section=ce.ui.layout.RowSection(parent,'Incomplete',10); %#ok<NASGU>
error('test:BrokenBuilder','Synthetic factory failure.');
end
