function preview=sessionPreview(session)
%SESSIONPREVIEW Read-only draft context. Binary files are stat'ed, never read.
report=ce.data.validateSessionMetadata(session); checks=report.checks;
preview=struct('report',report,'summary','','rawFile','','fileBytes',[], ...
    'duration',[],'channels',[],'probe',struct('ids',[],'x',[],'y',[]), ...
    'groups',{{{}, {}}},'annotations',struct('name',{},'path',{},'channels',{}), ...
    'badChannels',[],'epochs',struct('row',{},'name',{},'start',{},'stop',{},'overlap',{}));
n=get('extracellular.nChannels'); sr=get('extracellular.sr'); samples=get('extracellular.nSamples');
duration=get('general.duration'); precision=get('extracellular.precision');
if scalar(duration) && duration>=0, preview.duration=duration; end
if scalar(n) && n>0 && n==fix(n), preview.channels=n; end
x=get('extracellular.chanCoords.x'); y=get('extracellular.chanCoords.y');
if ~isempty(preview.channels) && isnumeric(x) && isnumeric(y) && isreal(x) && isreal(y)
    count=min([n,numel(x),numel(y)]); ids=(1:count)'; x=x(1:count); y=y(1:count);
    valid=isfinite(x(:)) & isfinite(y(:));
    preview.probe=struct('ids',ids(valid),'x',reshape(x(valid),[],1),'y',reshape(y(valid),[],1));
end
if ~isempty(preview.channels) && numel(preview.probe.ids)<n
    add('UnplacedChannels','extracellular.chanCoords','warning',sprintf('%d of %d channels have no finite x/y location; no positions are invented.',n-numel(preview.probe.ids),n));
end
for k=1:2
    names={'electrodeGroups','spikeGroups'}; groups=get(['extracellular.',names{k},'.channels']);
    if isnumeric(groups), groups=num2cell(groups,2); end
    if iscell(groups), preview.groups{k}=groups; end
end
% An annotation is the union of explicit physical channels and referenced
% electrode groups. Retain overlapping memberships rather than picking one.
for container={'brainRegions','channelTags'}
    entries=get(container{1});
    if ~isstruct(entries) || ~isscalar(entries), continue; end
    for field=fieldnames(entries)'
        entry=entries.(field{1}); channels=[];
        if ~isstruct(entry) || ~isscalar(entry), continue; end
        if isfield(entry,'channels'), channels=indices(entry.channels,preview.channels); end
        if isfield(entry,'electrodeGroups')
            for group=indices(entry.electrodeGroups,numel(preview.groups{1}))
                channels=[channels,indices(preview.groups{1}{group},preview.channels)]; %#ok<AGROW>
            end
        end
        channels=unique(channels);
        preview.annotations(end+1)=struct('name',field{1},'path',[container{1},'.',field{1}],'channels',channels);
        if strcmp(container{1},'channelTags') && strcmp(field{1},'Bad'), preview.badChannels=channels; end
    end
end
epochs=get('epochs');
if iscell(epochs)
    for k=1:numel(epochs)
        item=epochs{k};
        if ~isstruct(item) || ~isscalar(item) || ~all(isfield(item,{'startTime','stopTime'})) || ...
                ~scalar(item.startTime) || ~scalar(item.stopTime) || item.startTime<0 || item.stopTime<=item.startTime, continue; end
        name=sprintf('Epoch %d',k);
        if isfield(item,'name') && text(item.name), name=char(item.name); end
        preview.epochs(end+1)=struct('row',k,'name',name,'start',item.startTime,'stop',item.stopTime,'overlap',false);
        if ~isempty(preview.duration) && item.stopTime>preview.duration
            add('EpochBeyondDuration',sprintf('epochs{%d}.stopTime',k),'warning','Epoch ends after the declared recording duration.');
        end
    end
end
if ~isempty(preview.epochs)
    if any(diff([preview.epochs.start])<0), add('EpochOrder','epochs','warning','Epoch rows are not in chronological order; the preview preserves their row numbers.'); end
    [~,order]=sort([preview.epochs.start]); furthest=order(1);
    for index=order(2:end)
        if preview.epochs(index).start<preview.epochs(furthest).stop
            preview.epochs(index).overlap=true; preview.epochs(furthest).overlap=true;
            add('EpochOverlap',sprintf('epochs{%d}',preview.epochs(index).row),'warning','This epoch overlaps another epoch (orange in the timeline).');
        end
        if preview.epochs(index).stop>preview.epochs(furthest).stop, furthest=index; end
    end
