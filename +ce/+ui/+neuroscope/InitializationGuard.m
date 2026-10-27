classdef InitializationGuard < handle
    %INITIALIZATIONGUARD Release a failed candidate without closing another viewer.
    properties
        Figure = []
    end
    properties (Access=private)
        Readers
        Armed = true
    end
    methods
        function obj=InitializationGuard(readers), obj.Readers=readers; end
        function release(obj), obj.Armed=false; end
        function abort(obj)
            if ~obj.Armed, return; end
            obj.Armed=false; obj.Readers.close();
            if isgraphics(obj.Figure)
                ce.ui.neuroscope.SummaryJob.cancelOwner(obj.Figure);
                delete(obj.Figure);
            end
        end
    end
end
