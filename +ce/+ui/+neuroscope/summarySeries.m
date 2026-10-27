function rows=summarySeries(signal,source,activity)
%SUMMARYSERIES Select a bounded level for the whole-recording sidebar plot.
rows=struct('Name',{},'Times',{},'Values',{},'Peak',{});
if ~isempty(signal)
    sizes=cellfun(@(level) numel(level.rms),signal.levels);
    index=find(sizes<=512,1); if isempty(index), index=numel(sizes); end
    level=signal.levels{index}; scale=max([level.peak(isfinite(level.peak)),0]);
    rows(end+1)=struct('Name',sprintf('%s %.3g uV',source,scale),'Times',(level.edges(1:end-1)+level.edges(2:end))/2, ...
        'Values',level.rms,'Peak',level.peak);
end
if ~isempty(activity)
    rows(end+1)=struct('Name',sprintf('Spk/s %.3g',max(activity.rate)),'Times',(activity.edges(1:end-1)+activity.edges(2:end))/2, ...
        'Values',activity.rate,'Peak',NaN(size(activity.rate)));
end
end
