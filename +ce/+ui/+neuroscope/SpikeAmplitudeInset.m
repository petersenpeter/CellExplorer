classdef SpikeAmplitudeInset < ce.ui.neuroscope.InsetView
    %SPIKEAMPLITUDEINSET Histogram in amplitude/count coordinates.
    properties (SetAccess=private)
        Curve
        RangeLabel
    end
    methods
        function obj=SpikeAmplitudeInset(owner,traceAxes)
            obj@ce.ui.neuroscope.InsetView(owner,traceAxes,'ceSpikeAmplitudeInset');
            obj.Curve=line(obj.Axes,NaN,NaN,'Marker','.','LineStyle','-','LineWidth',1.5,'HitTest','off');
            obj.RangeLabel=text(obj.Panel,.97,.04,'','Color','w','HorizontalAlignment','right', ...
                'VerticalAlignment','bottom','HitTest','off','FontSize',9);
            obj.hide();
        end
        function refresh(obj,counts,centers,color,relativeSize,units)
            obj.setRelativeSize(relativeSize(1),relativeSize(2));
            set(obj.Curve,'XData',centers,'YData',counts,'Color',color);
            upperX=max(centers); upperY=max(counts);
            if isempty(upperX) || ~isfinite(upperX) || upperX<=0, upperX=1; end
            if isempty(upperY) || ~isfinite(upperY) || upperY<=0, upperY=1; end
            xlim(obj.Axes,[0 upperX]); ylim(obj.Axes,[0 upperY]);
            title(obj.Axes,'Spike amplitude distribution','Color','w','FontWeight','normal');
            obj.RangeLabel.String=sprintf('0 - %.3g %s',upperX,units);
            obj.Status.String='';
            if isempty(counts), obj.Status.String='No complete waveforms'; obj.RangeLabel.String=''; end
            obj.setVisible('on'); obj.resize();
        end
    end
end
