function draft=importMergePointEpochs(draft,file)
%IMPORTMERGEPOINTEPOCHS Match epochs by name; never repurpose another epoch row.
loaded=load(file,'MergePoints'); points=loaded.MergePoints;
names=points.foldernames; times=points.timestamps;
assert(iscellstr(names) && numel(unique(names))==numel(names) && ...
    isnumeric(times) && isreal(times) && isequal(size(times),[numel(names) 2]), ...
    'ce:data:MergePointIdentity','Merge points need unique folder names and one [start stop] interval per folder.');
if ~isfield(draft,'epochs'), draft.epochs={}; end
existing=cellfun(@(epoch) epoch.name,draft.epochs,'UniformOutput',false);
assert(numel(unique(existing))==numel(existing),'ce:data:MergePointIdentity','Existing epoch names are ambiguous.');
for k=1:numel(names)
    index=find(strcmp(existing,names{k}),1); original=struct;
    if isempty(index), index=numel(draft.epochs)+1; else, original=draft.epochs{index}; end
    draft.epochs{index}=ce.data.sessionRecordCandidate('epoch',original, ...
        struct('name',names{k},'startTime',times(k,1),'stopTime',times(k,2)));
end
end
