function result=benchmarkChannelActivity(metadata,rawFile,destination)
%BENCHMARKCHANNELACTIVITY Read-only raw windows; compute and inset cache timing.
% Metadata may be a frozen copy while the source recording is in active use.
assert(~startsWith([ce.io.canonicalPath(destination),filesep], ...
    [ce.io.canonicalPath(fileparts(rawFile)),filesep]),'Output must be outside the recording.');
baseline=ce.pipeline.fileFingerprint(metadata); loaded=load(metadata,'session'); session=loaded.session;
before=dir(rawFile); fid=fopen(rawFile,'r'); assert(fid>=0); reader=onCleanup(@() fclose(fid)); %#ok<NASGU>
precision='int16'; if isfield(session.extracellular,'precision'), precision=session.extracellular.precision; end
sr=session.extracellular.sr; channels=session.extracellular.nChannels;
coordinates=struct; if isfield(session.extracellular,'chanCoords'), coordinates=session.extracellular.chanCoords; end
owner=figure('Visible','off','Position',[100 100 1100 750]); cleanup=onCleanup(@() delete(owner)); %#ok<NASGU>
trace=axes(owner); inset=ce.ui.neuroscope.ChannelActivityInset(owner,trace,@(~) []);
result=struct('matlab',version,'channels',channels,'samplingRate',sr,'threshold_uV',50, ...
    'sourceBytes',before.bytes,'scope','Loaded samples only; excludes disk IO and main trace redraw.');
for seconds=[1 10]
    count=round(seconds*sr);
    values=ce.io.readBinaryWindow(fid,channels,precision,0,count)*session.extracellular.leastSignificantBit;
    for metric=1:6
        elapsed=zeros(1,5); cached=elapsed;
        for k=1:5
            started=tic; stats=ce.processing.channelActivity(values,sr,metric,50); elapsed(k)=toc(started);
        end
        assert(all(isfinite(stats.values)));
        started=tic; inset.refresh(values,seconds,sr,metric,50,coordinates,1:channels,false,'Benchmark'); drawnow;
        initial=toc(started); computations=inset.Computations;
        for k=1:5
            started=tic; inset.refresh(values,seconds,sr,metric,50,coordinates,1:channels,false,'Benchmark'); drawnow;
            cached(k)=toc(started);
        end
        assert(inset.Computations==computations);
        result.(sprintf('window%ds',seconds)).(sprintf('metric%d',metric))=struct('label',stats.label, ...
            'computeMedianSeconds',median(elapsed),'initialInsetSeconds',initial, ...
            'cachedInsetMedianSeconds',median(cached),'minimum',min(stats.values),'maximum',max(stats.values));
    end
end
after=dir(rawFile); assert(isequal([before.bytes before.datenum],[after.bytes after.datenum]));
assert(strcmp(baseline,ce.pipeline.fileFingerprint(metadata))); result.sourceUnchanged=true;
if ~isfolder(destination), mkdir(destination); end
ce.io.writeJson(fullfile(destination,'benchmark.json'),result); disp(result);
end
