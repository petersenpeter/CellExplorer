classdef SessionBookmarkStore < handle
    %SESSIONBOOKMARKSTORE Named recording positions persisted in session.bookmarks.
    % Saves only bookmarks against the latest metadata; unrelated fields survive.
    properties (SetAccess=private)
        Entries = struct('name',{},'time',{})
        File
        Revision = ''
        PreviousRevision = ''
        CanImport = false
        HasBookmarks = false
    end
    properties (Access=private)
        Seed
        BaselinePresent = false
        BaselineEntries
        LegacyFile = ''
        Identity
    end
    methods
        function obj=SessionBookmarkStore(file,session,legacyDirectory)
            obj.File=ce.io.canonicalPath(file); obj.Seed=session;
            if nargin>=3 && ~isempty(legacyDirectory)
                [folder,name]=fileparts(obj.File);
                obj.Identity=struct('basepath',folder,'basename',regexprep(name,'\.session$',''));
                obj.LegacyFile=fullfile(legacyDirectory,[ce.pipeline.fingerprint(obj.Identity),'.mat']);
            end
            obj.reload();
            % The file is authoritative when present. Seed a new recording
            % from the supplied struct without writing during construction.
            if isempty(obj.Revision) && isfield(session,'bookmarks')
                obj.validateEntries(session.bookmarks);
                obj.Entries=session.bookmarks(:)'; obj.HasBookmarks=true; obj.CanImport=false;
            end
        end
        function reload(obj)
            [session,revision]=obj.readCurrent();
            if isfield(session,'bookmarks'), obj.validateEntries(session.bookmarks); end
            obj.BaselinePresent=isfield(session,'bookmarks');
            obj.BaselineEntries=[];
            obj.Entries=struct('name',{},'time',{});
            if obj.BaselinePresent
                obj.BaselineEntries=session.bookmarks;
                obj.Entries=session.bookmarks(:)';
            end
            obj.Revision=revision; obj.HasBookmarks=obj.BaselinePresent;
            obj.CanImport=~obj.HasBookmarks && ~isempty(obj.LegacyFile) && isfile(obj.LegacyFile);
        end
        function add(obj,name,time,varargin)
            name=obj.validName(name); validateattributes(time,{'numeric'},{'scalar','real','finite','nonnegative'});
            next=obj.Entries; next(end+1)=struct('name',name,'time',double(time)); obj.commit(next,varargin{:});
        end
        function rename(obj,index,name,varargin)
            obj.validIndex(index); next=obj.Entries; next(index).name=obj.validName(name); obj.commit(next,varargin{:});
        end
        function remove(obj,index,varargin)
            obj.validIndex(index); next=obj.Entries; next(index)=[]; obj.commit(next,varargin{:});
        end
        function importPersonal(obj,varargin)
            assert(obj.CanImport,'ce:ui:BookmarkConflict','Session bookmarks already exist or no personal bookmarks are available.');
            before=ce.pipeline.fileFingerprint(obj.LegacyFile); stored=load(obj.LegacyFile);
            assert(isfield(stored,'bookmarkVersion') && isequal(stored.bookmarkVersion,1) && ...
                isfield(stored,'identity') && isequal(stored.identity,obj.Identity) && isfield(stored,'bookmarks'), ...
                'ce:ui:InvalidBookmarks','Unsupported or mismatched personal bookmark file.');
            ce.curation.verifyFileRevision(obj.LegacyFile,before);
            obj.commit(stored.bookmarks,varargin{:});
        end
    end
    methods (Access=private)
        function [session,revision]=readCurrent(obj)
            revision=''; session=struct;
            if ~isfile(obj.File), return; end
            revision=ce.pipeline.fileFingerprint(obj.File); stored=load(obj.File,'session');
            assert(isfield(stored,'session') && isstruct(stored.session) && isscalar(stored.session), ...
                'ce:curation:InvalidSessionFile','Expected a session struct in the metadata file.');
            ce.curation.verifyFileRevision(obj.File,revision); session=stored.session;
        end
        function validIndex(obj,index)
            validateattributes(index,{'numeric'},{'scalar','integer','>=',1,'<=',numel(obj.Entries)});
        end
        function commit(obj,next,draft)
            obj.validateEntries(next);
            [session,revision]=obj.readCurrent();
            present=isfield(session,'bookmarks');
            assert(present==obj.BaselinePresent && (~present || isequaln(session.bookmarks,obj.BaselineEntries)) && ...
                ~(isempty(revision) && ~isempty(obj.Revision)), ...
                'ce:ui:BookmarkConflict','Bookmarks changed in another viewer. Reload bookmarks before editing.');
            if isempty(revision)
                session=obj.Seed;
                if nargin>=3, session=draft; end
            end
            session.bookmarks=next(:)';
            result=ce.curation.saveSessionSnapshot(session,obj.File,revision);
            obj.Entries=session.bookmarks; obj.BaselineEntries=session.bookmarks;
            obj.BaselinePresent=true; obj.HasBookmarks=true; obj.CanImport=false;
            obj.PreviousRevision=revision; obj.Revision=result.hash;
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
                names{index}=lower(ce.curation.SessionBookmarkStore.validName(entries(index).name));
                validateattributes(entries(index).time,{'numeric'},{'scalar','real','finite','nonnegative'});
            end
            assert(numel(unique(names))==numel(names),'ce:ui:DuplicateBookmark','Choose a different bookmark name.');
        end
    end
end
