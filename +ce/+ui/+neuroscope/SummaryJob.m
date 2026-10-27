classdef SummaryJob < handle
    %SUMMARYJOB Schedule bounded summary work between normal UI callbacks.
    properties (SetAccess=private)
        Builder
    end
    properties (Access=private)
        Timer
        OwnerListener
        Owner
        Changed
        Completed
        Failed
        Deleting = false
    end
    methods
        function obj=SummaryJob(owner,identity,changed,completed,failed)
            obj.Builder=ce.processing.RecordingSummaryBuilder(identity);
            obj.Changed=changed; obj.Completed=completed; obj.Failed=failed;
            obj.Timer=timer('Name','CellExplorer recording summary','ExecutionMode','fixedSpacing', ...
                'Period',.03,'BusyMode','drop','TimerFcn',@(~,~) obj.step());
            obj.OwnerListener=addlistener(owner,'ObjectBeingDestroyed',@(~,~) delete(obj));
            obj.Owner=owner; setappdata(owner,'ceRecordingSummaryJob',obj);
        end
        function start(obj), start(obj.Timer); end
        function step(obj)
            if obj.Deleting, return; end
            try
                % Amortize timer overhead while returning to the UI regularly.
                started=tic;
                while ~obj.Builder.Done && toc(started)<.025
                    obj.Builder.step();
                end
                if obj.Builder.Done
                    stop(obj.Timer); obj.Completed(obj.Builder.Result);
                else
                    obj.Changed(obj.Builder.Progress);
                end
            catch exception
                if isvalid(obj) && ~obj.Deleting, stop(obj.Timer); obj.Failed(exception); end
            end
        end
        function delete(obj)
            if obj.Deleting, return; end
            obj.Deleting=true;
            if isgraphics(obj.Owner) && isappdata(obj.Owner,'ceRecordingSummaryJob') && ...
                    isequal(getappdata(obj.Owner,'ceRecordingSummaryJob'),obj)
                rmappdata(obj.Owner,'ceRecordingSummaryJob');
            end
            if ~isempty(obj.Timer) && isvalid(obj.Timer), stop(obj.Timer); delete(obj.Timer); end
            if ~isempty(obj.Builder) && isvalid(obj.Builder), delete(obj.Builder); end
            delete(obj.OwnerListener);
        end
    end
    methods (Static)
        function cancelOwner(owner)
            if isgraphics(owner) && isappdata(owner,'ceRecordingSummaryJob')
                job=getappdata(owner,'ceRecordingSummaryJob');
                if isvalid(job), delete(job); end
            end
        end
    end
end
