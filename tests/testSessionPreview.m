function tests=testSessionPreview
tests=functiontests(localfunctions);
end
function setup(t)
t.TestData.path=path; addpath(fileparts(fileparts(mfilename('fullpath'))));
t.TestData.folder=tempname; mkdir(t.TestData.folder);
s=struct('general',struct('name','test','basePath',t.TestData.folder,'duration',2),'animal',struct('name','test'));
s.extracellular=struct('nChannels',4,'sr',100,'nSamples',200,'leastSignificantBit',.195,'precision','int16', ...
    'nElectrodeGroups',2,'nSpikeGroups',2,'electrodeGroups',struct('channels',{{[1 3],[2 4]}}), ...
    'spikeGroups',struct('channels',{{[1 2],[3 4]}}),'chanCoords',struct('x',[0 nan 10 10],'y',[0 0 0 20]));
s.epochs={struct('name','First','startTime',0,'stopTime',1),struct('name','Second','startTime',1,'stopTime',2)};
s.custom.unknown=[1 nan 3]; t.TestData.session=s;
end
function teardown(t)
if isfield(t.TestData,'figure') && isgraphics(t.TestData.figure), delete(t.TestData.figure); end
rmdir(t.TestData.folder,'s'); path(t.TestData.path);
end
function testReadOnlyExactFileSummaryAndPhysicalIds(t)
s=t.TestData.session; file=fullfile(t.TestData.folder,'test.dat'); fid=fopen(file,'w'); fwrite(fid,zeros(4,200),'int16'); fclose(fid);
before=ce.pipeline.fileFingerprint(file); p=ce.data.sessionPreview(s);
verifyTrue(t,p.report.valid); verifyEqual(t,p.fileBytes,1600); verifyEqual(t,p.probe.ids,[1;3;4]);
verifyEqual(t,p.groups{1}{1},[1 3]); verifyFalse(t,any([p.epochs.overlap]));
verifyFalse(t,any(ismember({p.report.warnings.code},{'IncompleteFrame','SampleCountMismatch','DurationMismatch'})));
verifyEqual(t,ce.pipeline.fileFingerprint(file),before); verifyEqual(t,t.TestData.session,s);
s.extracellular.nSamples=199; p=ce.data.sessionPreview(s);
verifyFalse(t,ismember('DurationMismatch',{p.report.warnings.code}));
end
function testWarningsDoNotInvalidateEditableMetadata(t)
s=t.TestData.session; s.general.duration=1.5;
s.epochs={s.epochs{2},struct('name','Overlap','startTime',.5,'stopTime',1.5)};
fid=fopen(fullfile(t.TestData.folder,'test.dat'),'w'); fwrite(fid,zeros(1601,1),'uint8'); fclose(fid);
p=ce.data.sessionPreview(s); verifyTrue(t,p.report.valid);
verifyTrue(t,all(ismember({'IncompleteFrame','SampleCountMismatch','DurationMismatch','EpochBeyondDuration','EpochOrder','EpochOverlap'},{p.report.warnings.code})));
verifyEqual(t,[p.epochs.row],[1 2]); verifyTrue(t,all([p.epochs.overlap]));
end
function testMalformedDraftKeepsFieldErrorsAndOmitsInvalidEpoch(t)
s=t.TestData.session; s.extracellular.nChannels=nan; s.extracellular.chanCoords.x=[1 2];
s.epochs{1}.stopTime=-1;
p=ce.data.sessionPreview(s); verifyFalse(t,p.report.valid); verifyEmpty(t,p.probe.ids);
verifyEqual(t,[p.epochs.row],2); verifyTrue(t,ismember('extracellular.nChannels',{p.report.errors.path}));
s=t.TestData.session; s.extracellular.fileName='not-there.dat'; p=ce.data.sessionPreview(s);
verifyTrue(t,ismember('MissingRawFile',{p.report.warnings.code})); verifyEmpty(t,p.fileBytes);
end
function testPreviewNavigationAndInvalidDraftClearsOldPlots(t)
t.TestData.figure=figure('Visible','off','Position',[100 100 850 650]); parent=uipanel('Parent',t.TestData.figure);
selected=''; view=ce.ui.SessionPreview(parent,@(~,~) [],@navigate); view.update(ce.data.sessionPreview(t.TestData.session),'custom.session.mat');
verifyTrue(t,contains(view.Target.String,'custom.session.mat'));
view.Probe.ButtonDownFcn([],struct('IntersectionPoint',[10 0 0])); verifyEqual(t,selected,'extracellular.electrodeGroups.channels{1}');
view.Groups.Value=2; view.Groups.Callback([],[]); view.Probe.ButtonDownFcn([],struct('IntersectionPoint',[10 0 0]));
verifyEqual(t,selected,'extracellular.spikeGroups.channels{2}');
row=find(strcmp({view.Checks.code},'UnplacedChannels')); view.Issues.CellSelectionCallback([],struct('Indices',[row 2]));
verifyEqual(t,selected,'extracellular.chanCoords');
epochs=findobj(view.EpochAxes,'Type','patch'); epochs(1).ButtonDownFcn([],[]); verifyTrue(t,startsWith(selected,'epochs{'));
view.invalid(MException('test:Invalid','extracellular.sr: invalid number'));
verifyEmpty(t,view.Model); verifyEmpty(t,view.ProbeAxes.Children); verifyEmpty(t,view.EpochAxes.Children);
view.Issues.CellSelectionCallback([],struct('Indices',[1 2])); verifyEqual(t,selected,'extracellular.sr');
delete(parent); verifyFalse(t,isvalid(view));
    function navigate(path), selected=path; end
