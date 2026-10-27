function result=benchmarkPopulationNavigation(source,copies,viewerFile,captureFile,captureScreenshot)
%BENCHMARKPOPULATIONNAVIGATION Actual callbacks at uiwait, without polling delay.
% Optional viewerFile permits paired comparison against an earlier checkout.
% All curation/recovery/preference writes are redirected to temporary fixtures.
if nargin<2, copies=1; end
root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
if nargin<3 || isempty(viewerFile), viewerFile=fullfile(root,'CellExplorer.m'); end
if nargin<4, captureFile=''; end
if nargin<5, captureScreenshot=false; end
if ~captureScreenshot, captureFile=''; end
oldPath=path; oldDirectory=pwd; folder=tempname; mkdir(folder);
cleanup=onCleanup(@() finish(oldPath,oldDirectory,folder)); %#ok<NASGU>
addpath(genpath(root)); copyfile(viewerFile,fullfile(folder,'CellExplorer.m'));
name=ce.io.basenameFromBasepath(source); sourceFile=fullfile(source,[name,'.cell_metrics.cellinfo.mat']);
hash=ce.pipeline.fileFingerprint(sourceFile); loaded=load(sourceFile,'cell_metrics'); single=loaded.cell_metrics;
single.general.basepath=folder; single.general.basename=name; single.general.saveAs='cell_metrics';
% Make connection updates observable even if the supplied fixture has no pairs.
single.putativeConnections=struct('excitatory',[1 2;2 3;3 4;4 5;5 6;6 7], ...
    'inhibitory',[2 4;4 6],'excitatoryTransProb',ones(1,6)*.1,'inhibitoryTransProb',ones(1,2)*.1);
ce.io.writeMat(fullfile(folder,[name,'.cell_metrics.cellinfo.mat']),struct('cell_metrics',single));
if copies==1
    metrics=single;
else
    sessions=cell(1,copies); paths=cell(1,copies);
    for k=1:copies
        paths{k}=fullfile(folder,sprintf('session%02d',k)); mkdir(paths{k});
        sessions{k}=single; sessions{k}.general.basepath=paths{k};
        ce.io.writeMat(fullfile(paths{k},[name,'.cell_metrics.cellinfo.mat']),struct('cell_metrics',sessions{k}));
    end
    metrics=ce.data.assembleMetricBatch(sessions,paths,repmat({name},1,copies),'cell_metrics');
end
writeStub('uiwait','function uiwait(varargin); drawnow; callback=getappdata(0,''cePopulationSmoke''); callback(); end');
writeStub('db_is_active','function value=db_is_active; value=false; end');
writeStub('trackGoogleAnalytics','function trackGoogleAnalytics(varargin); end');
writeStub('setLayout_CellExplorer',sprintf(['function value=setLayout_CellExplorer(value,mode)\n', ...
    'value.showIntroduction=false; value.tSNE.algorithm=''PCA''; value.metricsTable=1; value.autoSaveFrequency=0;\n', ...
    'value.referenceData=''None''; value.groundTruthData=''None''; value.customPlotHistograms=2; end\n']));
