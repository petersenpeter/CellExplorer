function recentSessions=recordRecentSession(file,basepath,basename,legacyFile)
%RECORDRECENTSESSION Keep history in personal storage; read legacy history once.
recentSessions=struct('basepaths',{{}},'basenames',{{}}); previous=''; source='';
if isfile(file), previous=ce.pipeline.fileFingerprint(file); source=file;
elseif nargin>3 && isfile(legacyFile), source=legacyFile; end
if ~isempty(source)
    loaded=load(source,'recentSessions');
    if isfield(loaded,'recentSessions')
        value=loaded.recentSessions;
        if isstruct(value) && isscalar(value) && all(isfield(value,{'basepaths','basenames'})) && ...
                iscellstr(value.basepaths) && iscellstr(value.basenames) && numel(value.basepaths)==numel(value.basenames)
            recentSessions=value;
        end
    end
end
same=strcmp(recentSessions.basepaths,basepath) & strcmp(recentSessions.basenames,basename);
recentSessions.basepaths=reshape(recentSessions.basepaths(~same),1,[]);
recentSessions.basenames=reshape(recentSessions.basenames(~same),1,[]);
recentSessions.basepaths{end+1}=basepath; recentSessions.basenames{end+1}=basename;
keep=max(1,numel(recentSessions.basepaths)-14):numel(recentSessions.basepaths);
recentSessions.basepaths=recentSessions.basepaths(keep); recentSessions.basenames=recentSessions.basenames(keep);
folder=fileparts(file); if ~isfolder(folder), mkdir(folder); end
ce.io.writeAtomic(file,@(temporary) ce.io.writeMat(temporary,struct('recentSessions',recentSessions)), ...
    @(temporary) ce.curation.verifyFileRevision(file,previous));
end
