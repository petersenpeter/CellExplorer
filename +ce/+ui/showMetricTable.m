function showMetricTable(cell_metrics,UIDs)
    % Generates a table with the full list of metrics (rows=cells, columns=metrics). Function is part of CellExplorer (https://cellexplorer.org/)

    UI.lists.metrics = fieldnames(cell_metrics);

    [indx,tf] = listdlg('ListString',UI.lists.metrics,'Name','Metrics table','PromptString','Select metrics to show in table','ListSize',[300,400]);
    UI.lists.metrics = UI.lists.metrics(indx);


    if nargin < 2, UIDs = 1:cell_metrics.general.cellCount; end
    [tableData,columnname] = ce.data.buildMetricsTable(cell_metrics,UI.lists.metrics,UIDs);
    if ~isempty(tableData)
        fig = uifigure('Name','Cell metrics','pos',[0,0,min([1200,numel(UI.lists.metrics)*150]),min([800,numel(UIDs)*25+50])],'visible','off');
        uitable(fig,'Data', tableData,'Units','normalized','Position',[0 0 1 1],'columnname',columnname,'RowName',[],'ColumnEditable',false,'ColumnSortable',true);
        movegui(fig,'center'), set(fig,'visible','on')
    end
