function bad_channels = get_bad_channels(session)
% Getting channels marked as Bad in session struct
% session.channelTags.Bad.channels
% session.channelTags.Bad.electrodeGroups
% Compatibility entry point. Implementation: ce.data.getBadChannels.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = session; end
if nargout == 0
    ce.data.getBadChannels(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.data.getBadChannels(ceArgs{:});
    if nargout >= 1, bad_channels = ceOutputs{1}; end
end
end
