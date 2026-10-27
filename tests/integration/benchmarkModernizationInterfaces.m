function result=benchmarkModernizationInterfaces(source,destination,label)
%BENCHMARKMODERNIZATIONINTERFACES Hidden refresh timings, independent of raw IO.
% Use the same source and MATLAB process mode for before/after comparisons.
name=ce.io.basenameFromBasepath(source); file=fullfile(source,[name,'.session.mat']);
hash=ce.pipeline.fileFingerprint(file); loaded=load(file,'session');
model=ce.data.sessionPreview(loaded.session);
fig=figure('Visible','off','Position',[100 100 1100 750]); cleanup=onCleanup(@() delete(fig)); %#ok<NASGU>
panel=uipanel(fig); preview=ce.ui.SessionPreview(panel,@(~,~) [],@(~) []);
preview.update(model,file); drawnow;
elapsed=zeros(1,10);
for k=1:numel(elapsed), started=tic; preview.update(model,file); drawnow; elapsed(k)=toc(started); end
result=struct('matlab',version,'label',label,'previewRepeatedSeconds',elapsed, ...
    'previewMedianSeconds',median(elapsed),'scope','Hidden graphics refresh; no raw file IO or native pointer/rendering measurement.');
delete(panel); ax=axes(fig); inset=ce.ui.neuroscope.RmsInset(fig,ax,@(~) []);
n=model.channels; groups={1:n}; colors=[.2 .7 1]; values=1:n;
inset.refresh(values,groups,colors,[.25 .25]); drawnow;
for k=1:numel(elapsed), started=tic; inset.refresh(values,groups,colors,[.25 .25]); drawnow; elapsed(k)=toc(started); end
result.rmsRepeatedSeconds=elapsed; result.rmsMedianSeconds=median(elapsed);
assert(strcmp(hash,ce.pipeline.fileFingerprint(file))); result.sourceUnchanged=true;
if ~isfolder(destination), mkdir(destination); end
ce.io.writeJson(fullfile(destination,[label,'-refresh.json']),result); disp(result);
end
