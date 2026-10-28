function channels = get_channels_with_tag(session,tag)
% Getting channels with specific tag in session struct, e.g. Bad:
% session.channelTags.Bad.channels
% session.channelTags.Bad.electrodeGroups
% Compatibility entry point. Implementation: ce.data.getChannelsWithTag.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = session; end
if nargin >= 2, ceArgs{end+1} = tag; end
if nargout == 0
    ce.data.getChannelsWithTag(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.data.getChannelsWithTag(ceArgs{:});
    if nargout >= 1, channels = ceOutputs{1}; end
end
end