addpath(folder); cd(folder); clear CellExplorer uiwait setLayout_CellExplorer; rehash;
phase=0; failure=[]; completed=false; before=[]; started=tic; ready=tic;
result=struct('cells',numel(metrics.UID),'snapshots',{{}},'navigationSeconds',[], 'processingSeconds',[], 'hits',[], 'builds',[]);
setappdata(0,'cePopulationSmoke',@exercise);
CellExplorer('metrics',metrics);
finish(oldPath,oldDirectory,folder);
if ~isempty(failure), rethrow(failure); end
assert(completed); assert(strcmp(hash,ce.pipeline.fileFingerprint(sourceFile)));
result.sourceUnchanged=true; result.elapsedSeconds=toc(started);
disp(rmfield(result,'snapshots'));
    function exercise()
        figs=findall(0,'Type','figure'); fig=[];
        for candidate=figs(:)', if startsWith(candidate.Name,'CellExplorer v'), fig=candidate; break; end, end
        try
            menu=findall(fig,'Type','uimenu','Text','Reload cell metrics'); detail=functions(menu.MenuSelectedFcn);
            for workspace=detail.workspace(:)', if isfield(workspace{1},'cell_metrics'), s=workspace{1}; break; end, end
            if phase>=1 && phase<=5
                result.navigationSeconds(end+1)=toc(ready);
                duration=regexp(s.UI.benchmark.String,'Processing time: ([0-9.e+-]+)','tokens','once');
                result.processingSeconds(end+1)=str2double(duration{1});
            end
            snapshot=struct('cell',s.ii,'subset',s.UI.params.subset,'classification',{s.cell_metrics.putativeCellType},'plots',{{}});
            axesHandles=[s.UI.axes(1:3),s.h_scatter2,s.h_scatter3];
            for k=1:numel(axesHandles), snapshot.plots{k}=plotSnapshot(axesHandles(k)); end
            result.snapshots{end+1}=snapshot;
            if isfield(s.UI,'populationCaches')
                result.hits(end+1,:)=cellfun(@(c) c.Hits,s.UI.populationCaches);
                result.builds(end+1,:)=cellfun(@(c) c.Builds,s.UI.populationCaches);
                if phase>=1 && phase<=5
                    assert(all(result.hits(end,:)>result.hits(end-1,:)),'Navigation did not reuse all three backgrounds.');
                    assert(all(isgraphics(before)),'Navigation replaced a cached population object.');
                elseif ismember(phase,[6 7 8 9 10])
                    assert(any(result.builds(end,:)>result.builds(end-1,:)),'Phase %d: a display or curation change did not invalidate the background.',phase);
                elseif phase==11
                    assert(result.builds(end,3)>result.builds(end-1,3),'Deleted graphics did not trigger recovery.');
                end
                before=findobj(s.UI.axes(1),'Type','line','Marker','.');
                assert(~isempty(before),'Missing population points.');
            end
            ready=tic;
            if phase<5
                s.UI.pushbutton.next.Callback(s.UI.pushbutton.next,[]);
            elseif phase==5
                s.UI.checkbox.logx.Value=1-s.UI.checkbox.logx.Value; s.UI.checkbox.logx.Callback([],[]);
            elseif phase==6
                s.UI.listbox.cellClassification.Value=mod(s.clusClas(s.ii),numel(s.UI.preferences.cellTypes))+1;
                s.UI.listbox.cellClassification.Callback([],[]);
            elseif phase==7
                s.UI.textFilter.String='1:12'; s.UI.textFilter.Callback([],[]);
            elseif phase==8
                names=s.UI.popupmenu.xData.String; choice='firingRate';
                if strcmp(s.UI.plot.xTitle,choice), choice='troughToPeak'; end
                s.UI.popupmenu.xData.Value=find(strcmp(names,choice),1);
                s.UI.popupmenu.xData.Callback([],[]);
            elseif phase==9
                s.UI.textFilter.String=''; s.UI.textFilter.Callback([],[]);
            elseif phase==10
                children=s.UI.axes(3).Children; delete(children(end));
                s.UI.pushbutton.next.Callback(s.UI.pushbutton.next,[]);
            else
                if ~isempty(captureFile), frame=getframe(fig); imwrite(frame.cdata,captureFile); end
                completed=true; delete(fig);
            end
            phase=phase+1;
        catch exception
            failure=exception; completed=true; delete(figs(isgraphics(figs)));
        end
    end
    function writeStub(name,text)
        fid=fopen(fullfile(folder,[name,'.m']),'w'); closer=onCleanup(@() fclose(fid)); %#ok<NASGU>
        fprintf(fid,'%s\n',text);
    end
end
function value=plotSnapshot(ax)
items=[findall(ax,'Type','line');findall(ax,'Type','area');findall(ax,'Type','text')]; records=cell(1,numel(items));
for k=1:numel(items)
    item=items(k); record=struct('type',item.Type);
    for field={'XData','YData','ZData','Color','Marker','MarkerSize','LineStyle','LineWidth','FaceColor','FaceAlpha','String','Position'}
        if isprop(item,field{1}), record.(field{1})=get(item,field{1}); end
    end
    records{k}=ce.pipeline.fingerprint(record);
end
value=struct('xlim',ax.XLim,'ylim',ax.YLim,'xscale',ax.XScale,'yscale',ax.YScale,'objects',{sort(records)});
end
function finish(oldPath,oldDirectory,folder)
if ~isfolder(folder), return; end
if isappdata(0,'cePopulationSmoke'), rmappdata(0,'cePopulationSmoke'); end
delete(findall(0,'Type','figure')); cd(oldDirectory); path(oldPath); clear CellExplorer uiwait setLayout_CellExplorer
if isfolder(folder), rmdir(folder,'s'); end
end
