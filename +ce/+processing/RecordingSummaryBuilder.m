classdef RecordingSummaryBuilder < handle
    %RECORDINGSUMMARYBUILDER Incremental exact RMS/peak statistics, bounded reads.
    % No GUI or timer ownership. Caller schedules step and may cancel anytime.
    properties (SetAccess=private)
        Identity
        Progress = 0
        Done = false
        Cancelled = false
        Result = []
        FramesRead = 0
        MaxReadValues = 0
    end
    properties (Access=private)
        Fid = -1
        Frames
        Edges
        Count
        Squares
        Peak
        Invalid
    end
    methods
        function obj=RecordingSummaryBuilder(identity)
            obj.Identity=identity; obj.checkSource();
            obj.Frames=identity.bytes/(identity.channels*ce.io.binaryPrecision(identity.precision));
            obj.Edges=floor(linspace(0,obj.Frames,min(identity.bins,obj.Frames)+1));
            n=numel(obj.Edges)-1;
            obj.Count=zeros(1,n); obj.Squares=zeros(1,n); obj.Peak=zeros(1,n); obj.Invalid=zeros(1,n);
            obj.Fid=fopen(identity.file,'r');
            assert(obj.Fid>=0,'ce:overview:OpenFailed','Could not open summary source.');
        end
        function step(obj)
            if obj.Done || obj.Cancelled, return; end
            try
                obj.checkSource(); channels=obj.Identity.channels;
                count=min(obj.Frames-obj.FramesRead,max(1,floor(2^20/channels)));
                [values,actual]=fread(obj.Fid,[channels count],['*',obj.Identity.precision]);
                assert(actual==count*channels,'ce:overview:ShortRead','Summary source changed or ended during reading.');
                values=double(values)*obj.Identity.gain;
                obj.MaxReadValues=max(obj.MaxReadValues,actual);
                first=obj.FramesRead; last=first+count;
                bins=find(obj.Edges(1:end-1)<last & obj.Edges(2:end)>first);
                for bin=bins
                    a=max(first,obj.Edges(bin)); b=min(last,obj.Edges(bin+1));
                    part=values(:,a-first+1:b-first); finite=isfinite(part);
                    obj.Invalid(bin)=obj.Invalid(bin)+sum(~finite(:)); part=part(finite);
                    obj.Count(bin)=obj.Count(bin)+numel(part);
                    obj.Squares(bin)=obj.Squares(bin)+sum(part.^2);
                    if ~isempty(part), obj.Peak(bin)=max(obj.Peak(bin),max(abs(part))); end
                end
                obj.FramesRead=last; obj.Progress=last/obj.Frames;
                if last==obj.Frames
                    obj.checkSource(); obj.close();
                    assert(all(isfinite(obj.Squares)) && all(isfinite(obj.Peak)), ...
                        'ce:overview:Overflow','Signal values exceed the summary numeric range.');
                    obj.Result=obj.finish(); obj.Done=true;
                end
            catch exception
                obj.cancel(); rethrow(exception);
            end
        end
        function cancel(obj)
            obj.Cancelled=true; obj.close();
        end
        function delete(obj), obj.close(); end
    end
    methods (Access=private)
        function close(obj)
            if obj.Fid>=0, fclose(obj.Fid); obj.Fid=-1; end
        end
        function checkSource(obj)
            id=obj.Identity;
            current=ce.io.recordingSummaryIdentity(id.file,id.channels,id.precision,id.sr,id.gain);
            assert(isequal(current,id),'ce:overview:SourceChanged','Recording changed; rebuild its summary.');
        end
        function result=finish(obj)
            edges=obj.Edges/obj.Identity.sr;
            counts=obj.Count; squares=obj.Squares; peaks=obj.Peak; invalid=obj.Invalid;
            levels={};
            while true
                rms=sqrt(squares./counts); rms(counts==0)=NaN;
                displayPeak=peaks; displayPeak(counts==0)=NaN;
                levels{end+1}=struct('edges',edges,'rms',rms,'peak',displayPeak, ...
                    'count',counts,'invalid',invalid); %#ok<AGROW>
                n=numel(counts); if n<=128, break; end
                left=1:2:n; right=2:2:n;
                nextCount=counts(left); nextSquares=squares(left); nextPeak=peaks(left); nextInvalid=invalid(left);
                nextCount(1:numel(right))=nextCount(1:numel(right))+counts(right);
                nextSquares(1:numel(right))=nextSquares(1:numel(right))+squares(right);
                nextPeak(1:numel(right))=max(nextPeak(1:numel(right)),peaks(right));
                nextInvalid(1:numel(right))=nextInvalid(1:numel(right))+invalid(right);
                edges=edges([left n+1]); counts=nextCount; squares=nextSquares; peaks=nextPeak; invalid=nextInvalid;
            end
            result=struct('identity',obj.Identity,'levels',{levels},'invalidCount',sum(obj.Invalid));
        end
    end
end
