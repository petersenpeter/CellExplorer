function [plan,accepted] = reviewPlan(plan)
%REVIEWPLAN Review a BrainSTEM synchronization plan field by field.
%   [plan,accepted] = ce.ui.brainstem.reviewPlan(plan)
% Each differing field shows the session value, the BrainSTEM value and a proposed
% action that can be changed: Send to BrainSTEM, Get from BrainSTEM, Merge
% (for lists both sides hold: data storages and channel tags) or Skip. Selecting a
% row, or changing its action, says what that action adds, replaces or removes.
% For long text held by both sides, such as the session notes, the selected row
% is also shown as the two texts side by side, line by line, with the lines that
% differ highlighted. With Merge chosen for it, the merged text is shown and can
% be edited before it is applied.
% Closing or canceling never accepts the plan. Apply is unavailable while a field
% to be sent still lacks something BrainSTEM requires.
accepted = false;
rows = find(~strcmp({plan.items.state},'same'));
data = ce.brainstem.summarize(plan);
choices = {'Send to BrainSTEM','Get from BrainSTEM','Merge','Skip'}; codes = {'push','pull','merge','skip'};
fig = dialog('Name','Synchronize with BrainSTEM','Tag','ceBrainstemReview', ...
    'Position',[100 100 980 680],'Resize','on','CloseRequestFcn',@cancel);
shown = 0;                                   % the selected row, for the comparison below
detailFull = [.02 .08 .96 .385]; detailBrief = [.02 .385 .96 .08];
cleanup = onCleanup(@() closeFigure(fig)); %#ok<NASGU>
summary = uicontrol(fig,'Style','edit','Min',0,'Max',2,'Enable','inactive','Units','normalized', ...
    'Position',[.02 .85 .96 .13],'HorizontalAlignment','left','Tag','ceBrainstemSummary');
table = uitable(fig,'Units','normalized','Position',[.02 .475 .96 .365],'Tag','ceBrainstemTable', ...
    'ColumnName',{'Field','Session file','BrainSTEM','Status','Action'},'ColumnWidth',{165 215 215 150 160}, ...
    'ColumnFormat',{'char','char','char','char',choices},'ColumnEditable',[false false false false true], ...
    'RowName',[],'Data',data,'CellSelectionCallback',@select,'CellEditCallback',@edit);
detail = uicontrol(fig,'Style','edit','Min',0,'Max',2,'Enable','inactive','Units','normalized', ...
    'Position',detailFull,'HorizontalAlignment','left','Tag','ceBrainstemDetail', ...
    'String','Select a row to see both values and what its action changes. Change a row''s action in the last column.');
% Long text of the selected row, side by side (shown for such rows only)
compare = uitable(fig,'Units','normalized','Position',[.02 .08 .96 .295],'Tag','ceBrainstemCompare','Visible','off', ...
    'ColumnName',{'','Session file','BrainSTEM'},'ColumnFormat',{'char','char','char'},'ColumnEditable',[false false false],'RowName',[]);
mergedLabel = uicontrol(fig,'Style','text','Units','normalized','Position',[.61 .345 .37 .03],'HorizontalAlignment','left', ...
    'String','Text after merging (you can edit it)','Visible','off','Tag','ceBrainstemMergedLabel');
mergedBox = uicontrol(fig,'Style','edit','Min',0,'Max',2,'Units','normalized','Position',[.61 .08 .37 .265],'HorizontalAlignment','left', ...
    'Visible','off','Tag','ceBrainstemMerged','Callback',@(~,~) mergedEdited);
apply = uicontrol(fig,'Style','pushbutton','String','Apply','Tag','ceBrainstemApply', ...
    'Units','normalized','Position',[.64 .013 .16 .05],'Callback',@accept);
