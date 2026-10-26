classdef BookmarkStore < handle
    %BOOKMARKSTORE Personal named positions keyed by recording path and basename.
    properties (SetAccess=private)
        Entries = struct('name',{},'time',{})
        File
        Identity
    end
    properties (Access=private)
        Revision = ''
    end
    methods
        function obj=BookmarkStore(directory,basepath,basename)
            obj.Identity=struct('basepath',ce.io.canonicalPath(basepath),'basename',char(basename));
            obj.File=fullfile(directory,[ce.pipeline.fingerprint(obj.Identity),'.mat']);
            if ~isfile(obj.File), return; end
            before=ce.pipeline.fileFingerprint(obj.File); stored=load(obj.File);
            assert(isfield(stored,'bookmarkVersion') && isequal(stored.bookmarkVersion,1) && ...
                isfield(stored,'identity') && isequal(stored.identity,obj.Identity) && isfield(stored,'bookmarks'), ...
                'ce:ui:InvalidBookmarks','Unsupported or mismatched bookmark file.');
            obj.validateEntries(stored.bookmarks);
            assert(strcmp(before,ce.pipeline.fileFingerprint(obj.File)), ...
                'ce:ui:BookmarkConflict','Bookmarks changed while loading; reload them.');
            obj.Entries=stored.bookmarks(:)'; obj.Revision=before;
        end
        function add(obj,name,time)
            name=obj.validName(name); validateattributes(time,{'numeric'},{'scalar','real','finite','nonnegative'});
            next=obj.Entries; next(end+1)=struct('name',name,'time',double(time)); obj.commit(next);
        end
        function rename(obj,index,name)
            obj.validIndex(index); next=obj.Entries; next(index).name=obj.validName(name); obj.commit(next);
        end
        function remove(obj,index)
            obj.validIndex(index); next=obj.Entries; next(index)=[]; obj.commit(next);
        end
    end
    methods (Access=private)
        function validIndex(obj,index)
            validateattributes(index,{'numeric'},{'scalar','integer','>=',1,'<=',numel(obj.Entries)});
        end
        function commit(obj,next)
            obj.validateEntries(next);
            current=''; if isfile(obj.File), current=ce.pipeline.fileFingerprint(obj.File); end
            assert(strcmp(current,obj.Revision),'ce:ui:BookmarkConflict', ...
                'Bookmarks changed in another viewer. Reload bookmarks before editing.');
            directory=fileparts(obj.File);
            if ~isfolder(directory)
                [ok,message]=mkdir(directory); if ~ok, error('ce:ui:BookmarkDirectory','%s',message); end
            end
            ce.io.writeMat(obj.File,struct('bookmarkVersion',1,'identity',obj.Identity,'bookmarks',next));
            obj.Entries=next; obj.Revision=ce.pipeline.fileFingerprint(obj.File);
        end
    end
    methods (Static, Access=private)
        function name=validName(name)
            if isstring(name) && isscalar(name), name=char(name); end
            assert(ischar(name) && isrow(name),'ce:ui:InvalidBookmarkName','Enter a bookmark name.');
            name=strtrim(name);
            assert(~isempty(name) && numel(name)<=120 && ~any(name<32), ...
                'ce:ui:InvalidBookmarkName','Use a name of 1 to 120 characters on one line.');
        end
        function validateEntries(entries)
            assert(isstruct(entries) && isequal(sort(fieldnames(entries)),{'name';'time'}) && (isempty(entries) || isvector(entries)), ...
                'ce:ui:InvalidBookmarks','Invalid bookmark entries.');
            names=cell(1,numel(entries));
            for index=1:numel(entries)
                names{index}=lower(ce.ui.neuroscope.BookmarkStore.validName(entries(index).name));
                validateattributes(entries(index).time,{'numeric'},{'scalar','real','finite','nonnegative'});
            end
            assert(numel(unique(names))==numel(names),'ce:ui:DuplicateBookmark','Choose a different bookmark name.');
        end
    end
end
