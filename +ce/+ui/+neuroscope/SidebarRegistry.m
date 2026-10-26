classdef SidebarRegistry < handle
    %SIDEBARREGISTRY Stable section IDs, measured layout and saved collapse state.
    properties (Access=private)
        Entries = struct
        Tabs
        File
        Saved = struct
        FigureListener
        Deleting = false
    end
    methods
        function obj=SidebarRegistry(fig,file,tabs)
            obj.File=file; obj.Tabs=tabs;
            try
                layout=ce.ui.neuroscope.readLayoutPreferences(file);
                obj.Saved=layout.collapsedSections;
            catch exception
                warning('ce:ui:LayoutLoad','Using expanded sections: %s',exception.message);
            end
            obj.FigureListener=addlistener(fig,'ObjectBeingDestroyed',@(~,~) delete(obj));
        end
        function binding=register(obj,id,section,binding)
            obj.checkID(id);
            assert(isa(section,'ce.ui.layout.RowSection') || isa(section,'ce.ui.layout.ResizablePanel'), ...
                'ce:ui:InvalidSection','Sections must be RowSection or ResizablePanel objects.');
            stack=section.Panel.Parent;
            if isa(section,'ce.ui.layout.RowSection') && isfield(obj.Saved,id)
                section.setCollapsed(obj.Saved.(id)); % Restore before listening: no write on open.
            end
            if nargin<4, binding=ce.ui.layout.bindSection(section,stack,stack.Parent); end
            collapseListener=[];
            if isa(section,'ce.ui.layout.RowSection')
                collapseListener=addlistener(section,'CollapsedChanged',@(~,~) obj.saveCollapsed(id,section));
            end
            destroyed=addlistener(section.Panel,'ObjectBeingDestroyed',@(~,~) obj.forget(id));
            obj.Entries.(id)=struct('Section',section,'Binding',binding, ...
                'CollapseListener',collapseListener,'DestroyListener',destroyed);
            binding.flush();
        end
        function section=add(obj,id,tab,builder,context)
            % A factory gets (parent,context) and returns one measured section.
            obj.checkID(id);
            assert(ischar(tab) && isfield(obj.Tabs,tab),'ce:ui:UnknownSidebarTab','Unknown sidebar tab.');
            assert(isa(builder,'function_handle'),'ce:ui:InvalidSectionBuilder','Builder must be a function handle.');
            stack=obj.Tabs.(tab); before=stack.Contents;
            try
                section=builder(stack,context);
                added=setdiff(stack.Contents,before);
                assert((isa(section,'ce.ui.layout.RowSection') || isa(section,'ce.ui.layout.ResizablePanel')) ...
                    && isscalar(section) && isvalid(section) && numel(added)==1 && isequal(added,section.Panel), ...
                    'ce:ui:InvalidSectionBuilder','Builder must return one new measured section in the supplied parent.');
                obj.register(id,section);
            catch exception
                added=setdiff(stack.Contents,before); delete(added(isgraphics(added)));
                obj.flush(); rethrow(exception);
            end
        end
        function section=get(obj,id)
            assert(isfield(obj.Entries,id),'ce:ui:UnknownSection','Unknown section ID: %s',id);
            section=obj.Entries.(id).Section;
        end
        function ids=keys(obj)
            ids=fieldnames(obj.Entries);
        end
        function flush(obj)
            for key=fieldnames(obj.Entries)'
                binding=obj.Entries.(key{1}).Binding;
                if isvalid(binding), binding.flush(); end
            end
        end
        function remove(obj,id)
            section=obj.get(id); stack=section.Panel.Parent;
            obj.forget(id); delete(section); obj.flush();
            if isgraphics(stack) && isgraphics(stack.Parent)
                ce.ui.layout.fitScrollingStack(stack,stack.Parent);
            end
        end
        function delete(obj)
            if obj.Deleting, return; end
            obj.Deleting=true;
            for id=fieldnames(obj.Entries)', obj.forget(id{1}); end
            delete(obj.FigureListener);
        end
    end
    methods (Access=private)
        function checkID(obj,id)
            assert(ischar(id) && isvarname(id),'ce:ui:InvalidSectionID','Use a stable MATLAB identifier for the section ID.');
            assert(~isfield(obj.Entries,id),'ce:ui:DuplicateSection','Duplicate section ID: %s',id);
        end
        function saveCollapsed(obj,id,section)
            obj.Saved.(id)=section.Panel.Minimized;
            try
                ce.ui.neuroscope.saveLayoutPreference(obj.File,'collapsedSections',id,section.Panel.Minimized);
            catch exception
                warning('ce:ui:LayoutSave','Section changed, but its state could not be saved: %s',exception.message);
            end
        end
        function forget(obj,id)
            if ~isfield(obj.Entries,id), return; end
            entry=obj.Entries.(id); obj.Entries=rmfield(obj.Entries,id);
            delete(entry.CollapseListener); delete(entry.DestroyListener); delete(entry.Binding);
        end
    end
end
