function url = sessionUrl(session)
%SESSIONURL Address of the linked session in the BrainSTEM web app; '' when not linked.
% Read from session.general.brainstem: the stored address, else server and session id.
url = '';
[stored,server] = storedLink(session);
id = textValue(stored,'session_id');
if isempty(id), return; end
url = textValue(stored,'url');
if isempty(url) && ~isempty(server), url = [server,'private/stem/session/',id,'/']; end
end
