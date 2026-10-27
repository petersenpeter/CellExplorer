function result=benchmarkChannelQuality(source,destination,captureScreenshot)
%BENCHMARKCHANNELQUALITY Read-only LFP windows, direct references and UI reuse.
% destination is an explicit output directory outside the source recording.
% Native screenshot capture is opt-in and requires an authorized visible run.
if nargin<3, captureScreenshot=false; end
name=ce.io.basenameFromBasepath(source); metadata=fullfile(source,[name,'.session.mat']);
assert(~startsWith([ce.io.canonicalPath(destination),filesep],[ce.io.canonicalPath(source),filesep]), ...
    'Benchmark output must be outside the source recording.');
baseline=ce.pipeline.fileFingerprint(metadata); loaded=load(metadata,'session'); session=loaded.session;
file=fullfile(source,[name,'.lfp']);
if isfield(session.extracellular,'fileNameLFP') && ~isempty(session.extracellular.fileNameLFP)
    file=fullfile(source,session.extracellular.fileNameLFP);
end
precision='int16';
if isfield(session.extracellular,'precisionLfp') && ~isempty(session.extracellular.precisionLfp), precision=session.extracellular.precisionLfp; end
before=dir(file); fid=fopen(file,'r'); assert(fid>=0); reader=onCleanup(@() fclose(fid)); %#ok<NASGU>
owner=figure('Visible','off'); ownerCleanup=onCleanup(@() delete(owner)); %#ok<NASGU>
view=ce.ui.neuroscope.ChannelQualityView(owner,@(~) [],10);
result=struct('matlab',version,'channels',session.extracellular.nChannels,'sourceBytes',before.bytes);
coordinates=struct; if isfield(session.extracellular,'chanCoords'), coordinates=session.extracellular.chanCoords; end
for seconds=[1 10]
    count=round(seconds*session.extracellular.srLfp);
    values=ce.io.readBinaryWindow(fid,session.extracellular.nChannels,precision,0,count);
    values=values*session.extracellular.leastSignificantBit;
    elapsed=zeros(1,5);
    for k=1:5, started=tic; stats=ce.processing.channelQuality(values); elapsed(k)=toc(started); end
    reference=sqrt(mean(values.^2))'; assert(max(abs(stats.rms-reference))<1e-9);
    assert(isequal(stats.peakToPeak,(max(values)-min(values))'));
    info=sprintf('%s | LFP | 0 - %g s | %d samples/channel\nUnfiltered uV; RMS includes DC. Channels are 1-based.',name,seconds,count);
    started=tic; view.refresh(values,seconds,info,coordinates,1:size(values,2)); drawnow; initial=toc(started);
    computations=view.Computations;
    for k=1:5
        started=tic; view.refresh(values,seconds,info,coordinates,1:size(values,2)); drawnow; elapsedUI(k)=toc(started); %#ok<AGROW>
    end
    assert(view.Computations==computations);
    result.(sprintf('window%ds',seconds))=struct('samplesPerChannel',count, ...
        'computeMedianSeconds',median(elapsed),'initialViewSeconds',initial, ...
        'cachedViewMedianSeconds',median(elapsedUI),'referenceMatched',true);
end
after=dir(file); assert(isequal([before.bytes before.datenum],[after.bytes after.datenum]));
assert(strcmp(baseline,ce.pipeline.fileFingerprint(metadata))); result.sourceUnchanged=true;
if ~isfolder(destination), mkdir(destination); end
view.Sort.Value=2; view.Direction.Value=2; view.Sort.Callback([],[]); drawnow;
if captureScreenshot
    view.show(); drawnow;
    frame=getframe(view.Figure); imwrite(frame.cdata,fullfile(destination,'tutorial-channel-quality.png'));
end
ce.io.writeJson(fullfile(destination,'benchmark.json'),result);
disp(result);
end