end
if scalar(samples) && samples>=0 && scalar(sr) && sr>0 && ~isempty(preview.duration)
    if abs(samples/sr-preview.duration)>(1/sr+eps(max(1,preview.duration))*8)
        add('DurationMismatch','general.duration','warning',sprintf('nSamples / sampling rate is %.9g s; declared duration is %.9g s.',samples/sr,preview.duration));
    end
end
base=get('general.basePath'); name=get('general.name'); raw=get('extracellular.fileName');
fileDescription='Raw file unavailable; no samples read.';
if text(base) && text(name)
    if isempty(raw), raw=[char(name),'.dat']; end
    if text(raw)
        try
            if java.io.File(char(raw)).isAbsolute(), file=char(raw); else, file=fullfile(char(base),char(raw)); end
            preview.rawFile=ce.io.canonicalPath(file); info=[];
            if isfile(preview.rawFile), info=dir(preview.rawFile); end
            if isempty(info)
                add('MissingRawFile','extracellular.fileName','warning','Raw file is unavailable. This does not prevent editing or saving metadata.');
            else
                preview.fileBytes=info(1).bytes; fileDescription=sprintf('Raw file: %.0f bytes (file size only).',info(1).bytes);
                try, bytes=ce.io.binaryPrecision(precision); catch, bytes=[]; end
                if ~isempty(bytes) && ~isempty(preview.channels)
                    frames=info(1).bytes/(n*bytes);
                    if frames~=fix(frames), add('IncompleteFrame','extracellular.precision','warning','File size is not divisible by channels times bytes/sample. Check channel count and precision.'); end
                    if scalar(samples) && samples>=0 && samples~=frames
                        add('SampleCountMismatch','extracellular.nSamples','warning',sprintf('File size implies %.9g samples/channel; metadata declares %.9g.',frames,samples));
                    end
                    if scalar(sr) && sr>0, fileDescription=sprintf('%s\nFile-derived duration: %.9g s at %g Hz.',fileDescription,frames/sr,sr); end
                end
            end
        catch exception
            add('FileInspectionFailed','extracellular.fileName','warning',['Cannot inspect raw file: ',exception.message]);
        end
    else
        add('InvalidRawPath','extracellular.fileName','warning','Raw filename must be text.');
    end
    if ~isfolder(char(base)), add('MissingBasepath','general.basePath','warning','Session directory does not exist.'); end
end
preview.summary=sprintf('Channels: %s   Sampling rate: %s Hz   Precision: %s\nDeclared samples/channel: %s   Duration: %s s\n%s', ...
    describe(n),describe(sr),describe(precision),describe(samples),describe(duration),fileDescription);
preview.report=ce.data.validationReport(checks);
    function value=get(path)
        value=session;
        for part=strsplit(path,'.')
            if ~isstruct(value) || ~isscalar(value) || ~isfield(value,part{1}), value=[]; return; end
            value=value.(part{1});
        end
    end
    function add(code,path,severity,message)
        checks(end+1)=struct('code',code,'path',path,'severity',severity,'message',message);
    end
end
function values=indices(values,limit)
% Invalid entries remain in the validation report, but cannot index the map.
if isempty(limit) || ~isnumeric(values) || ~isreal(values), values=[]; return; end
values=reshape(values,1,[]);
values=unique(values(isfinite(values) & values==fix(values) & values>=1 & values<=limit));
end
function yes=scalar(value)
yes=isnumeric(value) && isreal(value) && isscalar(value) && isfinite(value);
end
function yes=text(value)
yes=(ischar(value) && isrow(value)) || (isstring(value) && isscalar(value) && ~ismissing(value));
end
function value=describe(value)
if isempty(value), value='not specified';
elseif text(value), value=char(value);
elseif scalar(value), value=sprintf('%.9g',value);
else, value='invalid'; end
end