end
function testAnnotationsResolveGroupsWithoutLosingOverlapsOrUnknownSites(t)
s=t.TestData.session;
s.brainRegions=struct('CA1',struct('channels',[2 3],'electrodeGroups',1), ...
    'CA3',struct('electrodeGroups',2));
s.channelTags=struct('Bad',struct('channels',3,'electrodeGroups',2),'Reference',struct('channels',1));
before=s; p=ce.data.sessionPreview(s);
verifyTrue(t,p.report.valid); verifyEqual(t,p.annotations(1).channels,[1 2 3]);
verifyEqual(t,p.annotations(2).channels,[2 4]); verifyEqual(t,p.badChannels,[2 3 4]);
verifyEqual(t,p.annotations(4).path,'channelTags.Reference'); verifyEqual(t,s,before);
verifyTrue(t,ismember(2,p.annotations(1).channels) && ismember(2,p.annotations(2).channels));
verifyFalse(t,ismember(2,p.probe.ids));
end
function testMalformedAnnotationsRetainErrorsAndSafeMapIndices(t)
s=t.TestData.session;
s.brainRegions=struct('Broken',struct('channels',[0 2 5 nan],'electrodeGroups',[0 1 3 nan]),'NotStruct',{{1}});
s.channelTags.Bad=struct('channels','2','electrodeGroups',2);
p=ce.data.sessionPreview(s); verifyFalse(t,p.report.valid);
verifyEqual(t,p.annotations(1).channels,[1 2 3]); verifyEqual(t,p.badChannels,[2 4]);
verifyTrue(t,all(ismember({'brainRegions.Broken.channels','brainRegions.Broken.electrodeGroups','channelTags.Bad.channels'},{p.report.errors.path})));
s.extracellular.nChannels=nan; p=ce.data.sessionPreview(s);
verifyEmpty(t,p.badChannels); verifyEmpty(t,p.annotations(1).channels);
end
function testAnnotationSelectionBadRingsAndRefreshIdentity(t)
s=t.TestData.session; s.brainRegions.CA1=struct('channels',[2 3]);
s.channelTags.Bad=struct('channels',4,'electrodeGroups',2);
t.TestData.figure=figure('Visible','off','Position',[100 100 850 650]); parent=uipanel('Parent',t.TestData.figure);
selected=''; view=ce.ui.SessionPreview(parent,@(~,~) [],@navigate); view.update(ce.data.sessionPreview(s),'test.mat');
verifyEqual(t,view.BadSites.UserData,4); verifyTrue(t,contains(view.ShowBad.TooltipString,'1 without finite coordinates'));
view.Groups.Value=3; view.Groups.Callback([],[]);
verifyEqual(t,view.Probe.CData,[.7 .7 .7;.1 .45 .8;.7 .7 .7]);
view.Probe.ButtonDownFcn([],struct('IntersectionPoint',[10 0 0])); verifyEqual(t,selected,'brainRegions.CA1');
view.Probe.ButtonDownFcn([],struct('IntersectionPoint',[0 0 0])); verifyEqual(t,selected,'extracellular.chanCoords');
view.BadSites.ButtonDownFcn([],[]); verifyEqual(t,selected,'channelTags.Bad');
view.Groups.Value=4; view.Groups.Callback([],[]);
s.brainRegions.CA3=struct('channels',1); view.update(ce.data.sessionPreview(s),'test.mat');
verifyEqual(t,view.Groups.Value,5); verifyTrue(t,contains(view.Groups.String{5},'Tag: Bad'));
view.ShowBad.Value=0; view.ShowBad.Callback([],[]); verifyEmpty(t,view.BadSites);
view.update(ce.data.sessionPreview(s),'test.mat'); verifyEqual(t,view.ShowBad.Value,0);
s.channelTags=struct; view.update(ce.data.sessionPreview(s),'test.mat'); verifyEqual(t,view.Groups.Value,1);
view.invalid(MException('test:Invalid','extracellular.sr: invalid number')); verifyEmpty(t,view.BadSites);
verifyEqual(t,numel(view.Groups.String),2);
    function navigate(path), selected=path; end
end

function testUnchangedPreviewReusesGraphicsAndRetainsView(t)
f=figure('Visible','off'); cleanup=onCleanup(@() delete(f)); %#ok<NASGU>
v=ce.ui.SessionPreview(uipanel(f),@(~,~) [],@(~) []);
model=ce.data.sessionPreview(t.TestData.session); v.update(model,'first.mat');
point=v.Probe; count=v.RenderUpdates; v.ProbeAxes.XLim=[-2 2];
v.update(model,'second.mat');
verifyEqual(t,v.Probe,point); verifyEqual(t,v.RenderUpdates,count);
verifyEqual(t,v.ProbeAxes.XLim,[-2 2]); verifyEqual(t,v.Target.TooltipString,'second.mat');
model.summary='changed'; v.update(model,'second.mat'); verifyEqual(t,v.RenderUpdates,count+1);
v.invalid(MException('test:Invalid','session: invalid')); v.update(model,'second.mat');
verifyTrue(t,isgraphics(v.Probe)); verifyEqual(t,v.RenderUpdates,count+2);
end
