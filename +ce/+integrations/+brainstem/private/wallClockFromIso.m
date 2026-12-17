function text = wallClockFromIso(iso,timeZone)
%WALLCLOCKFROMISO ISO 8601 instant as wall-clock text in timeZone; '' when absent.
text = '';
if isstring(iso) && isscalar(iso), iso = char(iso); end
if ~ischar(iso) || isempty(iso), return; end
iso = regexprep(strtrim(iso),'(\d{2}:\d{2}:\d{2})\.\d+','$1');
if isempty(regexp(iso,'(Z|[+-]\d{2}:?\d{2})$','once')), iso = [iso,'Z']; end
try
    moment = datetime(iso,'InputFormat','yyyy-MM-dd''T''HH:mm:ssXXX','TimeZone','UTC');
catch
    error('ce:integrations:brainstem:InvalidDateTime','BrainSTEM returned a date-time that could not be read: %s',iso);
end
moment.TimeZone = timeZone; moment.Format = 'yyyy-MM-dd HH:mm:ss';
text = char(moment);
end
