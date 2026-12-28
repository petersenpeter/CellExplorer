function seconds = instantOf(iso)
%INSTANTOF ISO 8601 instant as seconds since 1970 UTC, fraction included; NaN when absent or unreadable.
% BrainSTEM writes its time stamps with or without a fraction of a second, so they
% are compared as numbers, never as text.
seconds = NaN;
if isstring(iso) && isscalar(iso), iso = char(iso); end
if ~ischar(iso) || isempty(iso), return; end
parts = regexp(strtrim(iso),'^(\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d)(\.\d+)?(Z|[+-]\d\d:\d\d)?$','tokens','once');
if isempty(parts), return; end
zone = parts{3}; if isempty(zone), zone = 'Z'; end
try
    moment = datetime([parts{1},zone],'InputFormat','yyyy-MM-dd''T''HH:mm:ssXXX','TimeZone','UTC');
catch
    return
end
seconds = posixtime(moment);
if ~isempty(parts{2}), seconds = seconds + str2double(parts{2}); end
end
