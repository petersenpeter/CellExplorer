function [stored,server] = storedLink(session)
%STOREDLINK The session's BrainSTEM link block and the server it belongs to.
% The block is session.general.brainstem. It holds session_id, subject_id,
% project_ids, url (address of the session page) and fetched, as the lab tools
% write them; this integration adds server, data_acquisition_id, base,
% updated_at (when BrainSTEM last changed one of the linked records, as read at
% the last synchronization) and time_zone (the zone general.date and general.time
% were read in at the last synchronization).
% A block written without 'server' takes it from the session address. stored is
% an empty struct when there is no block; server is '' when it cannot be told.
stored = struct; server = '';
if ~isstruct(session) || ~isscalar(session) || ~isfield(session,'general') || ~isstruct(session.general) ...
        || ~isscalar(session.general) || ~isfield(session.general,'brainstem')
    return
end
block = session.general.brainstem;
if ~isstruct(block) || ~isscalar(block), return; end
stored = block;
server = textValue(stored,'server');
if isempty(server)
    found = regexp(textValue(stored,'url'),'^(.+?)/private/stem/session/','tokens','once');
    if ~isempty(found), server = found{1}; end
end
if ~isempty(server) && server(end) ~= '/', server(end+1) = '/'; end
end
