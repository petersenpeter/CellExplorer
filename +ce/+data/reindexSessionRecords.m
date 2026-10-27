function candidate=reindexSessionRecords(session,kind,order)
%REINDEXSESSIONRECORDS Reorder/delete records and their documented references.
% Channels remain physical IDs; only references to record positions are mapped.
candidate=session;
if strcmp(kind,'epochs')
    count=numel(session.epochs);
elseif ismember(kind,{'electrodeGroups','spikeGroups'})
    count=numel(session.extracellular.(kind).channels);
else
    error('ce:data:RecordCollection','Unsupported record collection: %s.',kind);
end
assert(isnumeric(order) && isreal(order) && (isempty(order) || isvector(order)) && ...
    all(isfinite(order) & order>=1 & order<=count & order==fix(order)) && numel(unique(order))==numel(order), ...
    'ce:data:RecordOrder','Select each retained record once by its existing index.');
order=reshape(order,1,[]); inverse=zeros(1,count); inverse(order)=1:numel(order);
if strcmp(kind,'epochs')
    candidate.epochs=session.epochs(order);
    if isfield(session,'behavioralTracking')
        for k=1:numel(session.behavioralTracking)
            if isfield(session.behavioralTracking{k},'epoch')
                candidate.behavioralTracking{k}.epoch=map(session.behavioralTracking{k}.epoch);
            end
        end
    end
else
    candidate.extracellular.(kind).channels=session.extracellular.(kind).channels(order);
    if isfield(session.extracellular.(kind),'label')
        labels=session.extracellular.(kind).label;
        if numel(labels)<count, labels(end+1:count)={''}; end
        candidate.extracellular.(kind).label=labels(order);
    end
    if strcmp(kind,'spikeGroups'), candidate.extracellular.nSpikeGroups=numel(order); return; end
    candidate.extracellular.nElectrodeGroups=numel(order);
    for collection={'channelTags','brainRegions'}
        key=collection{1}; if ~isfield(session,key), continue; end
        for name=fieldnames(session.(key))'
            if isfield(session.(key).(name{1}),'electrodeGroups')
                candidate.(key).(name{1}).electrodeGroups=map(session.(key).(name{1}).electrodeGroups);
            end
        end
    end
end
    function value=map(value)
        if isempty(value), return; end
        assert(isnumeric(value) && isreal(value) && isvector(value) && ...
            all(isfinite(value) & value>=1 & value<=count & value==fix(value)), ...
            'ce:data:RecordReference','A saved reference is invalid; correct it before reordering records.');
        value=inverse(value); value=value(value>0);
    end
end
