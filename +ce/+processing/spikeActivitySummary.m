function result=spikeActivitySummary(times,duration)
%SPIKEACTIVITYSUMMARY Total spikes/s across loaded units, independent of filters.
validateattributes(duration,{'numeric'},{'scalar','real','positive','finite'});
assert(iscell(times),'ce:overview:InvalidSpikes','Spike times must be a cell array of units.');
edges=linspace(0,duration,513); counts=zeros(1,512); invalid=0;
for k=1:numel(times)
    value=times{k};
    assert(isnumeric(value) && isreal(value) && (isvector(value) || isempty(value)), ...
        'ce:overview:InvalidSpikes','Each unit must contain numeric timestamps in seconds.');
    keep=isfinite(value) & value>=0 & value<=duration; invalid=invalid+sum(~keep(:));
    counts=counts+histcounts(value(keep),edges);
end
result=struct('edges',edges,'rate',counts./diff(edges),'units',numel(times),'excluded',invalid);
end
