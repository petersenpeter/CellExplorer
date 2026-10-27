classdef SpikeMatrixInset < ce.ui.neuroscope.InsetView
    %SPIKEMATRIXINSET Unit-count image isolated from trace limits/colormap.
    properties (SetAccess=private)
        Image
    end
    methods
        function obj=SpikeMatrixInset(owner,traceAxes)
            obj@ce.ui.neuroscope.InsetView(owner,traceAxes,'ceSpikeMatrixInset');
            obj.Image=image(obj.Axes,'CData',0,'CDataMapping','scaled','HitTest','off');
            obj.Axes.YDir='normal'; colormap(obj.Axes,ce.ui.neuroscope.activityPalette(2));
            obj.Colorbar=colorbar(obj.Axes); obj.Colorbar.Color='w'; obj.Colorbar.Box='off';
            obj.Colorbar.FontSize=8; obj.hide();
        end
        function refresh(obj,counts,unitIndices,relativeSize)
            obj.setRelativeSize(relativeSize(1),relativeSize(2));
            [rows,columns]=size(counts);
            set(obj.Image,'CData',counts,'XData',[1 columns],'YData',[1 rows], ...
                'AlphaData',double(counts>0),'UserData',unitIndices);
            xlim(obj.Axes,[.5 columns+.5]); ylim(obj.Axes,[.5 rows+.5]);
            caxis(obj.Axes,[0 max(1,max(counts(:)))]);
            title(obj.Axes,'Spike count by unit','Color','w','FontWeight','normal');
            obj.Status.String='';
            if ~any(counts(:)), obj.Status.String='No spikes in this window'; end
            obj.setVisible('on'); obj.resize();
        end
    end
end
