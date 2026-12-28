function session = reviewNote(session,here,there)
%REVIEWNOTE Keep in a session's link what waits for a reviewed synchronization.
%   session = reviewNote(session,here,there)
% here names what differs in the session and was not sent, there what differs in
% BrainSTEM and was not taken (cell arrays of field labels). [] leaves that side
% as it is: an update knows only the first, loading a session only the second.
% Kept in session.general.brainstem.needs_review, and removed when nothing waits.
% ce.brainstem.linkStatus reads it, so the windows can show it. A session without
% a link is returned as it is.
if isempty(fieldnames(storedLink(session))), return; end
kept = reviewNoted(session);
if iscell(here), kept.session = labels(here); end
if iscell(there), kept.brainstem = labels(there); end
if isempty(kept.session) && isempty(kept.brainstem)
    if isfield(session.general.brainstem,'needs_review')
        session.general.brainstem = rmfield(session.general.brainstem,'needs_review');
    end
else
    session.general.brainstem.needs_review = kept;
end
end

function list = labels(list)
list = reshape(list(cellfun(@(entry) ischar(entry) && ~isempty(entry),list)),1,[]);
if isempty(list), list = cell(1,0); end
end
