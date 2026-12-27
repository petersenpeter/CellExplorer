function [kept,every] = reviewNoted(session)
%REVIEWNOTED What a session's link says waits for a reviewed synchronization.
%   kept.session    labels of what differs in the session and was not sent
%   kept.brainstem  labels of what differs in BrainSTEM and was not taken
%   every           each label once
% See reviewNote, which writes it.
kept = struct('session',{cell(1,0)},'brainstem',{cell(1,0)});
stored = storedLink(session);
if isfield(stored,'needs_review') && isstruct(stored.needs_review) && isscalar(stored.needs_review)
    sides = fieldnames(kept);
    for index = 1:numel(sides)
        if ~isfield(stored.needs_review,sides{index}), continue; end
        list = stored.needs_review.(sides{index});
        if ischar(list) && ~isempty(list), list = {list}; end
        if iscellstr(list) && ~isempty(list), kept.(sides{index}) = reshape(list,1,[]); end %#ok<ISCLSTR>
    end
end
every = unique([kept.session,kept.brainstem],'stable');
end
