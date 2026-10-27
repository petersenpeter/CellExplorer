function indices=parseIndexList(text,count)
%PARSEINDEXLIST Literal one-based indices; never evaluate UI text as code.
indices=ce.data.parseNumericText(text,'Cell indices',true);
if ~isempty(indices) && (~isvector(indices) || any(indices(:)<1 | indices(:)>count | indices(:)~=fix(indices(:))))
    error('ce:data:InvalidIndices','Cell indices must be integers between 1 and %d.',count);
end
indices=unique(reshape(indices,1,[]),'stable');
end
