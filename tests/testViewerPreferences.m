function tests=testViewerPreferences
tests=functiontests(localfunctions);
end
function testLegacyFallbackAndPersonalOverride(t)
folder=tempname; mkdir(folder); cleanup=onCleanup(@() rmdir(folder,'s')); %#ok<NASGU>
file=fullfile(folder,'prefs.mat'); defaults=struct('t0',0,'windowDuration',2,'plotStyle',1);
legacy=struct('t0',8,'windowDuration',3,'plotStyle',99,'bookmarks',42);
[v,h]=ce.ui.neuroscope.readViewerPreferences(file,legacy,defaults,fieldnames(defaults)');
verifyEqual(t,v,struct('t0',8,'windowDuration',3,'plotStyle',1)); verifyEmpty(t,h);
h=ce.ui.neuroscope.saveViewerPreferences(file,struct('t0',12),h);
[v,next]=ce.ui.neuroscope.readViewerPreferences(file,legacy,defaults,fieldnames(defaults)');
verifyEqual(t,v.t0,12); verifyEqual(t,v.windowDuration,2); verifyEqual(t,next,h);
verifyFalse(t,isfield(v,'bookmarks'));
verifyError(t,@() ce.ui.neuroscope.saveViewerPreferences(file,defaults,''),'ce:curation:FileRevisionChanged');
end
function testInvalidNumericAndPaletteHints(t)
defaults=struct('windowDuration',2,'scalingFactor',1,'primaryColor',[1 1 1],'stickySelection',false);
legacy=struct('windowDuration',nan,'scalingFactor',-1,'primaryColor',[1 2 1],'stickySelection',42);
v=ce.ui.neuroscope.readViewerPreferences(tempname,legacy,defaults,fieldnames(defaults)');
verifyEqual(t,v,defaults);
end
function testRecentHistoryMigratesWithoutChangingLegacy(t)
folder=tempname; mkdir(folder); cleanup=onCleanup(@() rmdir(folder,'s')); %#ok<NASGU>
legacy=fullfile(folder,'legacy.mat'); file=fullfile(folder,'personal','history.mat');
recentSessions=struct('basepaths',{{'/old'}},'basenames',{{'old'}});
ce.io.writeMat(legacy,struct('recentSessions',recentSessions)); hash=ce.pipeline.fileFingerprint(legacy);
for k=1:20
    value=ce.ui.neuroscope.recordRecentSession(file,sprintf('/recording%d',k),sprintf('name%d',k),legacy);
end
verifyNumElements(t,value.basepaths,15); verifyEqual(t,value.basenames{end},'name20');
value=ce.ui.neuroscope.recordRecentSession(file,'/recording19','name19',legacy);
verifyNumElements(t,value.basepaths,15); verifyEqual(t,value.basenames{end},'name19');
verifyEqual(t,ce.pipeline.fileFingerprint(legacy),hash);
end
