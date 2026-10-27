function result=benchmarkSessionPreview(source,destination)
%BENCHMARKSESSIONPREVIEW Read-only metadata/stat inspection on the tutorial.
assert(~startsWith([ce.io.canonicalPath(destination),filesep],[ce.io.canonicalPath(source),filesep]));
name=ce.io.basenameFromBasepath(source); file=fullfile(source,[name,'.session.mat']);
hash=ce.pipeline.fileFingerprint(file); loaded=load(file,'session'); session=loaded.session;
session.general.basePath=source;
times=zeros(1,5);
for k=1:5, started=tic; model=ce.data.sessionPreview(session); times(k)=toc(started); end
raw=dir(model.rawFile); assert(~isempty(raw));
fig=figure('Name','Session preview benchmark','NumberTitle','off','Position',[100 100 850 650],'Visible','off');
cleanup=onCleanup(@() delete(fig)); %#ok<NASGU>
panel=uipanel('Parent',fig); view=ce.ui.SessionPreview(panel,@(~,~) [],@(~) []);
started=tic; view.update(model,file); drawnow; renderSeconds=toc(started);
fig.Visible='on'; drawnow;
if ~isfolder(destination), mkdir(destination); end
frame=getframe(fig); imwrite(frame.cdata,fullfile(destination,'tutorial-preview.png'));
after=dir(model.rawFile); assert(isequal([raw.bytes raw.datenum],[after.bytes after.datenum]));
assert(strcmp(hash,ce.pipeline.fileFingerprint(file)));
result=struct('matlab',version,'channels',model.channels,'placedChannels',numel(model.probe.ids), ...
    'validEpochs',numel(model.epochs),'errors',numel(model.report.errors),'warnings',numel(model.report.warnings), ...
    'rawBytes',model.fileBytes,'modelSeconds',times,'medianModelSeconds',median(times), ...
    'initialHiddenRenderSeconds',renderSeconds,'sourceUnchanged',true);
ce.io.writeJson(fullfile(destination,'benchmark.json'),result); disp(result);
end