uicontrol(fig,'Style','pushbutton','String','Cancel','Tag','ceBrainstemCancel', ...
    'Units','normalized','Position',[.82 .013 .16 .05],'Callback',@cancel);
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
        lines{end+1} = 'Apply carries out the actions on both sides. Cancel changes nothing.';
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
        shown = row; showComparison;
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
        shown = row; showComparison;
    end

    function showComparison
        % Long text of the selected row: both sides line by line, the lines that
        % differ marked and highlighted, and the merged text when Merge is chosen.
        item = plan.items(rows(shown));
        if ~longText(item)
            set([compare,mergedLabel,mergedBox],'Visible','off'); detail.Position = detailFull;
            return
        end
        merging = strcmp(item.action,'merge') && ischar(item.merged);
        width = 0.96; if merging, width = 0.58; end
        detail.Position = detailBrief;
        compare.Position = [.02 .08 width .295];
        pixels = getpixelposition(compare);
        column = max(120,floor((pixels(3)-26-24)/2));
        compare.ColumnWidth = {26 column column};
        difference = ce.brainstem.textDifference(item.local,item.remote,max(20,floor(column/6.3)));
        marks = repmat({''},size(difference.rows,1),1); marks(any(difference.differs,2)) = {char(8800)};
        cells = [marks,difference.rows];
        if verLessThan('matlab','25.1')
            % Java tables show a cell's background through HTML
            [changedRow,changedColumn] = find(difference.differs);
            for k = 1:numel(changedRow)
                cells{changedRow(k),changedColumn(k)+1} = ['<html><body bgcolor="#FFE9A8">', ...
                    escaped(difference.rows{changedRow(k),changedColumn(k)}),'&nbsp;</body></html>'];
            end
            compare.Data = cells;
        else
            % From R2025a tables take styles, and show HTML as text
            compare.Data = cells;
            try
                removeStyle(compare);
                [changedRow,changedColumn] = find(difference.differs);
                if ~isempty(changedRow)
                    addStyle(compare,uistyle('BackgroundColor',[1 0.91 0.66]),'cell',[changedRow,changedColumn+1]);
                end
            catch
                % The mark in the first column still shows which lines differ
            end
        end
        compare.Visible = 'on';
        if merging
            mergedBox.String = strsplit(item.merged,newline,'CollapseDelimiters',false);
            set([mergedLabel,mergedBox],'Visible','on');
        else
            set([mergedLabel,mergedBox],'Visible','off');
        end
    end

    function mergedEdited
        % The merged text as edited by the user is what both sides receive.
        if shown == 0 || ~strcmp(get(mergedBox,'Visible'),'on'), return; end
        item = plan.items(rows(shown));
        if ~strcmp(item.action,'merge'), return; end
        text = boxText(mergedBox.String);
        if isempty(text)
            % Nothing to merge into: the automatic merge is put back
            text = getfield(ce.brainstem.textDifference(item.local,item.remote),'merged'); %#ok<GFLD>
            mergedBox.String = strsplit(text,newline,'CollapseDelimiters',false);
            detail.String = 'The merged text cannot be empty; the merge of both texts was put back. To take one side only, choose Send or Get.';
        end
        plan.items(rows(shown)).merged = text;
    end

    function accept(~,~), mergedEdited; accepted = true; delete(fig); end
    function cancel(~,~), delete(fig); end
end

function closeFigure(fig)
if isgraphics(fig), delete(fig); end
end

function yes = longText(item)
% Text that both sides can hold and that is too long for a table cell
texts = {item.local,item.remote};
isText = cellfun(@(value) ischar(value) || isempty(value),texts);
yes = all(isText) && any(cellfun(@(value) ischar(value) && (numel(value) > 60 || any(value == newline)),texts));
end

function text = escaped(text)
text = strrep(strrep(strrep(text,'&','&amp;'),'<','&lt;'),'>','&gt;');
end

function text = boxText(value)
% Content of a multi-line edit box as one text, without the padding MATLAB adds
if ischar(value) && size(value,1) > 1, value = cellstr(value); end
if ischar(value), value = strsplit(reshape(value,1,[]),newline,'CollapseDelimiters',false); end
lines = regexprep(cellfun(@char,reshape(value,1,[]),'UniformOutput',false),'[ \t\r]+$','');
last = find(~cellfun(@isempty,lines),1,'last');
if isempty(last), text = ''; else, text = strjoin(lines(1:last),newline); end
end
