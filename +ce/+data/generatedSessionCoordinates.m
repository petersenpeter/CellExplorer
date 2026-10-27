function draft=generatedSessionCoordinates(draft,common)
%GENERATEDSESSIONCOORDINATES Produce a candidate without plots or file writes.
if common
    counts=cellfun(@(probe) probe.nChannels,draft.animal.probeImplants);
    assert(isnumeric(counts) && all(isfinite(counts) & counts>0 & counts==fix(counts)) && ...
        sum(counts)==draft.extracellular.nChannels,'ce:data:CoordinateChannels', ...
        'Probe channel counts must cover the recording exactly.');
    draft.extracellular.ccf=ce.processing.generateCommonCoordinates(draft,'plots',false,'saveMat',false);
    return
end
% The legacy generator concatenates groups then sorts channels. Require full
% unique coverage rather than assigning a shorter result to physical channels.
channels=[draft.extracellular.electrodeGroups.channels{:}];
assert(isequal(sort(channels),1:draft.extracellular.nChannels), ...
    'ce:data:CoordinateChannels','Generation needs each physical channel exactly once in electrode groups.');
root=fileparts(which('CellExplorer.m')); file='';
if isfield(draft.animal,'probeImplants') && ~isempty(draft.animal.probeImplants) && isfield(draft.animal.probeImplants{1},'probe')
    file=fullfile(root,'+ChanCoords',[draft.animal.probeImplants{1}.probe,'.probes.chanCoords.channelInfo.mat']);
end
if isfile(file), loaded=load(file,'chanCoords'); coords=loaded.chanCoords;
else, coords=ce.processing.generateChannelCoordinates(draft); end
assert(isnumeric(coords.x) && isnumeric(coords.y) && numel(coords.x)==draft.extracellular.nChannels && ...
    numel(coords.y)==draft.extracellular.nChannels,'ce:data:CoordinateChannels','Coordinate arrays must identify every physical channel.');
draft.extracellular.chanCoords=coords;
end
