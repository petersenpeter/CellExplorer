function [plan,accepted] = reviewPlan(plan)
%REVIEWPLAN Review a BrainSTEM synchronization plan field by field.
%   [plan,accepted] = ce.ui.brainstem.reviewPlan(plan)
% Each differing field shows the session value, the BrainSTEM value and a proposed
% action that can be changed: Send to BrainSTEM, Get from BrainSTEM, Merge
% (for lists both sides hold: data storages and channel tags) or Skip. Selecting a
% row, or changing its action, says what that action adds, replaces or removes.
% Closing or canceling never accepts the plan. Apply is unavailable while a field
% to be sent still lacks something BrainSTEM requires.
accepted = false;
rows = find(~strcmp({plan.items.state},'same'));
data = ce.brainstem.summarize(plan);
choices = {'Send to BrainSTEM','Get from BrainSTEM','Merge','Skip'}; codes = {'push','pull','merge','skip'};
fig = dialog('Name','Synchronize with BrainSTEM','Tag','ceBrainstemReview', ...
    'Position',[100 100 980 580],'Resize','on','CloseRequestFcn',@cancel);
cleanup = onCleanup(@() closeFigure(fig)); %#ok<NASGU>
summary = uicontrol(fig,'Style','edit','Min',0,'Max',2,'Enable','inactive','Units','normalized', ...
    'Position',[.02 .80 .96 .18],'HorizontalAlignment','left','Tag','ceBrainstemSummary');
table = uitable(fig,'Units','normalized','Position',[.02 .31 .96 .48],'Tag','ceBrainstemTable', ...
    'ColumnName',{'Field','Session file','BrainSTEM','Status','Action'},'ColumnWidth',{165 215 215 150 160}, ...
    'ColumnFormat',{'char','char','char','char',choices},'ColumnEditable',[false false false false true], ...
    'RowName',[],'Data',data,'CellSelectionCallback',@select,'CellEditCallback',@edit);
detail = uicontrol(fig,'Style','edit','Min',0,'Max',2,'Enable','inactive','Units','normalized', ...
    'Position',[.02 .09 .96 .21],'HorizontalAlignment','left','Tag','ceBrainstemDetail', ...
    'String','Select a row to see both values and what its action changes. Change a row''s action in the last column.');
apply = uicontrol(fig,'Style','pushbutton','String','Apply','Tag','ceBrainstemApply', ...
    'Units','normalized','Position',[.64 .015 .16 .055],'Callback',@accept);
uicontrol(fig,'Style','pushbutton','String','Cancel','Tag','ceBrainstemCancel', ...
    'Units','normalized','Position',[.82 .015 .16 .055],'Callback',@cancel);
refresh; movegui(fig,'center'); uiwait(fig);

    function refresh
        [missing,creates] = ce.brainstem.requirements(plan);
        actions = {plan.items.action};
        lines = {sprintf('Session "%s" and %s',plan.local.session.name,plan.url)};
        if isempty(plan.remote.session), lines{end+1} = 'This session is not in BrainSTEM yet.';
        elseif isempty(plan.link.session), lines{end+1} = 'Found in BrainSTEM by its name. Apply stores the link in the session.';
        end
        if isempty(rows), lines{end+1} = 'The compared fields are in sync.'; end
        if ~isempty(creates), lines{end+1} = ['Will create in BrainSTEM: ',strjoin(creates,'; ')]; end
        for index = 1:numel(missing), lines{end+1} = ['Needed before sending: ',missing(index).message]; end %#ok<AGROW>
        for index = 1:numel(plan.notes), lines{end+1} = ['Note: ',plan.notes{index}]; end %#ok<AGROW>
        lines{end+1} = ['No record is deleted on either side. Sending or getting a list can replace the other side''s list; ', ...
            'merging keeps both. Select a row to see what its action changes.'];
        lines{end+1} = 'Apply changes the draft; saving the session file is a separate step.';
        summary.String = lines;
        newLink = ~isempty(plan.remote.session) && isempty(plan.link.session);
        ready = isempty(missing) && (any(ismember(actions,{'push','pull','merge'})) || newLink);
        if ready, apply.Enable = 'on'; else, apply.Enable = 'off'; end
    end

    function edit(~,event)
        row = event.Indices(1); item = plan.items(rows(row));
        code = codes{strcmp(choices,event.NewData)}; reason = '';
        if strcmp(code,'merge') && isempty(item.merged)
            code = 'skip'; reason = ['This field cannot be merged. Merging is for lists that both sides hold and that differ: ', ...
                'data storages and channel tags. Choose which side to take, or skip.'];
        elseif strcmp(code,'pull') && isempty(item.remote)
            code = 'skip'; reason = 'BrainSTEM has no value for this field, so there is nothing to get.';
        elseif strcmp(code,'push') && isempty(item.local)
            code = 'skip'; reason = 'The session has no value for this field, so there is nothing to send.';
        elseif strcmp(code,'pull') && strcmp(item.owner,'local')
            code = 'skip'; reason = 'The session file holds this value. It is sent to BrainSTEM, never replaced from it.';
        elseif ~isempty(item.forbidden) && strcmp(code,item.forbidden)
            code = 'skip'; reason = item.rule;
        elseif strcmp(code,'push') && strcmp(item.state,'remoteDeleted')
            code = 'skip'; reason = 'This epoch was removed in BrainSTEM and is not created again from here.';
        end
        % Why the choice was not taken, else what the chosen action does to a list
        if isempty(reason) && isfield(item.effects,code), reason = item.effects.(code); end
        if ~isempty(reason), detail.String = reason; end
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
        if isfield(item.effects,item.action) && ~isempty(item.effects.(item.action)), lines{end+1} = item.effects.(item.action); end
        if ~isempty(item.merged) && ~strcmp(item.action,'merge'), lines{end+1} = ['This field can be merged. ',item.effects.merge]; end
        detail.String = lines;
    end

    function accept(~,~), accepted = true; delete(fig); end
    function cancel(~,~), delete(fig); end
end

function closeFigure(fig)
if isgraphics(fig), delete(fig); end
end
