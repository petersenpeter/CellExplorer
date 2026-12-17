function [plan,accepted] = reviewPlan(plan)
%REVIEWPLAN Review a BrainSTEM synchronization plan field by field.
%   [plan,accepted] = ce.ui.brainstem.reviewPlan(plan)
% Each differing field shows the session value, the BrainSTEM value and a proposed
% action that can be changed. Closing or canceling never accepts the plan. Apply is
% unavailable while a field to be sent still lacks something BrainSTEM requires.
accepted = false;
rows = find(~strcmp({plan.items.state},'same'));
data = ce.integrations.brainstem.summarize(plan);
choices = {'Send to BrainSTEM','Copy to session','Skip'}; codes = {'push','pull','skip'};
fig = dialog('Name','Synchronize with BrainSTEM','Tag','ceBrainstemReview', ...
    'Position',[100 100 980 580],'Resize','on','CloseRequestFcn',@cancel);
cleanup = onCleanup(@() closeFigure(fig)); %#ok<NASGU>
summary = uicontrol(fig,'Style','edit','Min',0,'Max',2,'Enable','inactive','Units','normalized', ...
    'Position',[.02 .76 .96 .22],'HorizontalAlignment','left','Tag','ceBrainstemSummary');
table = uitable(fig,'Units','normalized','Position',[.02 .22 .96 .53],'Tag','ceBrainstemTable', ...
    'ColumnName',{'Field','Session file','BrainSTEM','Status','Action'},'ColumnWidth',{190 250 250 150 120}, ...
    'ColumnFormat',{'char','char','char','char',choices},'ColumnEditable',[false false false false true], ...
    'RowName',[],'Data',data,'CellSelectionCallback',@select,'CellEditCallback',@edit);
detail = uicontrol(fig,'Style','edit','Min',0,'Max',2,'Enable','inactive','Units','normalized', ...
    'Position',[.02 .09 .96 .12],'HorizontalAlignment','left','Tag','ceBrainstemDetail', ...
    'String','Select a row to see both values. Change a row''s action in the last column.');
apply = uicontrol(fig,'Style','pushbutton','String','Apply','Tag','ceBrainstemApply', ...
    'Units','normalized','Position',[.64 .015 .16 .055],'Callback',@accept);
uicontrol(fig,'Style','pushbutton','String','Cancel','Tag','ceBrainstemCancel', ...
    'Units','normalized','Position',[.82 .015 .16 .055],'Callback',@cancel);
refresh; movegui(fig,'center'); uiwait(fig);

    function refresh
        [missing,creates] = ce.integrations.brainstem.requirements(plan);
        actions = {plan.items.action};
        lines = {sprintf('Session "%s" and %s',plan.local.session.name,plan.url)};
        if isempty(plan.remote.session), lines{end+1} = 'This session is not in BrainSTEM yet.';
        elseif isempty(plan.link.session), lines{end+1} = 'Found in BrainSTEM by its name. Apply stores the link in the session.';
        end
        if isempty(rows), lines{end+1} = 'The compared fields are in sync.'; end
        if ~isempty(creates), lines{end+1} = ['Will create in BrainSTEM: ',strjoin(creates,'; ')]; end
        for index = 1:numel(missing), lines{end+1} = ['Needed before sending: ',missing(index).message]; end %#ok<AGROW>
        for index = 1:numel(plan.notes), lines{end+1} = ['Note: ',plan.notes{index}]; end %#ok<AGROW>
        lines{end+1} = 'Nothing is deleted on either side. Apply changes the draft; saving the session file is a separate step.';
        summary.String = lines;
        newLink = ~isempty(plan.remote.session) && isempty(plan.link.session);
        ready = isempty(missing) && (any(ismember(actions,{'push','pull'})) || newLink);
        if ready, apply.Enable = 'on'; else, apply.Enable = 'off'; end
    end

    function edit(~,event)
        row = event.Indices(1); item = plan.items(rows(row));
        code = codes{strcmp(choices,event.NewData)};
        if strcmp(code,'pull') && isempty(item.remote)
            code = 'skip'; detail.String = 'BrainSTEM has no value for this field, so there is nothing to copy.';
        elseif strcmp(code,'push') && isempty(item.local)
            code = 'skip'; detail.String = 'The session has no value for this field, so there is nothing to send.';
        elseif ~isempty(item.forbidden) && strcmp(code,item.forbidden)
            code = 'skip'; detail.String = item.rule;
        elseif strcmp(code,'push') && strcmp(item.state,'remoteDeleted')
            code = 'skip'; detail.String = 'This epoch was removed in BrainSTEM and is not created again from here.';
        end
        plan.items(rows(row)).action = code;
        table.Data{row,5} = choices{strcmp(codes,code)};
        refresh;
    end

    function select(~,event)
        if isempty(event.Indices), return; end
        row = event.Indices(1,1); item = plan.items(rows(row));
        lines = {sprintf('%s: %s',table.Data{row,1},table.Data{row,4}), ...
            ['Session file: ',table.Data{row,2}],['BrainSTEM: ',table.Data{row,3}]};
        if ~isempty(item.note), lines{end+1} = item.note; end
        detail.String = lines;
    end

    function accept(~,~), accepted = true; delete(fig); end
    function cancel(~,~), delete(fig); end
end

function closeFigure(fig)
if isgraphics(fig), delete(fig); end
end
