classdef PopulationViewCache < handle
    %POPULATIONVIEWCACHE Retain rendered 2-D backgrounds, not scientific results.
    % Call capture only after a successful complete render. Keys contain exact
    % display inputs; missing/replaced children force the ordinary renderer.
    properties (SetAccess=private)
        Hits = 0
        Builds = 0
    end
    properties (Access=private)
        Key = []
        Axes = gobjects(0)
        Children = {}
        Limits = {}
    end
    methods
        function hit=restore(obj,key,axesHandles)
            hit=false;
            if isempty(obj.Key) || ~isequaln(key,obj.Key) || ~isequal(axesHandles,obj.Axes) || ~all(isgraphics(obj.Axes)), return; end
            for k=1:numel(obj.Axes)
                children=obj.Children{k};
                if ~all(isgraphics(children)) || ~all(ismember(children,obj.Axes(k).Children)), return; end
            end
            for k=1:numel(obj.Axes)
                % Hover labels, polygon previews and temporary click marks must
                % not survive navigation just because the background is reused.
                delete(setdiff(obj.Axes(k).Children,obj.Children{k}));
                bounds=obj.Limits{k};
                set(obj.Axes(k),'XLim',bounds(1,:),'YLim',bounds(2,:),'ZLim',bounds(3,:));
            end
            obj.Hits=obj.Hits+1; hit=true;
        end
        function capture(obj,key,axesHandles)
            obj.Key=key; obj.Axes=axesHandles; obj.Children=cell(size(axesHandles)); obj.Limits=cell(size(axesHandles));
            for k=1:numel(axesHandles)
                ax=axesHandles(k); obj.Children{k}=ax.Children;
                obj.Limits{k}=[ax.XLim;ax.YLim;ax.ZLim];
            end
            obj.Builds=obj.Builds+1;
        end
        function invalidate(obj)
            obj.Key=[]; obj.Axes=gobjects(0); obj.Children={}; obj.Limits={};
        end
    end
end
