function draft=importBadChannelXML(draft,file)
%IMPORTBADCHANNELXML Convert zero-based XML channels into a staged assignment.
info=ce.io.neurosuite.readXml(file); order=[info.AnatGrps.Channels]; skip=[info.AnatGrps.Skip];
assert(numel(order)==numel(skip),'ce:data:BadChannelXML','XML skip flags must match anatomical channels.');
bad=order(logical(skip))+1;
if isfield(info,'SpkGrps'), bad=union(bad,setdiff(order,[info.SpkGrps.Channels])+1); end
original=struct;
if isfield(draft,'channelTags') && isfield(draft.channelTags,'Bad'), original=draft.channelTags.Bad; end
if isfield(original,'channels'), bad=union(bad,original.channels); end
if isempty(bad), return; end
candidate=ce.data.channelAssignmentCandidate(original,struct('channels',bad),draft.extracellular.nChannels,0);
draft.channelTags.Bad=candidate;
end
