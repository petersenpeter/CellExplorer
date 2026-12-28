function text = multilineText(value)
%MULTILINETEXT Content of a multi-line edit box as one row of text with line breaks.
%
%   text = multilineText(value)
%
% MATLAB returns the content of a multi-line edit box as a character grid, in which
% every line is padded with spaces to the length of the longest line (or as a cell
% array of lines). Stored like that, the padding becomes part of the text: it is
% shown again as trailing spaces, and text typed at the end of a line lands after
% them. This returns the lines joined by line breaks, without trailing spaces and
% without empty lines at the end. Text that is one row already, with or without
% line breaks, is cleaned the same way, so notes saved with padding are repaired.
%
% To show the text in a multi-line edit box, give it its lines:
%   control.String = strsplit(multilineText(text),newline,'CollapseDelimiters',false);
%
% Part of CellExplorer
if iscell(value), lines = reshape(value,1,[]);
elseif isstring(value), lines = reshape(cellstr(value),1,[]);
elseif ischar(value) && size(value,1) > 1, lines = reshape(cellstr(value),1,[]);   % one row per line
elseif ischar(value), lines = strsplit(reshape(value,1,[]),newline,'CollapseDelimiters',false);
else, text = ''; return
end
for index = 1:numel(lines)
    line = lines{index};
    if isstring(line) && isscalar(line), line = char(line); end
    if ~ischar(line), line = ''; end
    lines{index} = regexprep(reshape(line,1,[]),'[ \t\r]+$','');
end
last = find(~cellfun(@isempty,lines),1,'last');
if isempty(last), text = ''; else, text = strjoin(lines(1:last),newline); end
end
