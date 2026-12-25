function summary=runUIRobustnessSmoke(source,scenarios,captureFile,captureScreenshot)
%RUNUIROBUSTNESSSMOKE Opt-in GUI callbacks with copied tutorial metadata.
% Recording bytes and all writes are temporary. Does not run in the unit suite.
% A uiwait shim exercises callbacks after construction/plotting, without timers.
if nargin<2, scenarios=1:8; end
if nargin<3, captureFile=''; end
% A filename alone must not enable native screen capture/focus changes.
if nargin<4, captureScreenshot=false; end
if ~captureScreenshot, captureFile=''; end
% Each scenario owns its files, preferences and dialog stubs. Reusing the
% directory lets generated streams/events contaminate later absence checks.
if numel(scenarios)>1
    summary=struct;
    for scenario=scenarios
        result=runUIRobustnessSmoke(source,scenario,captureFile,captureScreenshot);
        for field=fieldnames(result)', summary.(field{1})=result.(field{1}); end
    end
    return
end
root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
oldPath=path; oldDirectory=pwd; folder=tempname; mkdir(folder);
cleanup=onCleanup(@() finish(oldPath,oldDirectory,folder)); %#ok<NASGU>
addpath(genpath(root));
for name={'CellExplorer','NeuroScope2','gui_session'}, copyfile(fullfile(root,[name{1},'.m']),fullfile(folder,[name{1},'.m'])); end
writeStub('uiwait','function uiwait(varargin); drawnow; callback=getappdata(0,''ceUIRobustnessCallback''); callback([],[]); end');
writeStub('db_is_active','function value=db_is_active; value=false; end');
writeStub('trackGoogleAnalytics','function trackGoogleAnalytics(varargin); end');
writeStub('msgbox','function value=msgbox(varargin); value=[]; end');
writeStub('warndlg','function value=warndlg(varargin); disp(varargin{1}); value=[]; end');
if any(ismember(scenarios,[35 36 37 38 39 40 41])), writeStub('helpdlg','function value=helpdlg(varargin); disp(varargin{1}); value=[]; end'); end
writeStub('uiputfile','function [file,folder]=uiputfile(varargin); file=0; folder=0; end');
addpath(folder); cd(folder); clear gui_session NeuroScope2 uiwait; rehash;
name=ce.io.basenameFromBasepath(source); sourceFile=fullfile(source,[name,'.session.mat']);
sourceHash=ce.pipeline.fileFingerprint(sourceFile); loaded=load(sourceFile,'session'); original=loaded.session;
warmup=figure('Visible','off'); drawnow; delete(warmup);
summary=struct; failure=[]; completed=false; phase=0; metadataVisits=0; bookmarkExpected=''; transitionState=struct; dialogAction=[];
for scenario=scenarios
    fprintf('Starting UI smoke scenario %d.\n',scenario);
    completed=false; phase=0; metadataVisits=0;
    session=original; session.general.basePath=folder;
    if ismember(scenario,[27 28 29]), session.bookmarks=struct('name',{'First','Second'},'time',{1,2}); end
    if ismember(scenario,[23 24 27 28 29 35 36 37 38 39 40 41])
        session.general.duration=2; session.extracellular.nChannels=4;
        session.extracellular.sr=100; session.extracellular.nSamples=200;
        session.extracellular.precision='int16'; session.extracellular.fileName='preview.dat';
        session.extracellular.nElectrodeGroups=2; session.extracellular.nSpikeGroups=2;
        session.extracellular.electrodeGroups=struct('channels',{{[1 3],[2 4]}});
        session.extracellular.spikeGroups=struct('channels',{{[1 2],[3 4]}});
        session.extracellular.chanCoords=struct('x',[0 nan 20 20],'y',[0 0 0 20]);
        session.spikeSorting={};
        session.brainRegions=struct('CA1',struct('channels',2,'electrodeGroups',1),'CA3',struct('electrodeGroups',2));
        session.channelTags=struct('Bad',struct('channels',3,'electrodeGroups',2));
        session.epochs={struct('name','First','startTime',0,'stopTime',1.2),struct('name','Second','startTime',1,'stopTime',2)};
        session.custom.previewSentinel=[1 nan 3];
        fid=fopen(fullfile(folder,'preview.dat'),'w'); fwrite(fid,zeros(4,200),'int16'); fclose(fid);
    end
    if ismember(scenario,[35 36])
        session.animal.surgeries={struct('date','2026-01-01','start_time','10:00','end_time','11:00', ...
            'weight',25,'type_of_surgery','Chronic','notes','original','customSentinel',42)};
        session.channelTags=struct('Theta',struct('channels',1,'electrodeGroups',1,'customSentinel',55));
        session.brainRegions=struct('CA1',struct('channels',1,'electrodeGroups',1,'notes','keep','customSentinel',66));
    end
    if ismember(scenario,[37 38 39])
        session.epochs{1}.notes='old'; session.epochs{1}.customSentinel=71;
        session.epochs{1}.stimulus='old stimulus';
        session.behavioralTracking={struct('filenames','old.csv','equipment','camera','epoch',1,'type','position', ...
            'framerate',30,'notes','old','customSentinel',72)};
        session.spikeSorting={struct('method','KiloSort','format','Phy','channels',[1 2], ...
            'relativePath','phy','spikeSorter','tester','notes','old','cellMetrics',0,'manuallyCurated',0,'customSentinel',73)};
        session.timeSeries=struct('adc',struct('fileName','old.adc','precision','int16','sr',2000,'nChannels',2, ...
            'nSamples',100,'leastSignificantBit',.195,'equipment','old','customSentinel',74));
        if scenario==38, session.epochs={}; session.behavioralTracking{1}.epoch=[]; end
        if scenario==39
            session.timeSeries.customStream=session.timeSeries.adc;
            session.timeSeries.customStream.precision='unsupported';
            session.spikeSorting{1}.method='Lab custom sorter'; session.spikeSorting{1}.format='Custom files';
        end
    end
    if scenario==40
        session.inputs=struct('Light',struct('channels',1,'inputType','adc','equipment','old','description','old','custom',81));
        session.analysisTags=struct('Code','001');
        session.timeSeries.adc=struct('nChannels',8);
    end
    if scenario<=3 || ismember(scenario,[23 24 27 28 29 35 36 37 38 39 40 41])
        file=fullfile(folder,[name,'.session.mat']);
        if ismember(scenario,[1 23 24 27 28 29 35 36 37 38 39 40 41]), file=fullfile(folder,'edited-metadata.mat'); end
        ce.io.writeMat(file,struct('session',session));
        baseline=ce.pipeline.fileFingerprint(file);
    else
        session.general.name='synthetic'; session.general.duration=6;
        if isfield(session,'bookmarks'), session=rmfield(session,'bookmarks'); end
        session.general.notes='Synthetic recording for UI validation';
        session.extracellular.sr=2000; session.extracellular.srLfp=1000;
        session.extracellular.nChannels=16; session.extracellular.nSamples=12000;
        session.extracellular.nElectrodeGroups=4; session.extracellular.nSpikeGroups=4;
        session.extracellular.electrodeGroups=struct('channels',{{1:4,5:8,9:12,13:16}});
        session.extracellular.spikeGroups=session.extracellular.electrodeGroups;
        session.extracellular.chanCoords=struct('x',repelem(0:3,4)*200,'y',repmat(0:3,1,4)*25);
        session.extracellular.leastSignificantBit=1; session.extracellular.fileName='synthetic.dat';
        session.extracellular.fileNameLFP='synthetic.lfp'; session.extracellular.precision='int32';
        session.brainRegions=struct(); session.channelTags=struct(); session.inputs=struct(); session.timeSeries=struct(); session.neuroScope2=struct();
        session.epochs={struct('name','synthetic','startTime',0,'stopTime',6)};
        if scenario==4, session.extracellular.precision='int16'; end
        if scenario==7, session.neuroScope2.windowDuration=-1; end
        if scenario==8, session.neuroScope2.windowDuration=101; end
        n=12000; if scenario==7, n=40; elseif scenario==8, n=0; end
        samples=repmat(1:n,16,1);
        if scenario>=9
            time=(1:n)/2000; samples=round(120*sin(2*pi*8*time+(0:15)')+30*cos(2*pi*120*time));
        end
        if scenario==34
            samples=zeros(16,n);
            for channel=1:16
                indices=round((.1:.05:2.8)*2000)+channel;
                samples(channel,indices)=-200;
            end
        end
        if scenario==22, samples(3,:)=0; samples(7,:)=samples(7,:)*5; end
        if scenario==21, samples=round(samples.*repelem([1 .25 2 0],n/4)); end
        if scenario==25
            session.extracellular.sr=10000; session.extracellular.nSamples=60000;
            n=60000; time=(0:n-1)/10000;
            samples=round(repmat(12*sin(2*pi*8*time),16,1));
            samples(3,:)=round(48*sin(2*pi*8*time));
            samples(7,:)=samples(7,:)+round(100*sin(2*pi*1000*time).*(time<3));
            session.extracellular.chanCoords.x(2)=nan;
        end
        fid=fopen(fullfile(folder,'synthetic.dat'),'w'); fwrite(fid,samples,session.extracellular.precision); fclose(fid);
        step=2; if scenario==25, step=10; end
        fid=fopen(fullfile(folder,'synthetic.lfp'),'w'); fwrite(fid,samples(:,1:step:end),'int16'); fclose(fid);
        ce.io.writeMat(fullfile(folder,'synthetic.session.mat'),struct('session',session));
        if scenario==26
            bookmarkFile=fullfile(folder,'synthetic.session.mat');
            bookmarkBaseline=ce.pipeline.fileFingerprint(bookmarkFile);
            legacy=ce.ui.neuroscope.BookmarkStore(fullfile(folder,'NeuroScope2-bookmarks'),folder,'synthetic');
            legacy.add('Personal position',2);
            legacyBaseline=ce.pipeline.fileFingerprint(legacy.File);
        end
        if ismember(scenario,[10 32])
            events=struct('timestamps',[1.9 2.1;2.9 3.1;3.9 4.1],'peaks',[2;3;4]);
            ce.io.writeMat(fullfile(folder,'synthetic.layout.events.mat'),struct('layout',events));
        end
        if ismember(scenario,[12 21 32 34 42])
            spikes=struct('UID',1:4,'numcells',4,'sr',2000,'shankID',1:4,'maxWaveformCh1',[1 5 9 13], ...
                'processinginfo',struct('version',3,'function','loadSpikes'));
            spikes.times=arrayfun(@(k) ((.05:.1:5.85)+k*.01)',1:4,'UniformOutput',false);
            spikes.total=cellfun(@numel,spikes.times);
            cell_metrics=struct('UID',1:4,'general',struct('cellCount',4,'basename','synthetic'), ...
                'firingRate',[5 15 8 20],'putativeCellType',{{'Pyramidal','Interneuron','Pyramidal','Interneuron'}}, ...
                'brainRegion',{{'CA1','CA1','CA3','CA3'}});
            if scenario==42
                spikes.UID=[91 17 53 8]; spikes.cluID=[10 0 52 7]; order=[3 1 4 2];
                cell_metrics.UID=spikes.UID(order); cell_metrics.cluID=spikes.cluID(order);
                cell_metrics.firingRate=cell_metrics.firingRate(order);
                cell_metrics.putativeCellType=cell_metrics.putativeCellType(order);
                cell_metrics.brainRegion=cell_metrics.brainRegion(order);
            end
            ce.io.writeMat(fullfile(folder,'synthetic.spikes.cellinfo.mat'),struct('spikes',spikes));
            ce.io.writeMat(fullfile(folder,'synthetic.cell_metrics.cellinfo.mat'),struct('cell_metrics',cell_metrics));
        end
        if ismember(scenario,[13 20])
            demo=struct('ints',struct('Rest',[.5 1.5;4 5],'Run',[2 3]), ...
                'idx',struct('timestamps',[.5;2;4],'states',[1;2;1],'statenames',{{'Rest','Run'}}));
            time=(.1:.02:5.9)';
            track=struct('timestamps',time,'position',struct('x',sin(time),'y',cos(time),'linearized',time), ...
                'trials',struct('runs',struct('start',[.5;2.5;4.5],'end',[1.5;3.5;5.5],'nTrials',3)));
            ce.io.writeMat(fullfile(folder,'synthetic.demo.states.mat'),struct('demo',demo));
            ce.io.writeMat(fullfile(folder,'synthetic.track.behavior.mat'),struct('track',track));
        end
        if scenario==20
            overview=struct('timestamps',[.5 .7;2.1 2.3;4.8 5.1],'peaks',[.6;2.2;4.95], ...
                'added',1.1,'added_intervals',[3.1 3.4],'flagged',2);
            ce.io.writeMat(fullfile(folder,'synthetic.overview.events.mat'),struct('overview',overview));
        end
        if scenario==14
            layoutEvents=struct('timestamps',[.2 .4],'peaks',.3);
            ce.io.writeMat(fullfile(folder,'synthetic.layout.events.mat'),struct('layout',layoutEvents));
            session.timeSeries.adc=struct('fileName','synthetic.adc.dat','nChannels',2,'sr',100,'precision','uint16');
            adc=round(30000+10000*sin(2*pi*(1:600)/100+[0;1]));
            fid=fopen(fullfile(folder,'synthetic.adc.dat'),'w'); fwrite(fid,adc,'uint16'); fclose(fid);
            time=(0:.01:6)'; wave=struct('timestamps',time,'data',[sin(time*2*pi),cos(time*2*pi)]);
            ce.io.writeMat(fullfile(folder,'synthetic.wave.timeseries.mat'),struct('wave',wave));
            ce.io.writeMat(fullfile(folder,'synthetic.session.mat'),struct('session',session));
            writeStub('inputdlg','function value=inputdlg(varargin); value={''LayoutTest'',''1 2'',''''}; end');
            writeStub('listdlg','function [index,ok]=listdlg(varargin); index=1; ok=true; end');
            rehash;
        end
        if ismember(scenario,[15 16 17])
            % Event sizing must not depend on raw or MAT time-series metadata.
            for index=1:9
                eventName=sprintf('layout%02d',index);
                events=struct('timestamps',[.2 .4],'peaks',.3);
                ce.io.writeMat(fullfile(folder,['synthetic.',eventName,'.events.mat']),struct(eventName,events));
            end
        end
        sentinel=fopen(fullfile(folder,'unrelated-reader.txt'),'w');
    end
    if scenario==24
        templates=fullfile(folder,'session_templates'); mkdir(templates); addpath(templates);
        template=struct('general',struct('name','wrong','basePath','/wrong','location','template lab','notes',''));
        ce.io.writeMat(fullfile(templates,'audit.session.mat'),struct('session',template));
        writeStub('listdlg','function [index,ok]=listdlg(varargin); index=1; ok=true; end');
        writeStub('uigetfile','function [file,folder]=uigetfile(varargin); file=0; folder=0; end');
        writeStub('uigetdir','function folder=uigetdir(varargin); folder=0; end');
        writeStub('sessionTemplate',['function s=sessionTemplate(s,varargin); ' ...
            'if isequal(getappdata(0,''ceAuditImportFailure''),true), cd(tempdir); error(''test:ImportFailure'',''Injected import failure''); end; ' ...
            's.general.notes=''imported notes''; end']);
        clear sessionTemplate listdlg uigetfile uigetdir; rehash;
    end
    if ismember(scenario,[31 32 33])
        setappdata(0,'ceDepartureChoice','Cancel');
        writeStub('questdlg','function answer=questdlg(varargin); answer=getappdata(0,''ceDepartureChoice''); end');
        rehash;
    end
    if scenario==43
        recoveryFile=fullfile(folder,'synthetic.session.mat');
        transitionState.hash=ce.pipeline.fileFingerprint(recoveryFile);
        recoveryDraft=session; recoveryDraft.general.notes='Recovered viewer notes';
        journal=ce.curation.ViewerDraftJournal(folder); journal.checkpoint(recoveryFile,transitionState.hash,recoveryDraft);
        writeStub('questdlg','function answer=questdlg(varargin); if strcmp(varargin{2},''Recover unsaved edits''), answer=''Restore''; else, answer=''Discard''; end; end'); rehash;
    end
    if scenario==33
        transitionState.candidate=fullfile(folder,'candidate'); mkdir(transitionState.candidate);
        session.general.name='candidate.with.dots'; session.general.basePath=transitionState.candidate;
        session.extracellular.fileNameLFP='candidate.with.dots.lfp';
        ce.io.writeMat(fullfile(transitionState.candidate,'candidate.with.dots.session.mat'),struct('session',session));
        copyfile(fullfile(folder,'synthetic.dat'),fullfile(transitionState.candidate,'synthetic.dat'));
        copyfile(fullfile(folder,'synthetic.lfp'),fullfile(transitionState.candidate,'candidate.with.dots.lfp'));
        transitionState.invalid=fullfile(folder,'invalid'); mkdir(transitionState.invalid);
        invalidSession=session; invalidSession.general.name='invalid'; invalidSession.general.basePath=transitionState.invalid;
        invalidSession.extracellular.fileName='broken.dat';
        ce.io.writeMat(fullfile(transitionState.invalid,'invalid.session.mat'),struct('session',invalidSession));
        fid=fopen(fullfile(transitionState.invalid,'broken.dat'),'w'); fwrite(fid,1,'int32'); fclose(fid);
        writeStub('uigetfile','function [file,folder]=uigetfile(varargin); value=getappdata(0,''ceSwitchFile''); file=value.file; folder=value.folder; end'); rehash;
    end
    extensions={};
    if scenario==17, extensions={struct('id','extensionDemo','tab','other','build',@smokeSidebarSection)}; end
    setappdata(0,'ceUIRobustnessCallback',@exercise);
    try
        if ismember(scenario,[1 23 24 27 28 29 35 36 37 38 39 40 41]), [returned,~,status]=gui_session('edited-metadata.mat');
        elseif scenario<=3, [returned,~,status]=gui_session(session);
        else, NeuroScope2('basepath',folder,'basename','synthetic','layoutPreferencesFile',fullfile(folder,'layout.mat'),'sidebarExtensions',extensions); end
    catch exception
        failure=exception;
    end
    rmappdata(0,'ceUIRobustnessCallback');
    if isappdata(0,'ceDepartureChoice'), rmappdata(0,'ceDepartureChoice'); end
    if isappdata(0,'ceSwitchFile'), rmappdata(0,'ceSwitchFile'); end
    if ~isempty(failure), rethrow(failure); end
    assert(completed,'GUI test did not complete.');
    if ismember(scenario,[1 3 23 24 27 29 35 36 37 38 39 40 41])
        assert(status==0 && isequaln(returned,session),'Cancel/close must restore input metadata.');
    elseif scenario==28
        assert(status==1 && strcmp(returned.bookmarks(1).name,'Edited') && returned.bookmarks(1).time==2.5);
        assert(strcmp(baseline,ce.pipeline.fileFingerprint(file)));
    elseif scenario==2
        assert(status==1 && strcmp(returned.general.notes,'apply without saving'));
        assert(strcmp(baseline,ce.pipeline.fileFingerprint(file)));
    else
        assert(strcmp(fopen(sentinel),fullfile(folder,'unrelated-reader.txt')),'Viewer closed an unrelated file.'); fclose(sentinel);
    end
    if scenario==31
        assert(strcmp(transitionState.hash,ce.pipeline.fileFingerprint(fullfile(folder,'synthetic.session.mat'))));
    elseif scenario==26
        assert(strcmp(bookmarkExpected,ce.pipeline.fileFingerprint(bookmarkFile)), ...
            'Closing a stale viewer must preserve session metadata and bookmarks.');
    elseif scenario==18
        stored=load(fullfile(folder,'synthetic.session.mat'),'session');
        assert(isequal({stored.session.bookmarks.name},{'Start','Middle'}), ...
            'Closing the viewer must retain immediately saved bookmarks.');
    end
    summary.(sprintf('scenario%d',scenario))=true;
    fprintf('Passed UI smoke scenario %d.\n',scenario);
end
assert(strcmp(sourceHash,ce.pipeline.fileFingerprint(sourceFile)));
summary.sourceUnchanged=true; disp(summary);

    function exercise(~,~)
        if completed, return; end
        if ~isempty(dialogAction)
            child=gobjects(0);
            for title={'Channel tag','Brain region','Epoch','Behavior','Spike sorting','Time serie','Input','Analysis tag','Electrode group'}
                child=[child;findall(0,'Type','figure','Name',title{1})]; %#ok<AGROW>
            end
            if ~isempty(child), dialogAction(child(1)); return; end
        end
        figs=findall(0,'Type','figure'); fig=[];
        review=findall(0,'Type','figure','Tag','ceSessionImportReview');
        if ~isempty(review)
            table=findall(review,'Type','uitable'); assert(~isempty(table.Data));
            if scenario==24
                assert(any(strcmp(table.Data(:,1),'general.notes')));
                row=find(strcmp(table.Data(:,1),'general.notes'),1);
            else, row=1; end
            table.CellSelectionCallback([],struct('Indices',[row 2]));
            capture(review,'import-review');
            action=getappdata(0,'ceAuditImportAction');
            if strcmp(action,'close'), review.CloseRequestFcn([],[]);
            else
                button=findall(review,'Type','uicontrol','String',action); button.Callback([],[]);
            end
            return
        end
        if ismember(scenario,[14 15 16 17 18 20 21 22 30])
            for candidate=figs(:)'
                if startsWith(candidate.Name,'Session metadata')
                    editor=state(findCallback(candidate,'performStructValidation'));
                    metadataVisits=metadataVisits+1;
                    if scenario==30
                        e=editor.UI.bookmarkEditor;
                        if metadataVisits==1
                            e.Add.Callback([],[]); e.Table.Data{1,2}='Applied'; e.Table.Data{1,3}=2;
                        else
                            e.Table.Data{1,2}='Saved edit'; editor.UI.button.save.Callback([],[]);
                        end
                        editor.UI.button.ok.Callback([],[]);
                    else
                        editor.UI.button.cancel.Callback([],[]);
                    end
                    return
                end
            end
        end
        for candidate=figs(:)'
            if ((scenario<=3 || ismember(scenario,[23 24 27 28 29 35 36 37 38 39 40 41])) && startsWith(candidate.Name,'Session metadata')) || (scenario>3 && startsWith(candidate.Name,'NeuroScope2'))
                fig=candidate; break
            end
        end
        if isempty(fig), error('test:MissingFigure','The GUI reached its wait boundary without a figure.'); end
        try
            if scenario<=3 || ismember(scenario,[23 24 27 28 29 35 36 37 38 39 40 41])
                s=state(findCallback(fig,'performStructValidation'));
                if scenario==41
                    before=s.session;
                    points=struct('foldernames',{{'Second','First'}},'timestamps',[1.1 2;0 .9]);
                    ce.io.writeMat(fullfile(folder,[name,'.MergePoints.events.mat']),struct('MergePoints',points));
                    cb=findCallback(fig,'importEpochsIntervalsFromMergePoints');
                    setappdata(0,'ceAuditImportAction','Cancel'); cb([],[]);
                    current=state(findCallback(fig,'performStructValidation')); assert(isequaln(current.session,before));
                    setappdata(0,'ceAuditImportAction','Apply to draft'); cb([],[]);
                    current=state(findCallback(fig,'performStructValidation'));
                    assert(strcmp(current.session.epochs{1}.name,'First') && current.session.epochs{1}.stopTime==.9);
                    press(s.UI.tabs.chanCoords,'Generate');
                    current=state(findCallback(fig,'performStructValidation'));
                    assert(all(isfinite(current.session.extracellular.chanCoords.x)));
                    assert(strcmp(baseline,ce.pipeline.fileFingerprint(file))); s.UI.button.cancel.Callback([],[]);
                elseif scenario==40
                    before=s.session;
                    s.UI.table.inputs.Data{1,1}=true;
                    dialogAction=@(child) remainingDialog(child,'inputCancel'); press(s.UI.tabs.inputs,'Edit input'); dialogAction=[];
                    current=state(findCallback(fig,'performStructValidation')); assert(isequaln(before,current.session));
                    dialogAction=@(child) remainingDialog(child,'inputSave'); press(s.UI.tabs.inputs,'Edit input'); dialogAction=[];
                    current=state(findCallback(fig,'performStructValidation'));
                    assert(isequal(current.session.inputs.Light.channels,[8 3]) && isempty(current.session.inputs.Light.description));
                    assert(current.session.inputs.Light.custom==81);
                    s.UI.table.analysis.Data{1,1}=true;
                    dialogAction=@(child) remainingDialog(child,'analysisSave'); button=findall(fig,'Style','pushbutton','TooltipString','Edit selected analysis tag'); button.Callback(button,[]); dialogAction=[];
                    current=state(findCallback(fig,'performStructValidation'));
                    assert(isequal(current.session.analysisTags.Code,'001'));
                    s.UI.table.electrodeGroups.Data{1,1}=true;
                    button=findall(fig,'Style','pushbutton','Tag','electrodeGroups','String','Edit');
                    dialogAction=@(child) remainingDialog(child,'groupSave'); button.Callback(button,[]); dialogAction=[];
                    current=state(findCallback(fig,'performStructValidation'));
                    assert(current.session.extracellular.nElectrodeGroups==2 && isequal(current.session.extracellular.electrodeGroups.channels{1},[3 1]));
                    s.UI.table.electrodeGroups.Data{1,1}=true;
                    button=findall(fig,'Style','pushbutton','Tag','electrodeGroups','String',char(8595)); button.Callback(button,[]);
                    current=state(findCallback(fig,'performStructValidation'));
                    assert(isequal(current.session.extracellular.electrodeGroups.channels{2},[3 1]));
                    assert(current.session.brainRegions.CA1.electrodeGroups==2);

                    assert(strcmp(baseline,ce.pipeline.fileFingerprint(file))); s.UI.button.cancel.Callback([],[]);
                elseif scenario==39
                    before=s.session;
                    row=find(strcmp(s.UI.table.timeSeries.Data(:,2),'customStream'),1);
                    s.UI.table.timeSeries.Data{row,1}=true;
                    dialogAction=@(child) recordDialog(child,'timeSeries','repairPrecision'); press(s.UI.tabs.inputs,'Edit time serie'); dialogAction=[];
                    current=state(findCallback(fig,'performStructValidation'));
                    expected=before.timeSeries; expected.customStream.precision='int16';
                    assert(isequaln(current.session.timeSeries,expected),'Editing a custom stream must retain its identity and other streams.');
                    s.UI.table.spikeSorting.Data{1,1}=true;
                    dialogAction=@(child) recordDialog(child,'sorting','preserveChoices'); press(s.UI.tabs.spikeSorting,'Edit sorting'); dialogAction=[];
                    current=state(findCallback(fig,'performStructValidation'));
                    assert(isequaln(current.session.spikeSorting,before.spikeSorting),'Custom sorting choices must not default to a built-in format.');
                    assert(strcmp(baseline,ce.pipeline.fileFingerprint(file))); s.UI.button.cancel.Callback([],[]);
                elseif scenario==37
                    kinds={'epoch','tracking','sorting','timeSeries'};
                    collections={'epochs','behavioralTracking','spikeSorting','timeSeries'};
                    tables={s.UI.table.epochs,s.UI.table.behaviors,s.UI.table.spikeSorting,s.UI.table.timeSeries};
                    tabs={s.UI.tabs.epochs,s.UI.tabs.behaviors,s.UI.tabs.spikeSorting,s.UI.tabs.inputs};
                    editLabels={'Edit','Edit tracking','Edit sorting','Edit time serie'};
                    badColumns=[5 6 5 6]; badValues={'-1','-1','5','0'};
                    clearColumns=[4 4 5 7];
                    for k=1:4
                        for action={'invalidCancel','invalidClose','save'}
                            tables{k}.Data{1,1}=true;
                            current=state(findCallback(fig,'performStructValidation')); before=current.session;
                            dialogAction=@(child) recordDialog(child,kinds{k},action{1}); press(tabs{k},editLabels{k}); dialogAction=[];
                            current=state(findCallback(fig,'performStructValidation'));
                            if ~strcmp(action{1},'save'), assert(isequaln(current.session,before)); end
                        end
                        record=firstRecord(current.session,collections{k}); assert(record.customSentinel==70+k);
                        if k==1, assert(record.startTime==0 && record.stopTime==1 && isempty(record.notes));
                        elseif k==2, assert(isempty(record.epoch) && isempty(record.framerate) && isempty(record.equipment));
                        elseif k==3, assert(isequal(record.channels,[4 2]) && strcmp(record.relativePath,'group/phy2') && record.manuallyCurated==1);
                        else, assert(record.sr==1000 && record.nSamples==0 && record.leastSignificantBit==0 && isempty(record.equipment)); end
                        before=current.session;
                        tables{k}.CellEditCallback(tables{k},struct('Indices',[1 badColumns(k)],'NewData',nan,'EditData',badValues{k}));
                        current=state(findCallback(fig,'performStructValidation')); assert(isequaln(current.session,before));
                        tables{k}.CellEditCallback(tables{k},struct('Indices',[1 clearColumns(k)],'NewData',nan,'EditData',''));
                        current=state(findCallback(fig,'performStructValidation')); record=firstRecord(current.session,collections{k});
                        fields={'startTime','epoch','channels','nSamples'}; assert(isempty(record.(fields{k})));
                    end
                    s.UI.table.epochs.CellEditCallback(s.UI.table.epochs,struct('Indices',[1 9],'NewData','new stimulus','EditData','new stimulus'));
                    current=state(findCallback(fig,'performStructValidation'));
                    assert(strcmp(current.session.epochs{1}.stimuli,'new stimulus') && strcmp(s.UI.table.epochs.Data{1,9},'new stimulus'));
                    for k=1:2
                        duplicateLabels={'Duplicate','Duplicate tracking'};
                        for action={'duplicateCancel','duplicateSave'}
                            tables{k}.Data(:,1)={false}; tables{k}.Data{1,1}=true;
                            current=state(findCallback(fig,'performStructValidation')); before=current.session;
                            dialogAction=@(child) recordDialog(child,kinds{k},action{1}); press(tabs{k},duplicateLabels{k}); dialogAction=[];
                            current=state(findCallback(fig,'performStructValidation'));
                            if strcmp(action{1},'duplicateCancel'), assert(isequaln(current.session,before));
                            else
                                records=current.session.(collections{k}); assert(numel(records)==numel(before.(collections{k}))+1 && records{end}.customSentinel==70+k);
                            end
                        end
                    end
                    before=current.session;
                    dialogAction=@(child) recordDialog(child,'timeSeries','collision'); press(s.UI.tabs.inputs,'Add time serie'); dialogAction=[];
                    current=state(findCallback(fig,'performStructValidation')); assert(isequaln(current.session,before));
                    assert(strcmp(baseline,ce.pipeline.fileFingerprint(file))); s.UI.button.cancel.Callback([],[]);
                elseif scenario==38
                    s.UI.table.behaviors.Data{1,1}=true;
                    dialogAction=@(child) recordDialog(child,'tracking','noEpoch'); press(s.UI.tabs.behaviors,'Edit tracking'); dialogAction=[];
                    current=state(findCallback(fig,'performStructValidation'));
                    assert(isempty(current.session.epochs) && isempty(current.session.behavioralTracking{1}.epoch));
                    assert(current.session.behavioralTracking{1}.framerate==15);
                    assert(strcmp(baseline,ce.pipeline.fileFingerprint(file))); s.UI.button.cancel.Callback([],[]);
                elseif scenario==35
                    before=s.session; table=s.UI.table.surgeries; table.Data{1,1}=true;
                    edit=findall(fig,'Style','pushbutton','Tag','surgeries','String','Edit');
                    add=findall(fig,'Style','pushbutton','Tag','surgeries','String','Add');
                    edit.Callback(edit,[]); child=findall(0,'Type','figure','Name','Surgeries');
                    set(findall(child,'Tag','date'),'String','changed'); set(findall(child,'Tag','start_time'),'String','');
                    press(child,'Save'); assert(isgraphics(child));
                    current=state(findCallback(fig,'performStructValidation')); assert(isequaln(current.session,before));
                    press(child,'Cancel'); assert(~isgraphics(child));
                    edit.Callback(edit,[]); child=findall(0,'Type','figure','Name','Surgeries');
                    set(findall(child,'Tag','weight'),'String','1+1'); press(child,'Save'); assert(isgraphics(child));
                    current=state(findCallback(fig,'performStructValidation')); assert(isequaln(current.session,before));
                    child.CloseRequestFcn([],[]); assert(~isgraphics(child));
                    add.Callback(add,[]); child=findall(0,'Type','figure','Name','Surgeries');
                    set(findall(child,'Tag','date'),'String','new'); press(child,'Save'); assert(isgraphics(child));
                    current=state(findCallback(fig,'performStructValidation'));
                    assert(isequaln(current.session,before) && size(table.Data,1)==1,'Failed Add must not leave a partial record.');
                    press(child,'Cancel');
                    edit.Callback(edit,[]); child=findall(0,'Type','figure','Name','Surgeries');
                    set(findall(child,'Tag','weight'),'String','26.5'); set(findall(child,'Tag','notes'),'String','');
                    press(child,'Save'); assert(~isgraphics(child));
                    current=state(findCallback(fig,'performStructValidation')); record=current.session.animal.surgeries{1};
                    assert(record.weight==26.5 && isempty(record.notes) && record.customSentinel==42);
                    table.Data{1,5}=nan; table.CellEditCallback(table,struct('Indices',[1 5],'NewData',nan,'PreviousData',26.5));
                    current=state(findCallback(fig,'performStructValidation'));
                    assert(current.session.animal.surgeries{1}.weight==26.5 && table.Data{1,5}==26.5);
                    assert(strcmp(baseline,ce.pipeline.fileFingerprint(file))); s.UI.button.cancel.Callback([],[]);
                elseif scenario==36
                    before=s.session; s.UI.table.tags.Data{1,1}=true;
                    dialogAction=@(child) assignmentDialog(child,'invalidCancel'); press(fig,'Edit tag'); dialogAction=[];
                    current=state(findCallback(fig,'performStructValidation')); assert(isequaln(current.session,before));
                    dialogAction=@(child) assignmentDialog(child,'save'); press(fig,'Edit tag'); dialogAction=[];
                    current=state(findCallback(fig,'performStructValidation'));
                    assert(isequal(current.session.channelTags.Theta.channels,[4 2]) && current.session.channelTags.Theta.customSentinel==55);
                    before=current.session;
                    s.UI.table.brainRegion.Data{1,1}=true;
                    dialogAction=@(child) assignmentDialog(child,'invalidCancel'); press(fig,'Edit region'); dialogAction=[];
                    current=state(findCallback(fig,'performStructValidation'));
                    assert(isequaln(current.session,before),'Cancel region must not reset unrelated unsaved tag changes.');
                    dialogAction=@(child) assignmentDialog(child,'invalidClose'); press(fig,'Edit region'); dialogAction=[];
                    current=state(findCallback(fig,'performStructValidation')); assert(isequaln(current.session,before));
                    dialogAction=@(child) assignmentDialog(child,'clear'); press(fig,'Edit region'); dialogAction=[];
                    current=state(findCallback(fig,'performStructValidation')); record=current.session.brainRegions.CA1;
                    assert(isempty(record.channels) && isempty(record.electrodeGroups) && record.customSentinel==66 && strcmp(record.notes,'keep'));
                    s.UI.table.tags.CellEditCallback(s.UI.table.tags,struct('Indices',[1 3],'EditData','0 1','NewData','0 1'));
                    current=state(findCallback(fig,'performStructValidation')); assert(isequal(current.session.channelTags.Theta.channels,[4 2]));
                    s.UI.table.brainRegion.CellEditCallback(s.UI.table.brainRegion,struct('Indices',[1 4],'EditData','3','NewData','3'));
                    current=state(findCallback(fig,'performStructValidation')); assert(isempty(current.session.brainRegions.CA1.electrodeGroups));
                    dialogAction=@(child) assignmentDialog(child,'invalidName'); press(fig,'Add tag'); dialogAction=[];
                    assert(strcmp(baseline,ce.pipeline.fileFingerprint(file))); s.UI.button.cancel.Callback([],[]);
                elseif ismember(scenario,[27 28 29])
                    s.UI.buttons.bookmarks.Callback(s.UI.buttons.bookmarks,[]); drawnow;
                    e=s.UI.bookmarkEditor; assert(size(e.Table.Data,1)==2);
                    e.Table.Data{1,2}='Edited'; e.Table.Data{1,3}=2.5;
                    e.Add.Callback([],[]); e.Table.Data{2,1}=true; e.Remove.Callback([],[]);
                    assert(size(e.Table.Data,1)==2);
                    e.Table.Data{2,2}='edited'; s.UI.button.save.Callback([],[]);
                    assert(strcmp(baseline,ce.pipeline.fileFingerprint(file)) && strcmp(e.Table.Data{2,2},'edited'));
                    e.Table.Data{2,2}='Third'; e.Table.Data{2,3}=nan; s.UI.button.ok.Callback([],[]);
                    assert(isgraphics(fig) && isnan(e.Table.Data{2,3}));
                    e.Table.Data{2,3}=3; e.Table.CellEditCallback([],struct('Indices',[2 3])); capture(fig,'session-bookmarks');
                    if scenario==28
                        s.UI.button.ok.Callback([],[]);
                    else
                        if scenario==29
                            s.UI.button.save.Callback([],[]); stored=load(file);
                            assert(contains(e.Status.String,'Bookmarks saved'));
                            assert(strcmp(stored.session.bookmarks(1).name,'Edited') && stored.session.bookmarks(1).time==2.5);
                            stored.session.general.notes='External metadata'; ce.io.writeMat(file,stored);
                            before=ce.pipeline.fileFingerprint(file); e.Table.Data{1,3}=4;
                            s.UI.button.save.Callback([],[]);
                            assert(strcmp(before,ce.pipeline.fileFingerprint(file)) && e.Table.Data{1,3}==4);
                        else
                            assert(strcmp(baseline,ce.pipeline.fileFingerprint(file)));
                        end
                        s.UI.button.cancel.Callback([],[]);
                    end
                elseif scenario==24
                    before=s.session; s.UI.edit.notes.String='unsaved draft';
                    importAction=findCallback(fig,'importMetadataTemplate');
                    setappdata(0,'ceAuditImportAction','Cancel'); importAction([],[]);
                    current=state(findCallback(fig,'performStructValidation')); assert(isequaln(current.session,before));
                    assert(strcmp(s.UI.edit.notes.String,'unsaved draft'));
                    setappdata(0,'ceAuditImportAction','close'); importAction([],[]);
                    assert(strcmp(s.UI.edit.notes.String,'unsaved draft'));
                    setappdata(0,'ceAuditImportAction','Apply to draft'); importAction([],[]);
                    current=state(findCallback(fig,'performStructValidation')); assert(strcmp(current.session.general.notes,'imported notes'));
                    assert(isequaln(current.session.custom.previewSentinel,[1 nan 3]));
                    assert(strcmp(baseline,ce.pipeline.fileFingerprint(file)));
                    s.UI.edit.notes.String='preserve invalid input'; s.UI.edit.sr.String='bad number';
                    importAction([],[]); assert(strcmp(s.UI.edit.sr.String,'bad number') && strcmp(s.UI.edit.notes.String,'preserve invalid input'));
                    s.UI.edit.sr.String='100';
                    setappdata(0,'ceAuditImportFailure',true); importAction([],[]);
                    assert(strcmp(s.UI.edit.notes.String,'preserve invalid input')); rmappdata(0,'ceAuditImportFailure');
                    for action={'importGroupsFromXML','importKlustaviewa','importOpenEphysSettingsFile','importPhy','detectOpenEphysSession'}
                        cb=findCallback(fig,action{1}); cb([],[]);
                    end
                    assert(strcmp(s.UI.edit.notes.String,'preserve invalid input'));
                    % A real MAT template must supply general fields and preserve identity/custom fields.
                    loadAction=findCallback(fig,'loadSessionTemplate'); loadAction([],[]);
                    current=state(findCallback(fig,'performStructValidation'));
                    assert(strcmp(current.session.general.location,'template lab') && isempty(s.UI.edit.notes.String));
                    assert(strcmp(current.session.general.name,before.general.name));
                    assert(isequaln(current.session.custom.previewSentinel,[1 nan 3]));
                    assert(strcmp(baseline,ce.pipeline.fileFingerprint(file)));
                    s.UI.button.cancel.Callback([],[]);
                elseif scenario==23
                    assert(isempty(s.UI.preview),'Preview must be lazy.');
                    before=s.session; rawHash=ce.pipeline.fileFingerprint(fullfile(folder,'preview.dat'));
                    s.UI.edit.notes.String='Unsaved preview notes'; s.UI.edit.sr.String='invalid';
                    s.UI.buttons.preview.Callback(s.UI.buttons.preview,[]);
                    current=state(findCallback(fig,'performStructValidation')); view=current.UI.preview;
                    assert(isempty(view.Model) && strcmp(view.Checks(1).path,'extracellular.sr'));
                    assert(isequaln(current.session,before) && strcmp(current.UI.edit.notes.String,'Unsaved preview notes'));
                    view.Issues.CellSelectionCallback([],struct('Indices',[1 2]));
                    current=state(findCallback(fig,'performStructValidation')); assert(strcmp(current.tabsList{current.UI.activeTab},'extracellular'));
                    s.UI.edit.sr.String='100'; s.UI.buttons.preview.Callback(s.UI.buttons.preview,[]);
                    assert(view.Model.report.valid && view.Model.fileBytes==1600 && isequal(view.Model.probe.ids,[1;3;4]));
                    assert(contains(view.Target.String,'edited-metadata.mat') && any(strcmp({view.Checks.code},'EpochOverlap')));
                    view.Groups.Value=2; view.Groups.Callback([],[]);
                    view.Probe.ButtonDownFcn([],struct('IntersectionPoint',[20 0 0]));
                    assert(s.UI.channelGroups.SelectedTab==s.UI.tabs.spikeGroups && s.UI.table.spikeGroups.Data{2,1});
                    s.UI.buttons.preview.Callback(s.UI.buttons.preview,[]);
                    rows=findobj(view.EpochAxes,'Type','patch'); rows(1).ButtonDownFcn([],[]);
                    assert(any([s.UI.table.epochs.Data{:,1}]));
                    s.UI.buttons.preview.Callback(s.UI.buttons.preview,[]);
                    view.Groups.Value=3; view.Groups.Callback([],[]);
                    assert(isequal(view.Model.annotations(1).channels,[1 2 3]));
                    view.Probe.ButtonDownFcn([],struct('IntersectionPoint',[0 0 0]));
                    current=state(findCallback(fig,'performStructValidation'));
                    assert(strcmp(current.tabsList{current.UI.activeTab},'brainRegions') && s.UI.table.brainRegion.Data{1,1});
                    s.UI.buttons.preview.Callback(s.UI.buttons.preview,[]);
                    assert(view.Groups.Value==3 && isequal(view.BadSites.UserData,[3;4]));
                    view.BadSites.ButtonDownFcn([],[]);
                    current=state(findCallback(fig,'performStructValidation'));
                    assert(strcmp(current.tabsList{current.UI.activeTab},'channelTags') && s.UI.table.tags.Data{1,1});
                    s.UI.buttons.preview.Callback(s.UI.buttons.preview,[]);
                    view.ShowBad.Value=0; view.ShowBad.Callback([],[]); assert(isempty(view.BadSites));
                    view.ShowBad.Value=1; view.ShowBad.Callback([],[]);
                    % Cross-field warnings are advisory and the preview never writes.
                    s.UI.edit.nSamples.String='199'; s.UI.buttons.preview.Callback(s.UI.buttons.preview,[]);
                    assert(any(strcmp({view.Checks.code},'SampleCountMismatch')));
                    assert(strcmp(baseline,ce.pipeline.fileFingerprint(file)));
                    assert(strcmp(rawHash,ce.pipeline.fileFingerprint(fullfile(folder,'preview.dat'))));
                    current=state(findCallback(fig,'performStructValidation')); assert(isequaln(current.session,before));
                    for size1={[980 740],[780 550]}
                        fig.Position=[50 50 size1{1}]; drawnow; capture(fig,sprintf('session-preview-%d',size1{1}(1)));
                    end
                    s.UI.button.cancel.Callback([],[]);
                elseif scenario==1
                    s.UI.edit.sr.String='not-a-number'; s.UI.button.save.Callback([],[]);
                    assert(strcmp(baseline,ce.pipeline.fileFingerprint(file)));
                    s.UI.button.ok.Callback([],[]); assert(isgraphics(fig));
                    assert(strcmp(s.UI.edit.sr.String,'not-a-number'));
                    s.UI.edit.sr.String=num2str(session.extracellular.sr);
                    s.UI.edit.notes.String='saved by smoke test'; s.UI.button.save.Callback([],[]);
                    stored=load(file,'session'); assert(strcmp(stored.session.general.notes,'saved by smoke test'));
                    backups=dir(fullfile(folder,'revisions_session','*.mat')); assert(~isempty(backups));
                    assert(any(arrayfun(@(item) strcmp(baseline,ce.pipeline.fileFingerprint(fullfile(item.folder,item.name))),backups)));
                    % A second writer must be rejected, with typed edits retained.
                    changed=stored.session; changed.general.notes='external change'; ce.io.writeMat(file,struct('session',changed));
                    external=ce.pipeline.fileFingerprint(file);
                    s.UI.edit.notes.String='unsaved edit'; s.UI.button.save.Callback([],[]);
                    assert(strcmp(external,ce.pipeline.fileFingerprint(file)) && strcmp(s.UI.edit.notes.String,'unsaved edit'));
                    s.UI.button.cancel.Callback([],[]);
                elseif scenario==2
                    s.UI.edit.notes.String='apply without saving'; s.UI.button.ok.Callback([],[]); assert(~isgraphics(fig));
                else
                    % Cancel a destination picker, then close with the title-bar action.
                    s.UI.edit.basepath.String=fullfile(folder,'missing'); s.UI.button.save.Callback([],[]);
                    assert(strcmp(baseline,ce.pipeline.fileFingerprint(file)) && isgraphics(fig));
                    fig.CloseRequestFcn([],[]);
                end
                completed=true;
            else
                s=state(findCallback(fig,'loadFromFile'));
                if scenario==42
                    if phase==0
                        s.UI.panel.spikes.showSpikes.Callback([],[]);
                        s.UI.panel.cell_metrics.useMetrics.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile'));
                        assert(isequal(current.UI.metricToSpike,[3 1 4 2]));
                        assert(isequal(current.data.cell_metrics.UID,[53 91 8 17]));
                        s.UI.table.cells.Data(:,1)={false}; s.UI.table.cells.Data{1,1}=true;
                        s.UI.table.cells.CellEditCallback(s.UI.table.cells,[]);
                        phase=1; return
                    end
                    assert(all(s.spikes_raster.UID==3) && ~isempty(s.spikes_raster.UID));
                    assert(isequal(s.UI.params.subsetTable,3));
                    s.UI.menu.cellExplorer.saveCellMetrics.MenuSelectedFcn([],[]);
                    saved=load(fullfile(folder,'synthetic.cell_metrics.cellinfo.mat'));
                    assert(isequal(saved.cell_metrics.UID,[53 91 8 17]));
                    completed=true; fig.CloseRequestFcn([],[]); return
                elseif scenario==43
                    assert(strcmp(s.data.session.general.notes,'Recovered viewer notes'));
                    assert(~strcmp(s.UI.savedDraft.session.general.notes,'Recovered viewer notes'));
                    assert(strcmp(transitionState.hash,ce.pipeline.fileFingerprint(recoveryFile)));
                    completed=true; fig.CloseRequestFcn([],[]);
                    probe=ce.curation.ViewerDraftJournal(folder); assert(isempty(probe.discover(recoveryFile)));
                    assert(strcmp(transitionState.hash,ce.pipeline.fileFingerprint(recoveryFile))); return
                elseif scenario==34
                    names={'spikePcaInset','spikeAmplitudeInset','spikeCountInset','spikeMatrixInset'};
                    if phase==0
                        s.UI.panel.spikes.showSpikes.Value=1; s.UI.panel.spikes.showSpikes.Callback([],[]);
                        s.UI.panel.general.detectSpikes.Value=1;
                        s.UI.panel.general.detectThreshold.String='-20'; s.UI.panel.general.detectThreshold.Callback([],[]);
                        s.UI.panel.spikes.PCA_electrodeGroup.String='1 2';
                        s.UI.panel.spikes.PCA_electrodeGroup.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile')); assert(~current.UI.settings.showSpikesPCAspace);
                        s.UI.panel.spikes.PCA_electrodeGroup.String='1';
                        s.UI.panel.spikes.showSpikesPCAspace.Value=1; s.UI.panel.spikes.showSpikesPCAspace.Callback([],[]);
                        s.UI.panel.spikes.showSpikeMatrix.Value=1; s.UI.panel.spikes.showSpikeMatrix.Callback([],[]);
                        for action={'showDetectedSpikesPCAspace','showDetectedSpikesAmplitudeDistribution','showDetectedSpikesCountAcrossChannels'}
                            callback=findCallback(fig,action{1}); callback([],[]);
                        end
                        s.UI.elements.lower.time.String='0'; s.UI.elements.lower.time.Callback([],[]);
                        phase=1; return
                    elseif phase==1
                        for k=1:numel(names)
                            view=s.UI.(names{k}); assert(isvalid(view) && strcmp(view.Background.Visible,'on'));
                            transitionState.(names{k})=view;
                        end
                        assert(~isempty(s.UI.spikePcaInset.Coefficients{1}) && ~isempty(s.UI.spikePcaInset.Coefficients{2}));
                        v=s.UI.spikeCountInset; counts=zeros(1,16);
                        for channel=s.UI.channelOrder, counts(channel)=sum(s.raster.channel==channel); end
                        assert(isequal(v.Values,counts) && sum(counts)>0);
                        point=v.Points(1); channel=point.UserData(1);
                        point.ButtonDownFcn(point,struct('IntersectionPoint',[point.XData(1) point.YData(1) 0]));
                        current=state(findCallback(fig,'loadFromFile'));
                        assert(current.UI.channelSelection==channel && ~isempty(findall(s.UI.plot_axis1,'Tag','ceChannelQualityHighlight')));
                        v.Selection.ButtonDownFcn([],[]); current=state(findCallback(fig,'loadFromFile')); assert(isempty(current.UI.channelSelection));
                        idx=s.data.spikes.spindices(:,1)>s.UI.t0 & s.data.spikes.spindices(:,1)<s.UI.t0+s.UI.settings.windowDuration;
                        counts=histcounts(s.data.spikes.spindices(idx,2),1:5);
                        image=s.UI.spikeMatrixInset.Image; ids=image.UserData;
                        assert(isequal(image.CData(ids>0),reshape(counts(ids(ids>0)),[],1)));
                        s.UI.panel.general.detectThreshold.String='-1000000'; s.UI.panel.general.detectThreshold.Callback([],[]);
                        s.UI.elements.lower.time.String='3'; s.UI.elements.lower.time.Callback([],[]);
                        phase=2; return
                    elseif phase==2
                        for k=1:numel(names), assert(s.UI.(names{k})==transitionState.(names{k})); end
                        assert(isempty(s.UI.spikePcaInset.Coefficients{2}) && ~isempty(s.UI.spikePcaInset.Coefficients{1}));
                        assert(isempty(s.UI.spikeAmplitudeInset.Curve.XData));
                        assert(all(s.UI.spikeCountInset.Values==0) && isequal(s.UI.spikeCountInset.Axes.YLim,[0 1]));
                        s.UI.panel.general.detectSpikes.Value=0; s.UI.panel.general.detectThreshold.Callback([],[]);
                        s.UI.cellSelectionControls.none.Callback(s.UI.cellSelectionControls.none,[]);
                        phase=3; return
                    elseif phase==3
                        assert(~isfield(s.ephys,'filt'),'Detection samples from a previous window must not remain cached.');
                        assert(strcmp(s.UI.spikeAmplitudeInset.Background.Visible,'off') && strcmp(s.UI.spikeCountInset.Background.Visible,'off'));
                        assert(~any(s.UI.spikeMatrixInset.Image.CData(:)) && ~isempty(s.UI.spikeMatrixInset.Status.String));
                        s.UI.panel.spikes.showSpikeMatrix.Value=0; s.UI.panel.spikes.showSpikeMatrix.Callback([],[]);
                        s.UI.panel.spikes.showSpikesPCAspace.Value=0; s.UI.panel.spikes.showSpikesPCAspace.Callback([],[]);
                        phase=4; return
                    elseif phase==4
                        for k=1:numel(names), assert(strcmp(s.UI.(names{k}).Background.Visible,'off')); end
                        s.UI.cellSelectionControls.all.Callback(s.UI.cellSelectionControls.all,[]);
                        s.UI.panel.spikes.showSpikeMatrix.Value=1; s.UI.panel.spikes.showSpikeMatrix.Callback([],[]);
                        s.UI.panel.spikes.showSpikesPCAspace.Value=1; s.UI.panel.spikes.showSpikesPCAspace.Callback([],[]);
                        s.UI.panel.general.plotStyle.Value=4; s.UI.panel.general.plotStyle.Callback([],[]);
                        phase=5; return
                    else
                        assert(s.ephys.sr==1000 && ~isfield(s.ephys,'filt'));
                        assert(s.UI.spikeMatrixInset==transitionState.spikeMatrixInset && s.UI.spikePcaInset==transitionState.spikePcaInset);
                        fig.WindowState='normal'; fig.Position=[100 100 1000 700]; drawnow;
                        for k=[1 4]
                            v=s.UI.(names{k}); v.resize(); bounds=getpixelposition(s.UI.plot_axis1); box=getpixelposition(v.Panel);
                            assert(box(1)>=bounds(1) && box(1)+box(3)<=bounds(1)+bounds(3));
                        end
                    end
                elseif scenario==31
                    file=fullfile(folder,'synthetic.session.mat'); before=ce.pipeline.fileFingerprint(file);
                    s.UI.panel.notes.text.String='Unsaved close draft'; % Close must flush an uncommitted edit control.
                    fig.CloseRequestFcn([],[]); assert(isgraphics(fig));
                    current=state(findCallback(fig,'loadFromFile')); assert(strcmp(current.data.session.general.notes,'Unsaved close draft'));
                    assert(strcmp(before,ce.pipeline.fileFingerprint(file)));
                    setappdata(0,'ceDepartureChoice','Save');
                    external=load(file); external.session.general.notes='External notes'; ce.io.writeMat(file,external);
                    transitionState.hash=ce.pipeline.fileFingerprint(file);
                    fig.CloseRequestFcn([],[]); assert(isgraphics(fig));
                    current=state(findCallback(fig,'loadFromFile')); assert(strcmp(current.data.session.general.notes,'Unsaved close draft'));
                    assert(strcmp(transitionState.hash,ce.pipeline.fileFingerprint(file)));
                    setappdata(0,'ceDepartureChoice','Discard'); completed=true; fig.CloseRequestFcn([],[]); return
                elseif scenario==32
                    row=find(strcmp(s.UI.data.detectecFiles.events,'layout'));
                    s.UI.table.events_data.Data{row,3}=true;
                    s.UI.table.events_data.CellEditCallback(s.UI.table.events_data,struct('Indices',[row 3],'EditData',true));
                    s.UI.panel.events.eventNumber.String='2'; s.UI.panel.events.eventNumber.Callback([],[]);
                    s.UI.panel.events.flagEvent.Callback([],[]);
                    current=state(findCallback(fig,'loadFromFile')); assert(isequal(current.data.events.layout.flagged,2));
                    eventFile=fullfile(folder,'synthetic.layout.events.mat'); before=ce.pipeline.fileFingerprint(eventFile);
                    s.UI.panel.events.saveEvent.Callback([],[]);
                    current=state(findCallback(fig,'loadFromFile')); stored=load(eventFile);
                    assert(isequal(stored.layout.flagged,2) && ~strcmp(before,current.UI.eventRevisions.layout));
                    s.UI.panel.events.flagEvent.Callback([],[]); % New dirty event draft.
                    external=load(eventFile); external.layout.externalNote='external'; ce.io.writeMat(eventFile,external);
                    eventHash=ce.pipeline.fileFingerprint(eventFile);
                    s.UI.panel.events.saveEvent.Callback([],[]);
                    assert(strcmp(eventHash,ce.pipeline.fileFingerprint(eventFile)));
                    s.UI.panel.spikes.showSpikes.Callback([],[]); s.UI.panel.cell_metrics.useMetrics.Callback([],[]);
                    current=state(findCallback(fig,'loadFromFile'));
                    metricFile=fullfile(folder,'synthetic.cell_metrics.cellinfo.mat'); metricHash=current.UI.metricRevision;
                    s.UI.menu.cellExplorer.saveCellMetrics.MenuSelectedFcn([],[]);
                    current=state(findCallback(fig,'loadFromFile'));
                    assert(~strcmp(metricHash,current.UI.metricRevision));
                    external=load(metricFile); external.cell_metrics.labels{1}='External label'; ce.io.writeMat(metricFile,external);
                    metricHash=ce.pipeline.fileFingerprint(metricFile);
                    s.UI.menu.cellExplorer.saveCellMetrics.MenuSelectedFcn([],[]);
                    assert(strcmp(metricHash,ce.pipeline.fileFingerprint(metricFile)));
                    % Save metadata succeeds before the event conflict; only that draft becomes clean.
                    s.UI.panel.notes.text.String='Saved before event conflict'; s.UI.panel.notes.text.Callback([],[]);
                    setappdata(0,'ceDepartureChoice','Save'); fig.CloseRequestFcn([],[]); assert(isgraphics(fig));
                    current=state(findCallback(fig,'loadFromFile'));
                    changes=ce.curation.neuroscopeDraftChanges(current.data,current.UI.savedDraft);
                    assert(~changes.session && isequal(changes.events,{'layout'}));
                    assert(strcmp(eventHash,ce.pipeline.fileFingerprint(eventFile)));
                    setappdata(0,'ceDepartureChoice','Discard'); completed=true; fig.CloseRequestFcn([],[]); return
                elseif scenario==33
                    if phase==0
                        transitionState.original=fig;
                        file=fullfile(folder,'synthetic.session.mat'); before=ce.pipeline.fileFingerprint(file);
                        s.UI.panel.notes.text.String='Retained switch draft'; s.UI.panel.notes.text.Callback([],[]);
                        switchFile=findCallback(fig,'loadFromRecentFiles');
                        switchFile(struct('Text',fullfile(transitionState.candidate,'candidate.with.dots')),[]);
                        assert(isgraphics(fig) && strcmp(before,ce.pipeline.fileFingerprint(file)));
                        setappdata(0,'ceDepartureChoice','Discard');
                        readerIds=fopen('all');
                        switchFile(struct('Text',fullfile(transitionState.invalid,'invalid.mat')),[]);
                        assert(isequal(sort(fopen('all')),sort(readerIds)),'Failed candidate leaked file readers.');
                        assert(isgraphics(fig) && strcmp(before,ce.pipeline.fileFingerprint(file)) && strcmp(pwd,folder));
                        current=state(findCallback(fig,'loadFromFile'));
                        assert(strcmp(current.data.session.general.notes,'Retained switch draft') && isequal(current.ephys.raw,s.ephys.raw));
                        allFigures=findall(0,'Type','figure'); names=get(allFigures,'Name');
                        if ischar(names), names={names}; end
                        assert(sum(startsWith(names,'NeuroScope2'))==1,'Failed candidate leaked a figure.');
                        setappdata(0,'ceDepartureChoice','Save'); phase=1;
                        switchFile(struct('Text',fullfile(transitionState.candidate,'candidate.with.dots')),[]);
                        assert(~isgraphics(fig)); return
                    else
                        assert(strcmp(s.UI.data.basename,'candidate.with.dots') && ~isgraphics(transitionState.original));
                        stored=load(fullfile(folder,'synthetic.session.mat'));
                        assert(strcmp(stored.session.general.notes,'Retained switch draft'));
                        if phase==1
                            setappdata(0,'ceSwitchFile',struct('file','candidate.with.dots.lfp','folder',transitionState.candidate));
                            phase=2; openFile=findCallback(fig,'loadFromFile'); openFile([],[]);
                            assert(~isgraphics(fig)); return
                        end
                        assert(s.UI.settings.plotStyle==4 && s.ephys.sr==1000,'Selecting an LFP file must retain the stream choice.');
                        completed=true; fig.CloseRequestFcn([],[]); return
                    end
                elseif scenario==30
                    file=fullfile(folder,'synthetic.session.mat'); before=ce.pipeline.fileFingerprint(file);
                    edit=findCallback(fig,'viewSessionMetaData'); edit([],[]);
                    current=state(findCallback(fig,'loadFromFile'));
                    assert(strcmp(before,ce.pipeline.fileFingerprint(file)) && metadataVisits==1);
                    assert(strcmp(current.UI.bookmarkStore.Entries(1).name,'Applied'));
                    assert(isequal(current.data.session.bookmarks,current.UI.bookmarkStore.Entries));
                    controls=current.UI.bookmarkControls; controls.name.String='Added after Apply'; controls.add.Callback([],[]);
                    stored=load(file); assert(strcmp(stored.session.bookmarks(1).name,'Applied') && numel(stored.session.bookmarks)==2);
                    edit([],[]); current=state(findCallback(fig,'loadFromFile'));
                    assert(metadataVisits==2 && strcmp(current.UI.bookmarkStore.Entries(1).name,'Saved edit'));
                    controls.name.String='Added after Save'; controls.add.Callback([],[]);
                    stored=load(file); assert(numel(stored.session.bookmarks)==3 && strcmp(stored.session.bookmarks(1).name,'Saved edit'));
                elseif scenario==26
                    controls=s.UI.bookmarkControls;
                    assert(strcmp(bookmarkBaseline,ce.pipeline.fileFingerprint(bookmarkFile)), ...
                        'Opening a recording must not migrate or write bookmarks.');
                    assert(s.UI.bookmarkStore.CanImport && isempty(s.UI.bookmarkStore.Entries));
                    % Import changes only the persisted bookmarks, retaining a local metadata draft.
                    s.UI.panel.notes.text.String='Unsaved notes'; s.UI.panel.notes.text.Callback([],[]);
                    controls.import.Callback([],[]);
                    current=state(findCallback(fig,'loadFromFile')); stored=load(bookmarkFile);
                    assert(strcmp(stored.session.bookmarks(1).name,'Personal position'));
                    assert(strcmp(current.data.session.general.notes,'Unsaved notes'));
                    assert(~strcmp(stored.session.general.notes,'Unsaved notes'));
                    assert(isequal(current.data.session.bookmarks,stored.session.bookmarks));
                    assert(strcmp(legacyBaseline,ce.pipeline.fileFingerprint(legacy.File)));
                    assert(~current.UI.bookmarkStore.CanImport);
                    saveMetadata=findCallback(fig,'saveSessionMetadata'); saveMetadata([],[]);
                    stored=load(bookmarkFile); assert(strcmp(stored.session.general.notes,'Unsaved notes'));
                    current=state(findCallback(fig,'loadFromFile'));
                    assert(strcmp(current.UI.sessionRevision,ce.pipeline.fileFingerprint(bookmarkFile)));
                    % A field-only bookmark edit merges over unrelated external metadata.
                    stored.session.general.notes='External notes'; stored.companion=42;
                    ce.io.writeMat(bookmarkFile,stored);
                    controls.name.String='Second'; controls.add.Callback([],[]);
                    current=state(findCallback(fig,'loadFromFile')); stored=load(bookmarkFile);
                    assert(strcmp(stored.session.general.notes,'External notes') && stored.companion==42);
                    assert(strcmp(current.data.session.general.notes,'Unsaved notes'));
                    assert(isequal(current.data.session.bookmarks,stored.session.bookmarks));
                    bookmarkExpected=ce.pipeline.fileFingerprint(bookmarkFile);
                    saveMetadata([],[]);
                    assert(strcmp(bookmarkExpected,ce.pipeline.fileFingerprint(bookmarkFile)), ...
                        'A stale full-session save must preserve externally edited metadata.');
                    controls.name.String='Keep typed draft'; controls.reload.Callback([],[]);
                    assert(strcmp(controls.name.String,'Keep typed draft'));
                    current=state(findCallback(fig,'loadFromFile'));
                    assert(strcmp(current.data.session.general.notes,'Unsaved notes'));
                elseif scenario==25
                    controls=s.UI.qualityControls;
                    if phase==0
                        assert(isempty(s.UI.activityInset));
                        controls.palette.Value=2; controls.palette.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile')); assert(isempty(current.UI.activityInset));
                        % Updating the shared threshold works with detection off.
                        s.UI.panel.general.detectSpikes.Value=0;
                        s.UI.panel.general.detectThreshold.String='-50';
                        s.UI.panel.general.detectThreshold.Callback([],[]);
                        controls.showInset.Value=1; controls.showInset.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile')); inset=current.UI.activityInset;
                        assert(inset.Computations==1 && inset.Result.values(7)>500 && inset.Palette==2);
                        assert(inset.Result.threshold==50 && strcmp(inset.Result.polarity,'negative'));
                        s.UI.panel.general.detectThreshold.String='-200'; s.UI.panel.general.detectThreshold.Callback([],[]);
                        assert(inset.Result.threshold==200 && inset.Result.values(7)==0);
                        s.UI.panel.general.detectThreshold.String='NaN'; s.UI.panel.general.detectThreshold.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile'));
                        assert(current.UI.settings.spikesDetectionThreshold==-200 && strcmp(s.UI.panel.general.detectThreshold.String,'-200'));
                        s.UI.panel.general.detectThreshold.String='50'; s.UI.panel.general.detectThreshold.Callback([],[]);
                        assert(strcmp(inset.Result.polarity,'positive'));
                        s.UI.panel.general.detectThreshold.String='-50'; s.UI.panel.general.detectThreshold.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile')); assert(~current.UI.settings.detectSpikes);
                        setappdata(fig,'initialInsetComputations',inset.Computations);
                        assert(all(inset.Result.values([1:6 8:16])==0));
                        assert(~ismember(2,inset.Points.UserData));
                        inset.Points.ButtonDownFcn(inset.Points,struct('IntersectionPoint',[200 50 0]));
                        current=state(findCallback(fig,'loadFromFile'));
                        assert(current.UI.channelSelection==7 && numel(findall(s.UI.plot_axis1,'Tag','ceChannelQualityHighlight'))==1);
                        % The topmost selection ring must receive the second physical click.
                        assert(strcmp(inset.Selection.HitTest,'on'));
                        inset.Selection.ButtonDownFcn([],[]);
                        current=state(findCallback(fig,'loadFromFile'));
                        assert(isempty(current.UI.channelSelection) && isempty(inset.SelectedChannel));
                        assert(isempty(findall(s.UI.plot_axis1,'Tag','ceChannelQualityHighlight')));
                        assert(strcmp(controls.theta.Enable,'off') && strcmp(controls.spectrogram.Enable,'off'));
                        inset.Points.ButtonDownFcn(inset.Points,struct('IntersectionPoint',[200 50 0]));
                        controls.open.Callback([],[]); current=state(findCallback(fig,'loadFromFile')); view=current.UI.qualityView;
                        assert(view.SelectedChannel==7);
                        assert(strcmp(view.Selection.HitTest,'on')); view.Selection.ButtonDownFcn([],[]);
                        current=state(findCallback(fig,'loadFromFile'));
                        assert(isempty(current.UI.channelSelection) && isempty(inset.SelectedChannel) && isempty(view.SelectedChannel));
                        view.Figure.CloseRequestFcn([],[]);
                        inset.Points.ButtonDownFcn(inset.Points,struct('IntersectionPoint',[200 50 0]));
                        controls.lockScale.Value=1; controls.lockScale.Callback([],[]);
                        assert(inset.Computations==getappdata(fig,'initialInsetComputations'));
                        setappdata(fig,'insetPoints',inset.Points); setappdata(fig,'insetLimits',inset.Axes.CLim);
                        before=inset.Result; limits=inset.Axes.CLim;
                        for palette=2:5
                            controls.palette.Value=palette; controls.palette.Callback([],[]);
                            assert(inset.Palette==palette && inset.Computations==getappdata(fig,'initialInsetComputations'));
                            assert(isequal(inset.Result,before) && isequal(inset.Axes.CLim,limits) && inset.SelectedChannel==7);
                        end
                        controls.palette.Value=1; controls.palette.Callback([],[]);
                        fig.WindowState='normal'; fig.Position=[100 100 1200 850]; drawnow; capture(fig,'activity-spikes');
                        s.UI.uitabgroup.Selection=4; settleSections(s);
                        scroll=s.UI.panel.analysis.main1; bounds=getpixelposition(scroll);
                        scroll.VerticalOffsets=max(0,scroll.MinimumHeights-bounds(4)); drawnow;
                        capture(fig,'activity-controls'); s.UI.uitabgroup.Selection=1;
                        s.UI.recordingOverview.jumpTime(3); phase=1; return
                    elseif phase==1
                        inset=s.UI.activityInset;
                        assert(inset.Computations==getappdata(fig,'initialInsetComputations')+1 && inset.Result.values(7)==0 && inset.SelectedChannel==7);
                        assert(isequal(inset.Points,getappdata(fig,'insetPoints')) && isequal(inset.Axes.CLim,getappdata(fig,'insetLimits')));
                        controls.metric.Value=2; controls.metric.Callback([],[]);
                        [~,channel]=max(inset.Result.values); assert(channel==3);
                        inset.Points.ButtonDownFcn(inset.Points,struct('IntersectionPoint',[0 50 0]));
                        controls.theta.Callback([],[]); phase=2; return
                    elseif phase==2
                        assert(s.UI.settings.instantaneousMetrics.channel==3 && s.UI.settings.instantaneousMetrics.show);
                        inset=s.UI.activityInset;
                        for size1={[1200 850],[900 650]}
                            fig.Position=[50 50 size1{1}]; drawnow; inset.resize();
                            bounds=getpixelposition(s.UI.plot_axis1,true); box=getpixelposition(inset.Panel,true);
                            assert(box(1)>=bounds(1) && box(2)>=bounds(2) && box(1)+box(3)<=bounds(1)+bounds(3));
                            capture(fig,sprintf('activity-theta-%d',size1{1}(1)));
                        end
                        s.UI.panel.spectrogram.freq_high.String='120'; controls.spectrogram.Callback([],[]);
                        phase=3; return
                    elseif phase==3
                        assert(s.UI.settings.spectrogram.channel==3 && s.UI.settings.spectrogram.show);
                        s.UI.panel.instantaneousMetrics.showPower.Value=0; s.UI.panel.instantaneousMetrics.showPower.Callback([],[]);
                        s.UI.panel.spectrogram.showSpectrogram.Value=0; s.UI.panel.spectrogram.showSpectrogram.Callback([],[]);
                        s.UI.panel.general.plotStyle.Value=4; s.UI.panel.general.plotStyle.Callback([],[]);
                        phase=4; return
                    elseif phase==4
                        assert(s.ephys.sr==1000); inset=s.UI.activityInset;
                        controls.metric.Value=1; controls.metric.Callback([],[]);
                        assert(all(isnan(inset.Result.values)) && contains(inset.Result.message,'6000'));
                        controls.metric.Value=5; controls.metric.Callback([],[]);
                        assert(all(isfinite(inset.Result.values)));
                        s.UI.panel.RMSnoiseInset.showRMSnoiseInset.Value=1; s.UI.panel.RMSnoiseInset.filter.Value=1;
                        s.UI.panel.RMSnoiseInset.showRMSnoiseInset.Callback([],[]);
                        assert(controls.showInset.Value==0 && strcmp(inset.Panel.Visible,'off'));
                        phase=5; return
                    else
                        if phase==6
                            assert(isequal(s.UI.rmsInset.Points,getappdata(fig,'rmsPoints')));
                            ring=findall(s.UI.rmsInset.Axes,'Tag','ceRMSChannelSelection');
                            assert(numel(ring)==1,'RMS selection must survive navigation before another click.');
                            assert(~isempty(findall(s.UI.rmsInset.Panel,'Tag','ceRMSChannelStatus')));
                        end
                        points=findall(s.UI.rmsInset.Axes,'Tag','ceRMSChannelPoints'); assert(~isempty(points));
                        target=points(1).UserData(1);
                        if phase==6
                            assert(strcmp(s.UI.rmsInset.Selection.HitTest,'on'));
                            s.UI.rmsInset.Selection.ButtonDownFcn([],[]);
                            current=state(findCallback(fig,'loadFromFile'));
                            assert(isempty(current.UI.channelSelection) && isempty(s.UI.rmsInset.SelectedChannel));
                            assert(isempty(s.UI.activityInset.SelectedChannel) && isempty(s.UI.rmsInset.Status.String));
                            assert(isempty(findall(s.UI.plot_axis1,'Tag','ceChannelQualityHighlight')));
                        end
                        points(1).ButtonDownFcn(points(1),struct('IntersectionPoint',[points(1).XData(1) points(1).YData(1) 0]));
                        current=state(findCallback(fig,'loadFromFile')); assert(current.UI.channelSelection==target);
                        ring=findall(s.UI.rmsInset.Axes,'Tag','ceRMSChannelSelection'); assert(numel(ring)==1);
                        assert(ring.XData==points(1).XData(1) && ring.YData==points(1).YData(1));
                        message=findall(s.UI.rmsInset.Panel,'Tag','ceRMSChannelStatus');
                        expectedRms=sqrt(mean(s.ephys.raw(:,target).^2));
                        assert(strcmp(message.String,sprintf('Ch %d: %.4g %sV | highlighted',target,expectedRms,char(181))));
                        drawnow; capture(fig,'activity-rms-selected');
                        upper=max(sqrt(mean(s.ephys.raw(:,s.UI.channelOrder).^2)));
                        assert(strcmp(s.UI.rmsInset.UpperLabel.String,[num2str(upper,3),char(181),'V']));
                        assert(isempty(findall(s.UI.plot_axis1,'Tag','ceRMSChannelPoints')));
                        assert(isequal(points(1).YData,s.UI.rmsInset.Values(points(1).UserData)));
                        if phase==5
                            setappdata(fig,'rmsPoints',s.UI.rmsInset.Points);
                            s.UI.recordingOverview.jumpTime(4); phase=6; return
                        end
                        assert(~isempty(findall(s.UI.rmsInset.Axes,'Tag','ceRMSChannelSelection')));
                        child=s.UI.activityInset; panel=child.Panel; rmsInset=s.UI.rmsInset; completed=true; delete(fig);
                        assert(~isvalid(child) && ~isgraphics(panel) && ~isvalid(rmsInset)); return
                    end
                elseif scenario==22
                    if phase==0
                        assert(isempty(s.UI.qualityView),'Quality computation must be opt-in.');
                        s.UI.qualityControls.open.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile')); view=current.UI.qualityView;
                        assert(view.Computations==1 && view.Statistics.constant(3));
                        expected=sqrt(mean(current.ephys.raw.^2))';
                        assert(max(abs(expected-view.Statistics.rms))<1e-10);
                        view.Sort.Value=2; view.Direction.Value=2; view.Sort.Callback([],[]);
                        assert(view.RowChannels(1)==7);
                        view.Table.CellSelectionCallback([],struct('Indices',[1 3]));
                        assert(view.SelectedChannel==7 && numel(findall(s.UI.plot_axis1,'Tag','ceChannelQualityHighlight'))==1);
                        view.Points.ButtonDownFcn(view.Points,struct('IntersectionPoint',[0 50 0]));
                        assert(view.SelectedChannel==3 && numel(findall(s.UI.plot_axis1,'Tag','ceChannelQualityHighlight'))==1);
                        for width=[1040 640]
                            view.Figure.Position=[100 100 width 600]; drawnow; pause(.1);
                            capture(view.Figure,sprintf('channel-quality-%d',width));
                        end
                        s.UI.qualityControls.open.Callback([],[]); assert(view.Computations==1);
                        s.UI.recordingOverview.jumpTime(2); phase=1; return
                    elseif phase==1
                        view=s.UI.qualityView;
                        assert(s.UI.t0==2 && view.Computations==2 && view.SelectedChannel==3);
                        assert(numel(findall(s.UI.plot_axis1,'Tag','ceChannelQualityHighlight'))==1);
                        s.UI.panel.general.plotStyle.Value=4; s.UI.panel.general.plotStyle.Callback([],[]);
                        phase=2; return
                    elseif phase==2
                        view=s.UI.qualityView;
                        assert(s.ephys.sr==1000 && view.Computations==3 && any(contains(string(view.Info.String),'LFP')));
                        expected=sqrt(mean(s.ephys.raw.^2))'; assert(max(abs(expected-view.Statistics.rms))<1e-10);
                        view.selectChannel(7);
                        s.UI.panel.general.plotStyle.Value=1; s.UI.panel.general.plotStyle.Callback([],[]);
                        if ~s.UI.settings.plotTracesInColumns, s.UI.menu.display.plotTracesInColumns.MenuSelectedFcn([],[]); end
                        phase=3; return
                    elseif phase==3
                        view=s.UI.qualityView; highlighted=findall(s.UI.plot_axis1,'Tag','ceChannelQualityHighlight');
                        assert(numel(highlighted)==1 && s.UI.settings.columns>1);
                        expected=s.UI.settings.channels_relative_offset(7)+s.UI.settings.windowDuration/s.UI.settings.columns;
                        assert(abs(highlighted.XData(end)-expected)<1e-12);
                        s.UI.panel.general.plotStyle.Value=6; s.UI.panel.general.plotStyle.Callback([],[]);
                        phase=4; return
                    else
                        view=s.UI.qualityView;
                        assert(isempty(findall(s.UI.plot_axis1,'Tag','ceChannelQualityHighlight')));
                        assert(~any([view.Table.Data{:,2}]));
                        view.Figure.CloseRequestFcn([],[]);
                        assert(~isvalid(view) && isempty(findall(s.UI.plot_axis1,'Tag','ceChannelQualityHighlight')));
                        s.UI.qualityControls.open.Callback([],[]); current=state(findCallback(fig,'loadFromFile')); view=current.UI.qualityView;
                        assert(view.Computations==1);
                        s.UI.channelActions.edit.Callback(s.UI.channelActions.edit,[]);
                        assert(metadataVisits==1 && isvalid(view));
                        completed=true; child=view.Figure; delete(fig); assert(~isvalid(view) && ~isgraphics(child)); return
                    end
                elseif scenario==21
                    controls=s.UI.summaryControls; view=s.UI.recordingOverview;
                    if phase==0
                        assert(controls.source.Value==1 && isempty(s.UI.signalSummary));
                        controls.build.Callback([],[]); controls.cancel.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile'));
                        assert(isempty(current.UI.summaryJob)); % A tiny source may finish before Cancel is dispatched.
                        controls.build.Callback([],[]); awaitSummary(fig);
                        current=state(findCallback(fig,'loadFromFile')); lfpSummary=current.UI.signalSummary;
                        assert(strcmp(lfpSummary.identity.precision,'int16') && numel(view.Series)==1);
                        assert(any(lfpSummary.levels{1}.rms==0),'Quiet intervals must remain visible as zero amplitude.');
                        directory=fullfile(folder,'NeuroScope2-summaries');
                        [~,file]=ce.io.recordingSummaryCache(directory,lfpSummary.identity); baseline=ce.pipeline.fileFingerprint(file);
                        controls.build.Callback([],[]); controls.cancel.Callback([],[]);
                        if contains(controls.status.String,'cancelled'), assert(strcmp(baseline,ce.pipeline.fileFingerprint(file))); end
                        assert(isequaln(ce.io.recordingSummaryCache(directory,lfpSummary.identity),lfpSummary));
                        current=state(findCallback(fig,'loadFromFile')); assert(isequaln(current.UI.signalSummary,lfpSummary));
                        controls.source.Value=2; controls.source.Callback([],[]);
                        controls.build.Callback([],[]); awaitSummary(fig);
                        current=state(findCallback(fig,'loadFromFile'));
                        assert(strcmp(current.UI.signalSummary.identity.precision,'int32'));
                        s.UI.panel.spikes.showSpikes.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile'));
                        assert(current.UI.activitySummary.units==4 && numel(view.Series)==2);
                        controls.show.Value=0; controls.show.Callback([],[]); assert(isempty(view.Series));
                        controls.show.Value=1; controls.show.Callback([],[]); assert(numel(view.Series)==2);
                        view.jumpTime(2); phase=1; return
                    else
                        assert(s.UI.t0==2 && isempty(s.UI.summaryJob)); handles=view.SeriesGraphics;
                        view.setWindow(2.5,1,6); assert(isequal(handles,view.SeriesGraphics));
                        s.UI.uitabgroup.Selection=1;
                        for width=[330 240]
                            s.UI.grid_panels.Widths=[width -1]; drawnow; pause(.15); settleSections(s);
                            bounds=getpixelposition(s.UI.panel.epochs.main); stack=getpixelposition(s.UI.panel.general.main);
                            s.UI.panel.general.main1.VerticalOffsets=max(0,stack(4)-bounds(2)-bounds(4)); drawnow; pause(.1);
                            capture(fig,sprintf('signal-summary-%d',width));
                        end
                        controls.source.Value=1; controls.source.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile'));
                        assert(~isempty(current.UI.signalSummary) && contains(controls.status.String,'cached'));
                        % Metadata refresh must cancel an active build and reuse the complete cache.
                        controls.build.Callback([],[]); s.UI.channelActions.edit.Callback(s.UI.channelActions.edit,[]);
                        current=state(findCallback(fig,'loadFromFile'));
                        assert(metadataVisits==1 && isempty(current.UI.summaryJob) && ~isempty(current.UI.signalSummary));
                        assert(strcmp(current.UI.signalSummary.identity.precision,'int16'));
                    end
                elseif scenario==20
                    view=s.UI.recordingOverview;
                    row=find(strcmp(s.UI.data.detectecFiles.events,'overview'));
                    if phase==0
                        s.UI.table.events_data.Data{row,3}=true;
                        s.UI.table.events_data.CellEditCallback(s.UI.table.events_data,struct('Indices',[row 3],'EditData',true));
                        s.UI.panel.states.files.Value=find(strcmp(s.UI.panel.states.files.String,'demo'));
                        s.UI.panel.states.files.Callback([],[]);
                        assert(isequal({view.Lanes.Name},{'Events: overview','Added: overview','Flags: overview','State: Rest','State: Run'}));
                        assert(isequal(vertcat(view.Lanes(4:5).Color),feval(s.UI.settings.colormap,2)), ...
                            'State colors must match the trace view.');
                        setappdata(fig,'laneHandles',view.LaneGraphics);
                        s.UI.elements.lower.windowsSize.String='0.5'; s.UI.elements.lower.windowsSize.Callback([],[]);
                        view.jumpLane(1,2.25); phase=1; return
                    elseif phase==1
                        assert(abs(s.UI.t0-2.2)<1e-6);
                        rejectNavigation(s.UI.panel.events.eventNumber);
                        assert(isequal(view.LaneGraphics,getappdata(fig,'laneHandles')),'Navigation should reuse lane graphics.');
                        view.jumpLane(4,4.8); phase=2; return
                    else
                        assert(s.UI.t0==4 && view.PreferredHeight==195);
                        assert(isequal(view.LaneGraphics,getappdata(fig,'laneHandles')));
                        s.UI.uitabgroup.Selection=1; fig.WindowState='normal'; fig.Position=[100 100 1100 900];
                        for width=[330 240]
                            s.UI.grid_panels.Widths=[width -1]; drawnow; pause(.15); drawnow;
                            bookmarkBounds=getpixelposition(s.UI.bookmarkSection.Panel);
                            assert(bookmarkBounds(4)>=s.UI.bookmarkSection.PreferredHeight-1,'Deferred reflow must resize the neighboring bookmark section.');
                            settleSections(s); s.UI.overviewBinding.flush();
                            bounds=getpixelposition(s.UI.panel.epochs.main); stack=getpixelposition(s.UI.panel.general.main);
                            s.UI.panel.general.main1.VerticalOffsets=max(0,stack(4)-bounds(2)-bounds(4)); drawnow;
                            assert(bounds(4)>=view.PreferredHeight-1);
                            bookmarkBounds=getpixelposition(s.UI.bookmarkSection.Panel);
                            assert(bookmarkBounds(4)>=s.UI.bookmarkSection.PreferredHeight-1,'Overview must not clip its neighboring bookmark section.');
                            capture(fig,sprintf('overview-lanes-%d',width));
                        end
                        s.UI.elements.lower.time.String='1.95'; s.UI.elements.lower.time.Callback([],[]);
                        s.UI.panel.events.flagEvent.Callback([],[]);
                        assert(~any(strcmp({view.Lanes.Name},'Flags: overview')),'Unflagging must remove the flags lane.');
                        s.UI.panel.events.flagEvent.Callback([],[]);
                        assert(any(strcmp({view.Lanes.Name},'Flags: overview')),'Flagging must restore the flags lane.');
                        s.UI.table.events_data.Data{row,3}=false;
                        s.UI.table.events_data.CellEditCallback(s.UI.table.events_data,struct('Indices',[row 3],'EditData',false));
                        assert(isequal({view.Lanes.Name},{'State: Rest','State: Run'}));
                        s.UI.panel.states.showStates.Callback([],[]);
                        assert(isempty(view.Lanes) && view.PreferredHeight==65);
                        s.UI.table.events_data.Data{row,3}=true;
                        s.UI.table.events_data.CellEditCallback(s.UI.table.events_data,struct('Indices',[row 3],'EditData',true));
                        s.UI.panel.states.files.Callback([],[]);
                        assert(numel(view.Lanes)==5);
                        s.UI.channelActions.edit.Callback(s.UI.channelActions.edit,[]);
                        current=state(findCallback(fig,'loadFromFile')); settleSections(current);
                        assert(metadataVisits==1 && isempty(view.Lanes) && view.PreferredHeight==65);
                        assert(~any(current.UI.settings.showEvents) && ~current.UI.settings.showStates);
                    end
                elseif scenario==19
                    controls=s.UI.bookmarkControls;
                    if phase==0
                        assert(isempty(s.UI.bookmarkStore.Entries),'Run scenario 19 with a fresh temporary bookmark store.');
                        s.UI.elements.lower.windowsSize.String='0.1'; s.UI.elements.lower.windowsSize.Callback([],[]);
                        s.UI.elements.lower.time.String='5.2'; s.UI.elements.lower.time.Callback([],[]);
                        phase=1; return
                    elseif phase==1
                        assert(abs(s.UI.t0-5.2)<1e-6);
                        controls.name.String='First end'; controls.add.Callback([],[]);
                        s.UI.elements.lower.time.String='5.8'; s.UI.elements.lower.time.Callback([],[]);
                        phase=2; return
                    elseif phase==2
                        assert(abs(s.UI.t0-5.8)<1e-6);
                        controls.name.String='Second end'; controls.add.Callback([],[]);
                        s.UI.elements.lower.windowsSize.String='1'; s.UI.elements.lower.windowsSize.Callback([],[]);
                        controls.selection.Value=1; controls.go.Callback([],[]);
                        phase=3; return
                    elseif phase==3
                        assert(s.UI.t0==5 && controls.selection.Value==1);
                        controls.next.Callback([],[]); phase=4; return
                    elseif phase==4
                        assert(s.UI.t0==5 && controls.selection.Value==2 && strcmp(controls.name.String,'Second end'));
                        controls.previous.Callback([],[]); phase=5; return
                    elseif phase==5
                        assert(s.UI.t0==5 && controls.selection.Value==1);
                        controls.next.Callback([],[]); phase=6; return
                    elseif phase==6
                        assert(s.UI.t0==5 && controls.selection.Value==2);
                        controls.next.Callback([],[]); % No later bookmark: stay put.
                        assert(controls.selection.Value==2);
                        % A stale UI writer must preserve the external file and typed draft.
                        store=s.UI.bookmarkStore;
                        external=ce.curation.SessionBookmarkStore(store.File,struct);
                        external.rename(2,'External name'); before=ce.pipeline.fileFingerprint(store.File);
                        controls.name.String='Unsaved rename'; controls.rename.Callback([],[]);
                        assert(strcmp(before,ce.pipeline.fileFingerprint(store.File)));
                        assert(strcmp(controls.name.String,'Unsaved rename') && strcmp(store.Entries(2).name,'Second end'));
                        assert(contains(controls.status.TooltipString,'another viewer'));
                        controls.reload.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile'));
                        assert(strcmp(current.UI.bookmarkStore.Entries(2).name,'External name'));
                        assert(strcmp(controls.name.String,'Unsaved rename'));
                        controls.rename.Callback([],[]);
                        stored=load(store.File,'session'); assert(strcmp(stored.session.bookmarks(2).name,'Unsaved rename'));
                        current.UI.bookmarkStore.add('Same position',current.UI.bookmarkStore.Entries(2).time);
                        controls.reload.Callback([],[]); controls.selection.Value=3; controls.go.Callback([],[]);
                        phase=7; return
                    else
                        assert(s.UI.t0==5 && controls.selection.Value==3 && strcmp(controls.name.String,'Same position'), ...
                            'Go to must retain the selected name when two bookmarks share a time.');
                    end
                elseif scenario==18
                    controls=s.UI.bookmarkControls; entries=s.UI.bookmarkStore.Entries;
                    if phase==0
                        s.UI.uitabgroup.Selection=1; settleSections(s);
                        if isempty(entries)
                            controls.name.String='Start'; controls.add.Callback([],[]);
                        else
                            assert(isequal({entries.name},{'Start','Middle'}) && isequal([entries.time],[0 2]),'Named positions must restore after reopening.');
                        end
                        s.UI.elements.lower.time.String='2'; s.UI.elements.lower.time.Callback([],[]);
                        phase=1; return
                    elseif phase==1
                        assert(s.UI.t0==2);
                        if numel(entries)==1
                            controls.name.String='Middle'; controls.add.Callback([],[]);
                        end
                        s.UI.elements.lower.time.String='4'; s.UI.elements.lower.time.Callback([],[]);
                        phase=2; return
                    elseif phase==2
                        assert(s.UI.t0==4);
                        controls.name.String='Discard'; controls.add.Callback([],[]);
                        controls.name.String='Temporary'; controls.rename.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile'));
                        assert(strcmp(current.UI.bookmarkStore.Entries(3).name,'Temporary'));
                        controls.remove.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile')); assert(numel(current.UI.bookmarkStore.Entries)==2);
                        controls.previous.Callback([],[]); phase=3; return
                    elseif phase==3
                        assert(s.UI.t0==2); controls.selection.Value=1;
                        controls.selection.Callback([],[]); assert(strcmp(controls.name.String,'Start'));
                        controls.go.Callback([],[]); phase=4; return
                    elseif phase==4
                        assert(s.UI.t0==0); controls.next.Callback([],[]); phase=5; return
                    elseif phase==5
                        assert(s.UI.t0==2); s.UI.recordingOverview.jumpNearest(.1); phase=6; return
                    else
                        assert(s.UI.t0==0 && isequal(s.UI.recordingOverview.Markers.XData,[0 2]));
                        assert(s.UI.bookmarkControls.selection.Value==1 && strcmp(controls.name.String,'Start'));
                        controls.name.String='Unsaved name';
                        s.UI.channelActions.edit.Callback(s.UI.channelActions.edit,[]);
                        current=state(findCallback(fig,'loadFromFile')); settleSections(current);
                        assert(metadataVisits==1 && strcmp(current.UI.bookmarkControls.name.String,'Unsaved name'));
                        assert(isequal({current.UI.bookmarkStore.Entries.name},{'Start','Middle'}));
                        assert(current.UI.recordingOverview.Window.XData(1)==0);
                        assert(current.UI.recordingOverview.Window.XData(2)==min(current.UI.t_total,current.UI.settings.windowDuration));
                        s.UI.bookmarkSection.Panel.MinimizeFcn([],[]); settleSections(s);
                        s.UI.bookmarkSection.Panel.MinimizeFcn([],[]); settleSections(s);
                        scroll=s.UI.panel.general.main1;
                        bounds=getpixelposition(s.UI.panel.epochs.main); stack=getpixelposition(s.UI.panel.general.main);
                        scroll.VerticalOffsets=max(0,stack(4)-bounds(2)-bounds(4)); drawnow; pause(.1);
                        capture(fig,'overview-bookmarks');
                    end
                elseif scenario==17
                    s.UI.uitabgroup.Selection=3; settleSections(s);
                    registry=s.UI.sidebarRegistry; extension=registry.get('extensionDemo');
                    assert(numel(s.UI.panel.other.main.Contents)==7);
                    saved=ce.ui.neuroscope.readLayoutPreferences(fullfile(folder,'layout.mat'));
                    if isfield(saved.collapsedSections,'extensionDemo')
                        assert(extension.Panel.Minimized && s.UI.eventsSection.Panel.Minimized,'Collapse states must restore on reopen.');
                        assert(s.UI.tableSections.events.PreferredHeight==321);
                    end
                    raw=s.ephys.raw; settings=s.UI.settings;
                    extension.setCollapsed(false); s.UI.eventsSection.setCollapsed(false);
                    edit=getappdata(extension.Panel,'draft'); edit.String='unsaved extension value';
                    button=getappdata(extension.Panel,'inspect'); button.Callback([],[]);
                    assert(strcmp(getappdata(extension.Panel,'sessionName'),'synthetic'));
                    s.UI.tableSections.events.setUserHeight(321); settleSections(s);
                    extension.Panel.MinimizeFcn([],[]); s.UI.eventsSection.Panel.MinimizeFcn([],[]);
                    settleSections(s);
                    s.UI.channelActions.edit.Callback(s.UI.channelActions.edit,[]);
                    current=state(findCallback(fig,'loadFromFile')); settleSections(current);
                    assert(metadataVisits==1 && numel(current.UI.panel.other.main.Contents)==7);
                    assert(extension.Panel.Minimized && current.UI.eventsSection.Panel.Minimized);
                    assert(strcmp(edit.String,'unsaved extension value'));
                    assert(current.UI.tableSections.events.PreferredHeight==321);
                    assert(isequaln(current.ephys.raw,raw) && isequaln(current.UI.settings,settings));
                    saved=ce.ui.neuroscope.readLayoutPreferences(fullfile(folder,'layout.mat'));
                    assert(saved.collapsedSections.extensionDemo && saved.collapsedSections.other_events && saved.tableHeights.events==321);
                    s.UI.panel.other.main1.VerticalOffsets=0; drawnow; capture(fig,'saved-collapse');
                elseif scenario==16
                    s.UI.uitabgroup.Selection=3; settleSections(s);
                    file=fullfile(folder,'layout.mat');
                    previous=ce.ui.neuroscope.readTableHeights(file);
                    if isfield(previous,'events')
                        assert(s.UI.tableSections.events.PreferredHeight==previous.events,'Reopened viewer must restore the saved height.');
                    end
                    raw=s.ephys.raw; settings=s.UI.settings;
                    section=s.UI.tableSections.events;
                    % Keep native pointer events from racing the synthetic drag.
                    before=section.PreferredHeight; fig.Visible='off'; drawnow;
                    % Supply a deterministic drag origin; desktop pointer and
                    % SelectionType can change while the user uses MATLAB.
                    section.beginDrag(500); section.moveDrag(400); section.endDrag();
                    fig.Visible='on'; settleSections(s);
                    assert(section.PreferredHeight==before+100);
                    saved=ce.ui.neuroscope.readTableHeights(file); assert(saved.events==before+100);
                    s.UI.eventsSection.Panel.MinimizeFcn([],[]); settleSections(s);
                    assert(s.UI.eventsSection.Panel.Minimized && section.PreferredHeight==before+100);
                    s.UI.eventsSection.Panel.MinimizeFcn([],[]); settleSections(s);
                    s.UI.channelActions.edit.Callback(s.UI.channelActions.edit,[]);
                    current=state(findCallback(fig,'loadFromFile')); settleSections(current);
                    assert(metadataVisits==1 && current.UI.tableSections.events.PreferredHeight==before+100);
                    assert(isequaln(current.ephys.raw,raw) && isequaln(current.UI.settings,settings));
                    for key=fieldnames(s.UI.tableSections)'
                        panel=s.UI.tableSections.(key{1}); assert(isgraphics(panel.Grip));
                    end
                    s.UI.tableSections.channels.setUserHeight(320); settleSections(s);
                    s.UI.tableSections.channels.ResetMenu.Callback([],[]); settleSections(s);
                    assert(isempty(s.UI.tableSections.channels.UserHeight));
                    s.UI.panel.other.main1.VerticalOffsets=0; drawnow; pause(.1); capture(fig,'resized-events');
                elseif scenario==15
                    fig.WindowState='normal'; drawnow; fig.Position=[100 100 1100 900]; pause(.2);
                    assert(isempty(fieldnames(s.data.session.timeSeries)) && (~isfield(s.UI.data.detectecFiles,'timeseries') || isempty(s.UI.data.detectecFiles.timeseries)));
                    s.UI.uitabgroup.Selection=3; settleSections(s);
                    assert(numel(s.UI.data.detectecFiles.events)==9);
                    assert(s.UI.panel.other.main.MinimumHeights(1)==212);
                    for width=[240 330]
                        s.UI.grid_panels.Widths=[width -1]; settleSections(s);
                        bounds=getpixelposition(s.UI.table.events_data);
                        assert(bounds(4)>=180,'Event rows must remain visible at narrow sidebar widths.');
                    end
                    s.UI.panel.other.main1.VerticalOffsets=0; drawnow; pause(.2);
                    viewport=getpixelposition(s.UI.panel.other.main1,true);
                    bounds=getpixelposition(s.UI.table.events_data,true);
                    assert(bounds(2)+bounds(4)<=viewport(2)+viewport(4)+2,'Event table must start inside the sidebar viewport.');
                    capture(fig,'events-many');
                    for index=1:9
                        delete(fullfile(folder,sprintf('synthetic.layout%02d.events.mat',index)));
                    end
                    s.UI.channelActions.edit.Callback(s.UI.channelActions.edit,[]);
                    current=state(findCallback(fig,'loadFromFile')); settleSections(current);
                    assert(metadataVisits==1 && (~isfield(current.UI.data.detectecFiles,'events') || isempty(current.UI.data.detectecFiles.events)));
                    assert(current.UI.panel.other.main.MinimumHeights(1)==180);
                    bounds=getpixelposition(current.UI.table.events_data);
                    assert(bounds(4)>=140,'Empty event browser must retain its minimum height after metadata refresh.');
                elseif scenario==14
                    assert(s.UI.panel.other.main.MinimumHeights(1)>=180,'A single event file must retain a useful browser height.');
                    if phase==0
                        fig.KeyPressFcn(fig,struct('Key','e','Modifier',{{}}));
                        current=state(findCallback(fig,'loadFromFile')); assert(current.UI.settings.showEvents(1));
                        fig.KeyPressFcn(fig,struct('Key','e','Modifier',{{}}));
                        current=state(findCallback(fig,'loadFromFile')); assert(~current.UI.settings.showEvents(1));
                        raw=current.ephys.raw; settings=current.UI.settings;
                        for width=[240 330]
                            s.UI.grid_panels.Widths=[width -1]; settleSections(s);
                            for section=s.UI.generalActionSections
                                section{1}.setCollapsed(true); settleSections(s);
                                section{1}.setCollapsed(false); settleSections(s);
                            end
                            assert(numel(s.UI.panel.general.main.Heights)==12);
                        end
                        current=state(findCallback(fig,'loadFromFile'));
                        assert(isequaln(current.ephys.raw,raw) && isequaln(current.UI.settings,settings));
                        s.UI.panel.notes.text.String={'Temporary first line';'Temporary second line'};
                        s.UI.panel.notes.text.Callback([],[]);
                        s.UI.channelActions.edit.Callback(s.UI.channelActions.edit,[]);
                        s.UI.rawTimeseriesActions.metadata.Callback([],[]);
                        assert(metadataVisits==2,'Both metadata actions must open the real editor.');
                        current=state(findCallback(fig,'loadFromFile'));
                        assert(isequal(current.data.session.general.notes,{'Temporary first line';'Temporary second line'}));
                        s.UI.channelActions.none.Callback(s.UI.channelActions.none,[]);
                        current=state(findCallback(fig,'loadFromFile')); assert(~any([current.UI.table.electrodeGroups.Data{:,1}]));
                        s.UI.channelActions.all.Callback(s.UI.channelActions.all,[]);
                        s.UI.uitabgroup_channels.Selection=2;
                        s.UI.channelActions.none.Callback(s.UI.channelActions.none,[]); assert(isempty(s.UI.listbox.channelList.Value));
                        s.UI.channelActions.all.Callback(s.UI.channelActions.all,[]); assert(numel(s.UI.listbox.channelList.Value)==16);
                        s.UI.uitabgroup_channels.Selection=1;
                        s.UI.tagActions.add.Callback(s.UI.tagActions.add,[]);
                        current=state(findCallback(fig,'loadFromFile')); assert(isequal(current.data.session.channelTags.LayoutTest.channels,[1 2]));
                        s.UI.tagActions.remove.Callback(s.UI.tagActions.remove,[]);
                        current=state(findCallback(fig,'loadFromFile')); assert(~isfield(current.data.session.channelTags,'LayoutTest'));
                        phase=1; return
                    elseif phase==1
                        row=find(strcmp(s.UI.table.timeseriesdata.Data(:,2),'adc'));
                        s.UI.table.timeseriesdata.Data{row,1}=true;
                        s.UI.table.timeseriesdata.CellEditCallback(s.UI.table.timeseriesdata,struct('Indices',[row 1],'EditData',true));
                        s.UI.rawTimeseriesActions.showTimeseriesBelowTrace.Value=1; s.UI.rawTimeseriesActions.showTimeseriesBelowTrace.Callback([],[]);
                        phase=2; return
                    elseif phase==2
                        assert(s.UI.settings.intan_showAnalog && s.UI.settings.showTimeseriesBelowTrace);
                        assert(any(contains(s.UI.legend,'Analog timeseries: adc')));
                        settleSections(s); scroll=s.UI.panel.general.main1; bounds=getpixelposition(scroll);
                        scroll.VerticalOffsets=max(0,scroll.MinimumHeights-bounds(4)); drawnow; capture(fig,'general');
                        s.UI.uitabgroup.Selection=3;
                        row=find(strcmp(s.UI.data.detectecFiles.timeseries,'wave'));
                        fig.KeyPressFcn(fig,struct('Key','t','Modifier',{{}}));
                        phase=3; return
                    elseif phase==3
                        assert(s.UI.settings.timeseries.wave.show && any(contains(s.UI.legend,'wave')));
                        before=findall(0,'Type','figure'); s.UI.timeseriesActions.plot.Callback([],[]);
                        extra=setdiff(findall(0,'Type','figure'),before); assert(numel(extra)==1);
                        curves=findall(extra,'Type','line'); assert(numel(curves)==3,'Full trace plot should contain two channels and a time cursor.');
                        assert(any(arrayfun(@(h) numel(h.XData)==601,curves))); delete(extra);
                        settleSections(s); scroll=s.UI.panel.other.main1; bounds=getpixelposition(scroll);
                        scroll.VerticalOffsets=max(0,scroll.MinimumHeights-bounds(4)); drawnow; capture(fig,'timeseries');
                        row=find(strcmp(s.UI.data.detectecFiles.timeseries,'wave'));
                        fig.KeyPressFcn(fig,struct('Key','t','Modifier',{{}}));
                        row=find(strcmp(s.UI.table.timeseriesdata.Data(:,2),'adc'));
                        s.UI.table.timeseriesdata.CellEditCallback(s.UI.table.timeseriesdata,struct('Indices',[row 1],'EditData',false));
                        phase=4; return
                    else
                        assert(~s.UI.settings.intan_showAnalog && ~s.UI.settings.timeseries.wave.show);
                    end
                elseif scenario==13
                    if phase==0
                        s.UI.uitabgroup.Selection=3; s.UI.grid_panels.Widths=[330 -1]; settleSections(s);
                        for section={s.UI.statesSection,s.UI.behaviorSection}
                            section{1}.setCollapsed(true); settleSections(s);
                            section{1}.setCollapsed(false); settleSections(s);
                        end
                        s.UI.panel.states.files.Value=find(strcmp(s.UI.panel.states.files.String,'demo'));
                        s.UI.panel.states.files.Callback([],[]);
                        s.UI.panel.states.statesNumber.String='2'; s.UI.panel.states.statesNumber.Callback([],[]);
                        phase=1; return
                    elseif phase==1
                        assert(s.UI.settings.showStates && s.UI.t0==2 && any(contains(s.UI.legend,'States: demo')));
                        rejectNavigation(s.UI.panel.states.statesNumber);
                        s.UI.panel.states.previousStates.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile')); assert(current.UI.t0==.5);
                        s.UI.panel.states.nextStates.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile')); assert(current.UI.t0==2);
                        s.UI.panel.behavior.files.Value=find(strcmp(s.UI.panel.behavior.files.String,'track'));
                        s.UI.panel.behavior.showBehavior.Value=1; s.UI.panel.behavior.files.Callback([],[]);
                        phase=2; return
                    elseif phase==2
                        assert(s.UI.settings.showBehavior && ~isempty(findall(s.UI.plot_axis1,'Type','line','Marker','s')));
                        s.UI.panel.behavior.nextBehavior.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile')); assert(abs(current.UI.t0-4.9)<1e-10);
                        s.UI.panel.behavior.previousBehavior.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile')); assert(abs(current.UI.t0-.1)<1e-10);
                        s.UI.panel.behavior.plotBehaviorLinearized.Value=1; s.UI.panel.behavior.plotBehaviorLinearized.Callback([],[]);
                        s.UI.panel.behavior.showBehaviorBelowTrace.Value=1; s.UI.panel.behavior.showBehaviorBelowTrace.Callback([],[]);
                        s.UI.panel.behavior.showTrials.Value=2; s.UI.panel.behavior.showTrials.Callback([],[]);
                        s.UI.panel.behavior.trialNumber.String='2'; s.UI.panel.behavior.trialNumber.Callback([],[]);
                        phase=3; return
                    elseif phase==3
                        assert(s.UI.t0==2.5 && s.UI.settings.showTrials && s.UI.settings.plotBehaviorLinearized && s.UI.settings.showBehaviorBelowTrace);
                        rejectNavigation(s.UI.panel.behavior.trialNumber);
                        s.UI.panel.behavior.nextTrial.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile')); assert(current.UI.t0==4.5);
                        s.UI.panel.behavior.previousTrial.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile')); assert(current.UI.t0==2.5);
                        s.UI.elements.lower.time.String='1.25'; s.UI.elements.lower.time.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile')); assert(current.UI.t0==1.25);
                        s.UI.elements.lower.windowsSize.String='0.5'; s.UI.elements.lower.windowsSize.Callback([],[]);
                        s.UI.elements.lower.scaling.String='75'; s.UI.elements.lower.scaling.Callback([],[]);
                        s.UI.elements.lower.slider.Callback(s.UI.elements.lower.slider,[]);
                        s.UI.elements.lower.slider.Value=25; s.UI.elements.lower.slider.Value=50;
                        phase=4; return
                    elseif phase==4
                        assert(s.UI.settings.windowDuration==.5 && s.UI.settings.scalingFactor==75 && abs(s.UI.t0-2.75)<1e-10, ...
                            'Status controls: window=%g, scaling=%g, time=%g',s.UI.settings.windowDuration,s.UI.settings.scalingFactor,s.UI.t0);
                        fig.WindowState='normal'; drawnow; fig.Position=[100 100 1500 900]; pause(.1);
                        settleSections(s); capture(fig,'wide');
                        raw=s.ephys.raw; settings=s.UI.settings; height=s.UI.statusStrip.PreferredHeight;
                        fig.WindowState='normal'; drawnow; fig.Position=[100 100 900 700]; pause(.1); settleSections(s);
                        assert(s.UI.statusStrip.PreferredHeight>height,'Status strip must wrap between explicit wide and narrow viewport sizes.');
                        current=state(findCallback(fig,'loadFromFile'));
                        assert(isequaln(current.ephys.raw,raw) && isequaln(current.UI.settings,settings));
                        bounds=getpixelposition(s.UI.statusStrip.Panel);
                        for name=fieldnames(s.UI.elements.lower)'
                            position=getpixelposition(s.UI.elements.lower.(name{1}));
                            assert(position(1)>=0 && position(2)>=0 && position(1)+position(3)<=bounds(3)+1 && position(2)+position(4)<=bounds(4)+1);
                        end
                        % Replot at the settled viewport dimensions for capture.
                        s.UI.elements.lower.time.Callback([],[]); phase=5; return
                    elseif phase==5
                        settleSections(s); capture(fig,'narrow');
                        s.UI.panel.states.showStates.Callback([],[]);
                        s.UI.panel.behavior.showBehavior.Value=0; s.UI.panel.behavior.showBehavior.Callback([],[]);
                        s.UI.panel.behavior.showTrials.Value=1; s.UI.panel.behavior.showTrials.Callback([],[]);
                        phase=6; return
                    else
                        assert(~s.UI.settings.showStates && ~s.UI.settings.showBehavior && ~s.UI.settings.showTrials);
                    end
                elseif scenario==12
                    if phase==0
                        s.UI.uitabgroup.Selection=2;
                        raw=s.ephys.raw; settings=s.UI.settings;
                        for width=[240 330]
                            s.UI.grid_panels.Widths=[width -1]; settleSections(s);
                            for k=1:numel(s.UI.spikeSections)
                                section=s.UI.spikeSections{k};
                                section.setCollapsed(true); settleSections(s);
                                section.setCollapsed(false); settleSections(s);
                                idx=find(s.UI.panel.spikedata.main.Contents==section.Panel);
                                assert(s.UI.panel.spikedata.main.Heights(idx)==section.PreferredHeight);
                            end
                        end
                        current=state(findCallback(fig,'loadFromFile'));
                        assert(isequaln(current.ephys.raw,raw) && isequaln(current.UI.settings,settings));
                        s.UI.panel.spikes.showSpikes.Value=1; s.UI.panel.spikes.showSpikes.Callback([],[]);
                        s.UI.panel.spikes.showSpikesBelowTrace.Value=1; s.UI.panel.spikes.showSpikesBelowTrace.Callback([],[]);
                        phase=1; return
                    elseif phase==1
                        assert(s.UI.settings.showSpikes && s.UI.settings.spikesBelowTrace);
                        assert(isequal(s.data.spikes.UID,1:4) && strcmp(s.UI.panel.spikes.setSpikesYData.Enable,'on'));
                        assert(numel(findall(s.UI.plot_axis1,'Type','line','LineStyle','none','Marker',s.UI.settings.rasterMarker))>=4,'Spike rasters did not render.');
                        s.UI.panel.cell_metrics.useMetrics.Value=1; s.UI.panel.cell_metrics.useMetrics.Callback([],[]);
                        s.UI.panel.spikes.populationRate.Value=1;
                        s.UI.panel.spikes.populationRateWindow.String='0.05'; s.UI.panel.spikes.populationRateSmoothing.String='3';
                        s.UI.panel.spikes.populationRate.Callback([],[]);
                        phase=2; return
                    elseif phase==2
                        assert(s.UI.settings.useMetrics && size(s.UI.table.cells.Data,1)==4);
                        assert(s.UI.settings.showPopulationRate && s.UI.settings.populationRateWindow==.05 && s.UI.settings.populationRateSmoothing==3);
                        s.UI.panel.spikes.populationRateWindow.String='0.123'; s.UI.panel.spikes.populationRateSmoothing.String='bad';
                        s.UI.panel.spikes.populationRate.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile'));
                        assert(current.UI.settings.populationRateWindow==.05 && current.UI.settings.populationRateSmoothing==3);
                        s.UI.panel.spikes.populationRateWindow.String='0.05'; s.UI.panel.spikes.populationRateSmoothing.String='3';
                        filter=s.UI.panel.cell_metrics.textFilter;
                        filter.String='.firingRate < -1 OR .firingRate < -2 OR .firingRate > 0'; filter.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile')); assert(isequal(current.UI.params.subsetFilter,1:4));
                        filter.String='nothing matches this'; filter.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile')); assert(isequal(current.UI.params.subsetFilter,-1));
                        filter.String='CA1 OR '; filter.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile')); assert(isequal(current.UI.params.subsetFilter,-1));
                        filter.String=''; filter.Callback([],[]);

                        assert(any(contains(s.UI.legend,'Population rate')));
                        s.UI.panel.cell_metrics.sortingMetric.Value=find(strcmp(s.UI.panel.cell_metrics.sortingMetric.String,'firingRate'));
                        s.UI.panel.cell_metrics.sortingMetric.Callback([],[]);
                        s.UI.panel.spikes.reverseSpikeSorting.Value=1; s.UI.panel.spikes.reverseSpikeSorting.Callback([],[]);
                        s.UI.panel.cell_metrics.groupMetric.Value=find(strcmp(s.UI.panel.cell_metrics.groupMetric.String,'brainRegion'));
                        s.UI.panel.cell_metrics.groupMetric.Callback([],[]);
                        s.UI.panel.cell_metrics.textFilter.String='.firingRate > 10'; s.UI.panel.cell_metrics.textFilter.Callback([],[]);
                        phase=3; return
                    elseif phase==3
                        assert(strcmp(s.UI.params.sortingMetric,'firingRate') && strcmp(s.UI.settings.reverseSpikeSorting,'descend'));
                        assert(strcmp(s.UI.params.groupMetric,'brainRegion') && isequal(s.UI.params.subsetFilter,[2 4]));
                        s.UI.listbox.cellTypes.Value=find(strcmp(s.UI.params.cellTypes,'Interneuron'));
                        s.UI.listbox.cellTypes.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile')); assert(isequal(current.UI.params.subsetCellType,[2 4]));
                        s.UI.cellSelectionControls.none.Callback(s.UI.cellSelectionControls.none,[]);
                        phase=4; return
                    elseif phase==4
                        assert(isempty(s.UI.params.subsetTable));
                        s.UI.cellSelectionControls.all.Callback(s.UI.cellSelectionControls.all,[]);
                        s.UI.listbox.cellTypes.Value=1:numel(s.UI.params.cellTypes); s.UI.listbox.cellTypes.Callback([],[]);
                        s.UI.panel.cell_metrics.textFilter.String=''; s.UI.panel.cell_metrics.textFilter.Callback([],[]);
                        phase=5; return
                    elseif phase==5
                        assert(isequal(s.UI.params.subsetTable,1:4) && isequal(s.UI.params.subsetFilter,1:4));
                        settleSections(s); s.UI.panel.spikedata.main1.VerticalOffsets=0; drawnow; capture(fig,'spikes');
                        bounds=getpixelposition(s.UI.panel.spikedata.main1);
                        s.UI.panel.spikedata.main1.VerticalOffsets=max(0,s.UI.panel.spikedata.main1.MinimumHeights-bounds(4));
                        drawnow; capture(fig,'population');
                        s.UI.panel.cell_metrics.useMetrics.Value=0; s.UI.panel.cell_metrics.useMetrics.Callback([],[]);
                        s.UI.panel.spikes.populationRate.Value=0; s.UI.panel.spikes.populationRate.Callback([],[]);
                        s.UI.panel.spikes.showSpikes.Value=0; s.UI.panel.spikes.showSpikes.Callback([],[]);
                        phase=6; return
                    else
                        assert(~s.UI.settings.useMetrics && ~s.UI.settings.showSpikes && ~s.UI.settings.showPopulationRate);
                        assert(strcmp(s.UI.panel.cell_metrics.textFilter.Enable,'off'));
                    end
                elseif scenario==11

                    if phase==0
                        s.UI.panel.general.lowerBand.String='20'; s.UI.panel.general.higherBand.String='180';
                        s.UI.panel.general.lowerBand.Callback(s.UI.panel.general.lowerBand,[]);
                        current=state(findCallback(fig,'loadFromFile')); assert(current.UI.settings.filterTraces);
                        s.UI.panel.general.filterToggle.Value=0; s.UI.panel.general.filterToggle.Callback(s.UI.panel.general.filterToggle,[]);
                        s=state(findCallback(fig,'loadFromFile'));
                        oldFilter=s.UI.settings.filter; low=s.UI.panel.general.lowerBand.String; high=s.UI.panel.general.higherBand.String;
                        for values={{'NaN','100'},{'100','20'},{'20 30','100'},{'20','1000'}}
                            s.UI.panel.general.lowerBand.String=values{1}{1}; s.UI.panel.general.higherBand.String=values{1}{2};
                            s.UI.panel.general.lowerBand.Callback(s.UI.panel.general.lowerBand,[]);
                            current=state(findCallback(fig,'loadFromFile')); assert(isequaln(current.UI.settings.filter,oldFilter));
                            assert(current.UI.settings.filterTraces==s.UI.settings.filterTraces);
                        end
                        s.UI.panel.general.lowerBand.String=low; s.UI.panel.general.higherBand.String=high;
                    end
                    if phase==0
                        s.UI.uitabgroup.Selection=4;
                        raw=s.ephys.raw; settings=s.UI.settings;
                        for width=[240 330]
                            s.UI.grid_panels.Widths=[width -1]; settleSections(s);
                            for k=1:numel(s.UI.analysisSections)
                                section=s.UI.analysisSections{k};
                                section.setCollapsed(true); settleSections(s);
                                section.setCollapsed(false); settleSections(s);
                            end
                            heights=cellfun(@(section) section.PreferredHeight,s.UI.analysisSections);
                            assert(isequal(s.UI.panel.analysis.main.Heights,heights(:)));
                            for k=2:numel(s.UI.analysisSections)
                                upper=getpixelposition(s.UI.analysisSections{k-1}.Panel,true);
                                lower=getpixelposition(s.UI.analysisSections{k}.Panel,true);
                                assert(lower(2)+lower(4)<=upper(2)+1,'Analysis sections overlap.');
                            end
                        end
                        oldHeight=s.UI.panel.analysis.main1.MinimumHeights;
                        extra=s.UI.rmsSection.addField('extension','Optional setting','edit','String','draft'); settleSections(s);
                        assert(s.UI.panel.analysis.main1.MinimumHeights>oldHeight);
                        s.UI.rmsSection.setRowVisible('extension',false); settleSections(s);
                        assert(strcmp(extra.String,'draft'));
                        s.UI.rmsSection.removeRow('extension'); settleSections(s);
                        current=state(findCallback(fig,'loadFromFile'));
                        assert(isequaln(current.ephys.raw,raw),'Analysis layout changed raw data.');
                        if ~isequaln(current.UI.settings,settings), disp(ce.data.sessionChanges(settings,current.UI.settings)); end
                        assert(isequaln(current.UI.settings,settings),'Analysis layout changed settings.');
                        s.UI.panel.csd.showCSD.Value=1; s.UI.panel.csd.showCSD.Callback([],[]);
                        phase=1; return
                    elseif phase==1
                        assert(s.UI.settings.CSD.show && numel(findall(s.UI.plot_axis1,'Type','surface'))==4);
                        settleSections(s); capture(fig,'csd');
                        s.UI.panel.csd.showCSD.Value=0; s.UI.panel.csd.showCSD.Callback([],[]);
                        s.UI.panel.RMSnoiseInset.showRMSnoiseInset.Value=1;
                        s.UI.panel.RMSnoiseInset.filter.Value=3;
                        s.UI.panel.RMSnoiseInset.lowerBand.String='20'; s.UI.panel.RMSnoiseInset.higherBand.String='180';
                        s.UI.panel.RMSnoiseInset.showRMSnoiseInset.Callback([],[]);
                        phase=2; return
                    elseif phase==2
                        assert(~s.UI.settings.CSD.show && isempty(findall(s.UI.plot_axis1,'Type','surface')));
                        assert(s.UI.settings.plotRMSnoiseInset && s.UI.settings.plotRMSnoise_apply_filter==3);
                        assert(s.UI.settings.plotRMSnoise_lowerBand==20 && s.UI.settings.plotRMSnoise_higherBand==180);
                        assert(numel(s.UI.rmsInset.Points)==4,'RMS inset did not render all groups.');
                        [b,a]=butter(3,[20 180]/(s.ephys.sr/2),'bandpass');
                        expected=rms(filtfilt(b,a,s.ephys.raw(:,s.UI.channelOrder)));
                        assert(max(abs(s.UI.rmsInset.Values(s.UI.channelOrder)-expected))<1e-9);
                        s.UI.panel.instantaneousMetrics.channel.String='2';
                        s.UI.panel.instantaneousMetrics.lowerBand.String='4'; s.UI.panel.instantaneousMetrics.higherBand.String='12';
                        s.UI.panel.instantaneousMetrics.showPower.Value=1; s.UI.panel.instantaneousMetrics.showPhase.Value=1;
                        s.UI.panel.instantaneousMetrics.showSignal.Value=1; s.UI.panel.instantaneousMetrics.showSignal.Callback([],[]);
                        phase=3; return
                    elseif phase==3
                        assert(s.UI.settings.instantaneousMetrics.show && s.UI.settings.instantaneousMetrics.channel==2);
                        assert(all(cellfun(@(label) any(contains(s.UI.legend,label)),{'Amplitude','Phase','Filtered trace'})));
                        settleSections(s); capture(fig,'analysis');
                        % Exercise audio settings without starting an output device.
                        s.UI.panel.audio.gain.Value=4; s.UI.panel.audio.leftChannel.String='2'; s.UI.panel.audio.rightChannel.String='4';
                        s.UI.panel.audio.gain.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile'));
                        assert(current.UI.settings.audioGain==10 && isequal(current.UI.settings.audioChannels,[2 4]) && ~current.UI.settings.audioPlay);
                        s.UI.panel.RMSnoiseInset.showRMSnoiseInset.Value=0; s.UI.panel.RMSnoiseInset.showRMSnoiseInset.Callback([],[]);
                        s.UI.panel.instantaneousMetrics.showPower.Value=0; s.UI.panel.instantaneousMetrics.showPhase.Value=0;
                        s.UI.panel.instantaneousMetrics.showSignal.Value=0; s.UI.panel.instantaneousMetrics.showSignal.Callback([],[]);
                        phase=4; return
                    else
                        assert(~s.UI.settings.instantaneousMetrics.show && ~s.UI.settings.plotRMSnoiseInset);
                        assert(isempty(findall(s.UI.plot_axis1,'Type','line','Marker','o')));
                        assert(~any(contains(s.UI.legend,'Instantaneous metrics')));
                    end
                elseif scenario==10
                    if phase==0
                        initialTime=s.UI.t0; initialScale=s.UI.settings.scalingFactor;
                        s.UI.navigationControls.advance.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile')); assert(current.UI.t0>initialTime);
                        s.UI.navigationControls.back.Callback([],[]);
                        s.UI.navigationControls.increaseAmplitude.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile')); assert(current.UI.settings.scalingFactor>initialScale);
                        s.UI.navigationControls.decreaseAmplitude.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile'));
                        assert(abs(current.UI.settings.scalingFactor-initialScale)<1e-10 && abs(current.UI.t0-initialTime)<1e-10);
                        s.UI.grid_panels.Widths=[330 -1]; settleSections(s);
                        phase=1; return
                    elseif phase==1
                        capture(fig,'general');
                        s.UI.uitabgroup.Selection=3; settleSections(s);
                        row=find(strcmp(s.UI.data.detectecFiles.events,'layout')); assert(isscalar(row));
                        s.UI.table.events_data.Data{row,3}=true;
                        s.UI.table.events_data.CellEditCallback(s.UI.table.events_data,struct('Indices',[row 3],'EditData',true));
                        s.UI.panel.events.eventNumber.String='2'; s.UI.panel.events.eventNumber.Callback([],[]);
                        phase=2; return
                    elseif phase==2
                        assert(s.UI.settings.iEvent==2 && abs(s.UI.t0+s.UI.settings.windowDuration/2-3)<1e-10);
                        s.UI.panel.events.flagEvent.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile')); assert(isequal(current.data.events.layout.flagged,2));
                        s.UI.panel.events.nextEvent.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile')); assert(current.UI.settings.iEvent==3);
                        s.UI.panel.events.previousEvent.Callback([],[]);
                        current=state(findCallback(fig,'loadFromFile')); assert(current.UI.settings.iEvent==2);
                        phase=3; return
                    elseif phase==3
                        settleSections(s); capture(fig,'events');
                        s.UI.uitabgroup.Selection=4; settleSections(s);
                        s.UI.panel.spectrogram.showSpectrogram.Value=1;
                        s.UI.panel.spectrogram.freq_high.String='120';
                        s.UI.panel.spectrogram.showSpectrogram.Callback([],[]);
                        phase=4; return
                    elseif phase==4
                        assert(s.UI.settings.spectrogram.show && s.UI.settings.spectrogram.freq_high==120);
                        assert(~isempty(findall(s.UI.plot_axis1,'Type','image')),'Spectrogram did not render.');
                        raw=s.ephys.raw; settings=s.UI.settings;
                        for width=[240 330]
                            s.UI.grid_panels.Widths=[width -1]; settleSections(s);
                        end
                        s.UI.spectrogramSection.setCollapsed(true); settleSections(s);
                        s.UI.spectrogramSection.setCollapsed(false); settleSections(s);
                        current=state(findCallback(fig,'loadFromFile'));
                        assert(isequaln(current.ephys.raw,raw) && isequaln(current.UI.settings,settings));
                        % Request a plot pass after the viewport resizes before capture.
                        s.UI.panel.spectrogram.showSpectrogram.Callback([],[]);
                        phase=5; return
                    elseif phase==5
                        settleSections(s); capture(fig,'spectrogram');
                        s.UI.panel.spectrogram.showSpectrogram.Value=0;
                        s.UI.panel.spectrogram.showSpectrogram.Callback([],[]); phase=6; return
                    else
                        assert(~s.UI.settings.spectrogram.show && isempty(findall(s.UI.plot_axis1,'Type','image')));
                    end
                elseif scenario==9
                    if phase==0
                        raw=s.ephys.raw; settings=s.UI.settings;
                        originalHeight=s.UI.panel.general.main1.MinimumHeights;
                        example=s.UI.traceSection.addField('extensionExample','Example setting','edit','String','5'); drawnow; s.UI.traceSectionListener.flush(); drawnow;
                        assert(s.UI.panel.general.main1.MinimumHeights>originalHeight);
                        s.UI.traceSection.setRowVisible('extensionExample',false); drawnow; s.UI.traceSectionListener.flush(); drawnow;
                        assert(strcmp(example.String,'5'));
                        s.UI.traceSection.setRowVisible('extensionExample',true);
                        s.UI.traceSection.setCollapsed(true); drawnow; s.UI.traceSectionListener.flush(); drawnow;
                        assert(s.UI.panel.general.main1.MinimumHeights<originalHeight);
                        s.UI.traceSection.setCollapsed(false);
                        s.UI.traceSection.removeRow('extensionExample');
                        s.UI.grid_panels.Widths=[240 -1]; drawnow; s.UI.traceSectionListener.flush(); drawnow;
                        s.UI.grid_panels.Widths=[330 -1]; drawnow; s.UI.traceSectionListener.flush(); drawnow;
                        s.UI.panel.general.main1.VerticalOffsets=0; drawnow; s.UI.traceSectionListener.flush(); drawnow;
                        nav=getpixelposition(s.UI.panel.general.navigation,true);
                        pane=getpixelposition(s.UI.traceSection.Panel,true);
                        viewport=getpixelposition(s.UI.panel.general.main1,true);
                        assert(nav(2)+nav(4)<=viewport(2)+viewport(4)+2,'Navigation must remain inside the sidebar viewport.');
                        assert(pane(2)+pane(4)<=nav(2)+1,'Trace section must not overlap navigation.');
                        current=state(findCallback(fig,'loadFromFile'));
                        assert(isequaln(current.ephys.raw,raw) && isequaln(current.UI.settings,settings));
                        s.UI.panel.general.lowerBand.String='300';
                        s.UI.panel.general.lowerBand.Callback(s.UI.panel.general.lowerBand,[]);
                        phase=1; return
                    elseif phase==1
                        assert(s.ephys.loaded && s.UI.settings.filterTraces && s.UI.settings.filter.lowerBand==300);
                        s.UI.panel.general.filterToggle.Value=0;
                        s.UI.panel.general.filterToggle.Callback(s.UI.panel.general.filterToggle,[]);
                        s.UI.panel.general.plotStyle.Value=4;
                        s.UI.panel.general.plotStyle.Callback(s.UI.panel.general.plotStyle,[]);
                        phase=2; return
                    else
                        assert(s.ephys.loaded && ~s.UI.settings.filterTraces && s.UI.settings.plotStyle==4 && s.ephys.sr==1000);
                        s.UI.traceSectionListener.flush();
            for k=1:numel(s.UI.generalActionBindings), s.UI.generalActionBindings{k}.flush(); end
            s.UI.timeseriesActionsBinding.flush(); drawnow;
                        if ~isempty(captureFile), frame=getframe(fig); imwrite(frame.cdata,captureFile); end
                    end
                elseif scenario==8
                    assert(s.UI.t_total==0 && ~s.ephys.loaded && isempty(s.ephys.traces));
                elseif scenario==7
                    assert(abs(s.UI.t_total-.02)<eps && size(s.ephys.raw,1)==40 && s.ephys.raw(end,1)==40);
                    assert(isfinite(s.UI.elements.lower.slider.Value));
                elseif scenario==6 && phase==0
                    s.UI.panel.general.plotStyle.Value=4; s.UI.panel.general.plotStyle.Callback([],[]); phase=1; return
                elseif phase==0 || (scenario==6 && phase==1)
                    assert(s.UI.t_total==6,'Duration must use the active stream precision.');
                    forward=findall(fig,'Type','uicontrol','Style','pushbutton','String',char(8594));
                    forward=forward(contains(get(forward,'Tooltip'),'Forward in time'));
                    assert(numel(forward)==1); forward.Callback(forward,[]); phase=2; return
                else
                    expected=round(s.UI.t0*s.ephys.sr)+size(s.ephys.raw,1);
                    if scenario==6, expected=2*expected-1; end
                    assert(s.ephys.raw(end,1)==expected,'Navigation returned the wrong sample.');
                end
                completed=true; delete(fig);
            end
        catch exception
            failure=exception; completed=true; delete(findall(0,'Type','figure'));
        end
    end
    function press(parent,label)
        button=findall(parent,'Type','uicontrol','Style','pushbutton','String',label);
        if numel(button)>1, button=button(contains(get(button,'Tooltip'),'channel tag')); end
        assert(isscalar(button),'Expected one button: %s',label); button.Callback(button,[]);
    end
    function record=firstRecord(value,collection)
        if strcmp(collection,'timeSeries'), record=value.timeSeries.adc;
        else, record=value.(collection){1}; end
    end
    function remainingDialog(child,action)
        if startsWith(action,'input')
            channels=findall(child,'Tag','ce_inputsChannels'); channels.String='9';
            press(child,'Save input'); assert(isgraphics(child));
            if strcmp(action,'inputCancel'), press(child,'Cancel'); return; end
            channels.String='8 3'; control=findall(child,'Tag','ce_inputsDescription'); control.String='';
            press(child,'Save input'); assert(~isgraphics(child));
        elseif strcmp(action,'analysisSave')
            control=findall(child,'Tag','ce_analysisValue'); assert(strcmp(control.String,'001'));
            press(child,'Save tag'); assert(~isgraphics(child));
        else
            channels=findall(child,'Tag','ce_spikeGroupsChannels'); channels.String='1 1';
            press(child,'Save'); assert(isgraphics(child)); channels.String='3 1';
            press(child,'Save'); assert(~isgraphics(child));
        end
    end

    function recordDialog(child,kind,action)
        kinds={'epoch','tracking','sorting','timeSeries'}; k=find(strcmp(kinds,kind),1);
        labels={'Save epoch','Save behavior','Save sorting','Save time serie'}; label=labels{k};
        if strcmp(action,'repairPrecision')
            control=findall(child,'Tag','ceRecord_seriesType'); assert(strcmp(control.String{control.Value},'customStream'));
            control=findall(child,'Tag','ceRecord_precision'); assert(strcmp(control.String{control.Value},'unsupported'));
            press(child,label); assert(isgraphics(child));
            control.Value=find(strcmp(control.String,'int16'),1); press(child,label); assert(~isgraphics(child)); return
        end
        if strcmp(action,'preserveChoices')
            control=findall(child,'Tag','ceRecord_method'); assert(strcmp(control.String{control.Value},'Lab custom sorter'));
            control=findall(child,'Tag','ceRecord_format'); assert(strcmp(control.String{control.Value},'Custom files'));
            press(child,label); assert(~isgraphics(child)); return
        end
        if strcmp(action,'duplicateCancel'), press(child,'Cancel'); return; end
        if strcmp(action,'duplicateSave'), press(child,label); assert(~isgraphics(child)); return; end
        if strcmp(action,'collision')
            press(child,label); assert(isgraphics(child)); press(child,'Cancel'); return
        end
        if strcmp(action,'noEpoch')
            control=findall(child,'Tag','ceRecord_epoch'); assert(numel(control.String)==1 && control.Value==1);
            set(findall(child,'Tag','ceRecord_framerate'),'String','15'); press(child,label); assert(~isgraphics(child)); return
        end
        early={'name','filenames','relativePath','fileName'}; late={'stopTime','framerate','channels','sr'};
        bad={'-1','NaN','5','0'};
        set(findall(child,'Tag',['ceRecord_',early{k}]),'String','changed');
        set(findall(child,'Tag',['ceRecord_',late{k}]),'String',bad{k});
        press(child,label); assert(isgraphics(child));
        assert(strcmp(get(findall(child,'Tag',['ceRecord_',early{k}]),'String'),'changed'));
        if strcmp(action,'invalidCancel'), press(child,'Cancel'); return; end
        if strcmp(action,'invalidClose'), close(child); return; end
        switch kind
            case 'epoch'
                set(findall(child,'Tag','ceRecord_startTime'),'String','0'); set(findall(child,'Tag','ceRecord_stopTime'),'String','1');
                set(findall(child,'Tag','ceRecord_notes'),'String','');
            case 'tracking'
                set(findall(child,'Tag','ceRecord_framerate'),'String',''); set(findall(child,'Tag','ceRecord_equipment'),'String','');
                set(findall(child,'Tag','ceRecord_epoch'),'Value',1);
            case 'sorting'
                set(findall(child,'Tag','ceRecord_channels'),'String','4 2'); set(findall(child,'Tag','ceRecord_relativePath'),'String','group/phy2');
                set(findall(child,'Tag','ceRecord_manuallyCurated'),'Value',1);
            case 'timeSeries'
                set(findall(child,'Tag','ceRecord_sr'),'String','1000'); set(findall(child,'Tag','ceRecord_nSamples'),'String','0');
                set(findall(child,'Tag','ceRecord_leastSignificantBit'),'String','0'); set(findall(child,'Tag','ceRecord_equipment'),'String','');
        end
        press(child,label); assert(~isgraphics(child));
    end

    function assignmentDialog(child,action)
        channels=findall(child,'Tag','ceAssignmentChannels'); groups=findall(child,'Tag','ceAssignmentGroups');
        channels.String='4 2'; groups.String='2';
        label='Save tag'; if strcmp(child.Name,'Brain region'), label='Save region'; end
        if startsWith(action,'invalid')
            if strcmp(action,'invalidName')
                set(findall(child,'Tag','ceAssignmentName'),'String','bad tag');
            else
                groups.String='1+1';
            end
            press(child,label); assert(isgraphics(child));
            assert(strcmp(channels.String,'4 2'),'Rejected saves must preserve typed input.');
            if strcmp(action,'invalidClose'), close(child); else, press(child,'Cancel'); end
        else
            if strcmp(action,'clear'), channels.String=''; groups.String=''; end
            press(child,label);
        end
        assert(~isgraphics(child));
    end

    function settleSections(s)
        drawnow;
        for pass=1:2
            s.UI.sidebarRegistry.flush();
            for k=1:numel(s.UI.tableBindings), s.UI.tableBindings{k}.flush(); end
            s.UI.traceSectionListener.flush();
            for k=1:numel(s.UI.generalActionBindings), s.UI.generalActionBindings{k}.flush(); end
            s.UI.timeseriesActionsBinding.flush();
            s.UI.eventsSectionBinding.flush(); s.UI.statesSectionBinding.flush(); s.UI.behaviorSectionBinding.flush();
            s.UI.statusStripBinding.flush();
            for k=1:numel(s.UI.spikeSectionBindings), s.UI.spikeSectionBindings{k}.flush(); end
            for k=1:numel(s.UI.analysisSectionBindings), s.UI.analysisSectionBindings{k}.flush(); end
            drawnow;
        end
    end
    function awaitSummary(fig)
        started=tic;
        while toc(started)<15
            pause(.04); drawnow; current=state(findCallback(fig,'loadFromFile'));
            if isempty(current.UI.summaryJob), break; end
        end
        assert(isempty(current.UI.summaryJob) && ~isempty(current.UI.signalSummary), ...
            'Summary build did not complete: %s',current.UI.summaryControls.status.TooltipString);
    end
    function rejectNavigation(control)
        fig=ancestor(control,'figure'); originalText=control.String; before=state(findCallback(fig,'loadFromFile'));
        for text={'1.5','1 2','NaN','-1','99999'}
            control.String=text{1}; control.Callback([],[]);
            current=state(findCallback(fig,'loadFromFile')); assert(isequaln(current.UI.t0,before.UI.t0));
            assert(isequaln(current.UI.settings.iEvent,before.UI.settings.iEvent));
        end
        control.String=originalText;
    end
    function capture(fig,label)
        if isempty(captureFile), return; end
        [directory,name,extension]=fileparts(captureFile);
        frame=getframe(fig); imwrite(frame.cdata,fullfile(directory,[name,'-',label,extension]));
    end
    function writeStub(name,value)
        writeMigrationStub(folder,name,value);
    end
end
function finish(oldPath,oldDirectory,folder)
cd(oldDirectory); path(oldPath); clear gui_session NeuroScope2 uiwait
delete(findall(0,'Type','figure'));
for key={'ceAuditImportAction','ceAuditImportFailure'}
    if isappdata(0,key{1}), rmappdata(0,key{1}); end
end
clear sessionTemplate listdlg uigetfile uigetdir
if isfolder(folder), rmdir(folder,'s'); end
end
function callback=findCallback(fig,name)
for item=findall(fig,'Type','uimenu')'
    fun=item.MenuSelectedFcn;
    if isa(fun,'function_handle')
        details=functions(fun); if contains(details.function,name), callback=fun; return; end
    end
end
error('test:MissingCallback','Missing %s',name);
end
function result=state(fun)
% Snapshot of a viewer's state as a struct with fields UI, data, ...
details=functions(fun);
for item=details.workspace(:)'
    % NeuroScope2 keeps its state in a handle object: copy it, so that a snapshot
    % taken before an action is not changed by that action.
    if isfield(item{1},'app') && isa(item{1}.app,'ce.ui.neuroscope.ViewerState')
        result=struct;
        for name=properties(item{1}.app)', result.(name{1})=item{1}.app.(name{1}); end
        return
    end
    if isfield(item{1},'UI'), result=item{1}; return; end
end
error('test:MissingState','Missing UI workspace');
end

function section=smokeSidebarSection(parent,context)
section=ce.ui.layout.RowSection(parent,'Extension example',context.fontSize);
edit=section.addField('draft','Draft value','edit','String','example');
button=section.addControl('inspect','pushbutton','String','Inspect session','Callback',@inspectSession);
setappdata(section.Panel,'draft',edit); setappdata(section.Panel,'inspect',button);
    function inspectSession(~,~)
        session=context.getSession();
        setappdata(section.Panel,'sessionName',session.general.name);
    end
end
