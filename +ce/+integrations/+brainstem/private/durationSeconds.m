function seconds = durationSeconds(value)
%DURATIONSECONDS BrainSTEM duration ([D ]HH:MM:SS[.ffffff]) as seconds; [] when absent.
seconds = [];
if isempty(value), return; end
if isnumeric(value) && isscalar(value) && isfinite(value), seconds = double(value); return; end
if isstring(value) && isscalar(value), value = char(value); end
if ischar(value)
    value = strtrim(value); days = 0;
    prefix = regexp(value,'^\d+(?=\s)','match','once');
    if ~isempty(prefix)
        days = str2double(prefix);
        value = regexprep(value,'^\d+\s+(days?,?\s+)?','');
    end
    if ~isempty(regexp(value,'^\d+:\d{1,2}:\d{1,2}(\.\d+)?$','once'))
        parts = str2double(strsplit(value,':'));
        seconds = round((days*86400 + parts(1)*3600 + parts(2)*60 + parts(3))*1e6)/1e6;
        return
    end
end
error('ce:integrations:brainstem:InvalidDuration','BrainSTEM returned an epoch time that could not be read.');
end
