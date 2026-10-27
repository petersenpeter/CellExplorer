classdef ViewerDraftJournal < handle
    %VIEWERDRAFTJOURNAL Crash recovery separate from scientific source files.
    % Journals are per viewer and per source. Restore requires exact source bytes.
    properties (Access=private)
        Directory
        Owner
        Receipts = struct('file',{},'hash',{},'source',{},'content',{})
    end
    methods
        function obj=ViewerDraftJournal(basepath)
            obj.Directory=fullfile(basepath,'.cellexplorer','neuroscope-recovery');
            obj.Owner=char(java.util.UUID.randomUUID);
        end
        function checkpoint(obj,source,sourceHash,draft)
            source=ce.io.canonicalPath(source);
            content=ce.pipeline.fingerprint(struct('sourceHash',sourceHash,'draft',draft));
            file=fullfile(obj.Directory,[ce.pipeline.fingerprint(source),'.',obj.Owner,'.mat']);
            index=find(strcmp({obj.Receipts.file},file),1); previous='';
            if ~isempty(index)
                if strcmp(obj.Receipts(index).content,content), return; end
                previous=obj.Receipts(index).hash;
            end
            record=struct('schemaVersion',1,'source',source,'sourceHash',sourceHash,'draft',draft,'savedAt',now);
            if ~isfolder(obj.Directory)
                [ok,message]=mkdir(obj.Directory); if ~ok, error('ce:recovery:WriteFailed','%s',message); end
            end
            ce.curation.verifyFileRevision(file,previous);
            ce.io.writeAtomic(file,@(temporary) ce.io.writeMat(temporary,struct('record',record)), ...
                @(temporary) ce.curation.verifyFileRevision(file,previous));
            receipt=struct('file',file,'hash',ce.pipeline.fileFingerprint(file),'source',source,'content',content);
            if isempty(index), obj.Receipts(end+1)=receipt; else, obj.Receipts(index)=receipt; end
        end
        function candidates=discover(obj,source)
            source=ce.io.canonicalPath(source);
            files=dir(fullfile(obj.Directory,[ce.pipeline.fingerprint(source),'.*.mat']));
            [~,order]=sort([files.datenum],'descend'); files=files(order);
            candidates=struct('file',{},'hash',{},'record',{},'error',{});
            for k=1:numel(files)
                file=fullfile(files(k).folder,files(k).name);
                if any(strcmp({obj.Receipts.file},file)), continue; end
                item=struct('file',file,'hash','','record',[],'error','');
                try
                    item.hash=ce.pipeline.fileFingerprint(file); loaded=load(file,'record');
                    record=loaded.record;
                    assert(isstruct(record) && isscalar(record) && all(isfield(record, ...
                        {'schemaVersion','source','sourceHash','draft','savedAt'})) && ...
                        isequal(record.schemaVersion,1) && strcmp(record.source,source), ...
                        'ce:recovery:InvalidJournal','Unsupported recovery journal.');
                    ce.curation.verifyFileRevision(file,item.hash); item.record=record;
                    ce.curation.verifyFileRevision(source,record.sourceHash);
                catch exception
                    item.error=exception.message;
                end
                candidates(end+1)=item;
            end
        end
        function draft=restore(obj,item,validator)
            assert(isempty(item.error),'ce:recovery:InvalidJournal','%s',item.error);
            ce.curation.verifyFileRevision(item.file,item.hash);
            ce.curation.verifyFileRevision(item.record.source,item.record.sourceHash);
            draft=item.record.draft;
            if nargin>2, validator(draft); end
            obj.Receipts(end+1)=struct('file',item.file,'hash',item.hash,'source',item.record.source,'content','');
        end
        function retire(obj,source)
            if nargin<2, indices=1:numel(obj.Receipts);
            else, indices=find(strcmp({obj.Receipts.source},ce.io.canonicalPath(source))); end
            for index=fliplr(indices)
                entry=obj.Receipts(index);
                ce.curation.verifyFileRevision(entry.file,entry.hash);
                if isfile(entry.file), delete(entry.file); end
                obj.Receipts(index)=[];
            end
        end
    end
end
