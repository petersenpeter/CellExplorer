function chListBrainRegions = findBrainRegion(session)
% Pulls out brain regions from a session and assigns to channels

% By Peter Petersen
% Last edited 31-10-2019
% Compatibility entry point. Implementation: ce.data.getChannelBrainRegions.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = session; end
if nargout == 0
    ce.data.getChannelBrainRegions(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.data.getChannelBrainRegions(ceArgs{:});
    if nargout >= 1, chListBrainRegions = ceOutputs{1}; end
end
end
