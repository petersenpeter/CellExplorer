function link = currentLink(session,url)
%CURRENTLINK Stored BrainSTEM identities and last-synchronized values for one server.
% Read from session.general.brainstem (see storedLink). A link recorded for another
% server is not used: ids are only meaningful there. link.otherServer names it.
link = struct('url',url,'session','','subject','','dataAcquisition','', ...
    'base',struct('key',{},'local',{},'remote',{}),'otherServer','','timeZone','');
[stored,server] = storedLink(session);
if isempty(textValue(stored,'session_id')), return; end
if ~strcmp(server,url)
    link.otherServer = server;
    if isempty(server), link.otherServer = 'a server the link does not name'; end
    return
end
link.session = textValue(stored,'session_id');
link.subject = textValue(stored,'subject_id');
link.dataAcquisition = textValue(stored,'data_acquisition_id');
link.timeZone = textValue(stored,'time_zone');
if isfield(stored,'base') && isstruct(stored.base) && all(isfield(stored.base,{'key','local','remote'}))
    link.base = reshape(stored.base,1,[]);
end
end
