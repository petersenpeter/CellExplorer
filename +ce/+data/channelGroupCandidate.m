function candidate=channelGroupCandidate(original,index,channels,label,nChannels)
%CHANNELGROUPCANDIDATE Validate one group without changing order or other fields.
candidate=original;
if ~isfield(candidate,'channels'), candidate.channels={}; end
if isnumeric(candidate.channels), candidate.channels=num2cell(candidate.channels,2)'; end
validateattributes(index,{'numeric'},{'scalar','integer','positive','<=',numel(candidate.channels)+1});
assignment=ce.data.channelAssignmentCandidate(struct,struct('channels',channels),nChannels,0);
assert(~isempty(assignment.channels),'ce:data:EmptyChannelGroup','A channel group must contain at least one channel.');
assert(ischar(label) && (isempty(label) || isrow(label)),'ce:data:ChannelGroupLabel','Label must be text.');
candidate.channels{index}=assignment.channels;
if ~isfield(candidate,'label'), candidate.label=cell(1,numel(candidate.channels)); end
candidate.label{index}=label;
end
