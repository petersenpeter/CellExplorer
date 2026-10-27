function value=analysisTagValue(text,type)
%ANALYSISTAGVALUE Explicit text/numeric interpretation, including empty values.
if strcmp(type,'Numeric')
    value=ce.data.parseNumericText(text,'Analysis tag',true);
elseif strcmp(type,'Text')
    if isstring(text) && isscalar(text), text=char(text); end
    assert(ischar(text) && (isempty(text) || isrow(text)),'ce:data:AnalysisTagText','Enter one text value.');
    value=text;
else
    error('ce:data:AnalysisTagType','Select Text or Numeric.');
end
end
