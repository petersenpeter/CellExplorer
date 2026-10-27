classdef SpikePcaInset < ce.ui.neuroscope.InsetView
    %SPIKEPCAINSET Persistent layers for the two independent legacy PCA fits.
    properties (SetAccess=private)
        Points
        Coefficients = {[],[]}
    end
    methods
        function obj=SpikePcaInset(owner,traceAxes)
            obj@ce.ui.neuroscope.InsetView(owner,traceAxes,'ceSpikePcaInset');
            obj.Points=gobjects(1,2);
            for k=1:2
                obj.Points(k)=line(obj.Axes,NaN,NaN,'Marker','o','MarkerSize',4, ...
                    'LineStyle','none','HitTest','off');
            end
            xlim(obj.Axes,[0 1]); ylim(obj.Axes,[0 1]); obj.hide();
        end
        function refresh(obj,coefficients,colors,relativeSize)
            obj.Coefficients=coefficients; obj.setRelativeSize(relativeSize(1),relativeSize(2));
            present=false(1,2);
            for k=1:2
                values=coefficients{k}; xy=nan(1,2);
                if ~isempty(values)
                    values=values(all(isfinite(values),2),:);
                    if ~isempty(values)
                        % Each source has its own PCA basis. Preserve legacy
                        % per-source normalization rather than imply a joint fit.
                        low=min(values,[],1); span=max(values,[],1)-low;
                        xy=(values-low)./max(span,eps);
                        xy(:,span==0)=.5; present(k)=true;
                    end
                end
                set(obj.Points(k),'XData',xy(:,1),'YData',xy(:,2),'Color',colors(k,:), ...
                    'MarkerFaceColor',colors(k,:),'MarkerEdgeColor',colors(k,:));
            end
            labels={'Sorted','Detected'};
            heading='Waveform PCA';
            if any(present), heading=[heading,' | ',strjoin(labels(present),' + ')]; end
            if all(present), heading=[heading,' (independent fits)']; end
            title(obj.Axes,heading,'Color','w','FontWeight','normal','Interpreter','none');
            obj.Status.String='';
            if ~any(present), obj.Status.String='At least two complete waveforms required'; end
            obj.setVisible('on'); obj.resize();
        end
    end
end
