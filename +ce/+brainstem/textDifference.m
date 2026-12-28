function difference = textDifference(localText,remoteText,width)
%TEXTDIFFERENCE Two texts side by side, line by line, and their merge.
%
%   difference = ce.brainstem.textDifference(localText,remoteText)
%   difference = ce.brainstem.textDifference(localText,remoteText,width)
%
% For text that both the session file and BrainSTEM hold, such as session notes.
% Pure: no files, network or UI.
%
%   difference.rows      n-by-2 cell of text: the session file's lines in column 1,
%                        BrainSTEM's in column 2. Lines both have share a row. Lines
%                        one side lacks, or holds differently, face an empty cell or
%                        the other side's version. Lines longer than width (default
%                        Inf: no wrapping) continue on the next row.
%   difference.differs   n-by-2 logical: true where a cell holds text the other side
%                        does not have in that place
%   difference.merged    one text with every line of both: lines both have once, and
%                        where they differ the session file's lines followed by
%                        BrainSTEM's. Nothing is left out.
%   difference.same      true when the two texts have the same lines
%
% Lines are compared without their trailing spaces.
if nargin < 3, width = Inf; end
mine = textLines(localText); theirs = textLines(remoteText);
n = numel(mine); m = numel(theirs);
% Longest common subsequence of lines
common = zeros(n+1,m+1);
for i = n:-1:1
    for j = m:-1:1
        if strcmp(mine{i},theirs{j}), common(i,j) = common(i+1,j+1)+1;
        else, common(i,j) = max(common(i+1,j),common(i,j+1));
        end
    end
end
rows = cell(0,2); differs = false(0,2); merged = {};
i = 1; j = 1;
while i <= n || j <= m
    if i <= n && j <= m && strcmp(mine{i},theirs{j})
        add(mine(i),theirs(j),false);
        merged{end+1} = mine{i}; %#ok<AGROW>
        i = i+1; j = j+1;
    else
        % A stretch that differs: the session file's lines up to the next common line,
        % then BrainSTEM's, shown side by side.
        left = {}; right = {};
        while i <= n && (j > m || common(i+1,j) >= common(i,j+1)) && ~(j <= m && strcmp(mine{i},theirs{j}))
            left{end+1} = mine{i}; i = i+1; %#ok<AGROW>
        end
        while j <= m && (i > n || ~strcmp(mine{i},theirs{j})) && (i > n || common(i,j+1) >= common(i+1,j))
            right{end+1} = theirs{j}; j = j+1; %#ok<AGROW>
        end
        add(left,right,true);
        merged = [merged,left,right]; %#ok<AGROW>
    end
end
difference = struct('rows',{rows},'differs',differs,'merged',strjoin(merged,newline), ...
    'same',isequal(mine,theirs));

    function add(left,right,different)
        count = max(numel(left),numel(right));
        for k = 1:count
            a = ''; b = '';
            if k <= numel(left), a = left{k}; end
            if k <= numel(right), b = right{k}; end
            partsA = wrapLine(a,width); partsB = wrapLine(b,width);
            for part = 1:max(numel(partsA),numel(partsB))
                cellA = ''; cellB = '';
                if part <= numel(partsA), cellA = partsA{part}; end
                if part <= numel(partsB), cellB = partsB{part}; end
                rows(end+1,:) = {cellA,cellB}; %#ok<AGROW>
                differs(end+1,:) = different & [~isempty(a),~isempty(b)]; %#ok<AGROW>
            end
        end
    end
end

function lines = textLines(text)
% The lines of a text without trailing spaces and without empty lines at the end.
lines = cell(1,0);
if isstring(text), text = strjoin(cellstr(text),newline); end
if iscell(text), text = strjoin(reshape(text,1,[]),newline); end
if ischar(text) && size(text,1) > 1, text = strjoin(reshape(cellstr(text),1,[]),newline); end
if ~ischar(text) || isempty(text), return; end
lines = regexprep(strsplit(reshape(text,1,[]),newline,'CollapseDelimiters',false),'[ \t\r]+$','');
last = find(~cellfun(@isempty,lines),1,'last');
lines = lines(1:last);
end

function parts = wrapLine(line,width)
% A line as pieces of at most width characters, broken at spaces where possible.
parts = {line};
if isinf(width) || numel(line) <= width, return; end
parts = {};
while numel(line) > width
    cut = find(line(1:width+1) == ' ',1,'last');
    if isempty(cut) || cut < width/2, cut = width; end
    parts{end+1} = strtrim(line(1:cut)); %#ok<AGROW>
    line = strtrim(line(cut+1:end));
end
if ~isempty(line), parts{end+1} = line; end
end
