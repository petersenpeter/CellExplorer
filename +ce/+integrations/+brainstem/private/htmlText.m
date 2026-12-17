function text = htmlText(html)
%HTMLTEXT Plain text of a BrainSTEM rich-text field, for comparison and local notes.
text = '';
if isstring(html) && isscalar(html), html = char(html); end
if ~ischar(html) || isempty(html), return; end
text = regexprep(reshape(html,1,[]),'<\s*br\s*/?>|</\s*(p|div|li|h[1-6]|tr)\s*>',newline,'ignorecase');
text = regexprep(text,'<[^>]*>','');
entities = {'&nbsp;',' ';'&lt;','<';'&gt;','>';'&quot;','"';'&#39;','''';'&#x27;','''';'&amp;','&'};
for k = 1:size(entities,1), text = strrep(text,entities{k,1},entities{k,2}); end
text = regexprep(text,'[ \t\r]+\n',newline);
text = regexprep(text,'\n{3,}',[newline,newline]);
text = strtrim(text);
end
