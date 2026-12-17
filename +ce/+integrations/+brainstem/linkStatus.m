function status = linkStatus(session)
%LINKSTATUS How a session is linked to BrainSTEM, for display. Reads the session only.
%
%   status = ce.integrations.brainstem.linkStatus(session)
%
%   status.linked    true when session.general.brainstem names a BrainSTEM session
%   status.url       address of that session in the BrainSTEM web app
%   status.server    BrainSTEM server the link belongs to
%   status.fetched   time of the last synchronization that changed something, as stored
%   status.text      'Not linked', 'Linked' or 'Linked (yyyy-mm-dd)'
%   status.detail    the same in a sentence or two, for a tooltip
%
% No request is made: a session removed in BrainSTEM still reads as linked here.
status = struct('linked',false,'url','','server','','fetched','','text','Not linked', ...
    'detail','Not linked to BrainSTEM. Use the BrainSTEM menu to synchronize.');
[stored,server] = storedLink(session);
if isempty(textValue(stored,'session_id')), return; end
status.linked = true;
status.url = ce.integrations.brainstem.sessionUrl(session);
status.server = server;
status.fetched = textValue(stored,'fetched');
status.text = 'Linked';
status.detail = 'Linked to a session in BrainSTEM.';
if ~isempty(server), status.detail = sprintf('Linked to a session on %s.',server); end
if ~isempty(regexp(status.fetched,'^\d{4}-\d\d-\d\d','once'))
    status.text = sprintf('Linked (%s)',status.fetched(1:10));
    status.detail = sprintf('%s Last synchronized %s.',status.detail,strrep(status.fetched,'T',' '));
end
end
