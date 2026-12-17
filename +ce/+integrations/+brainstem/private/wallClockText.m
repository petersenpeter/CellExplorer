function text = wallClockText(dateText,timeText)
%WALLCLOCKTEXT 'yyyy-MM-dd HH:mm:ss' from session date/time text; '' when not readable.
% Only ISO dates are accepted: other spellings are ambiguous between day and month.
% A missing time is midnight, the only way a date alone can be held in BrainSTEM.
text = '';
dateText = strtrim(dateText); timeText = strtrim(timeText);
day = regexp(dateText,'^(\d{4})[-/](\d{1,2})[-/](\d{1,2})$','tokens','once');
if isempty(day), return; end
clock = {'0','0','0'};
if ~isempty(timeText)
    if isempty(regexp(timeText,'^\d{1,2}:\d{2}(:\d{2})?$','once')), return; end
    found = strsplit(timeText,':');
    clock(1:numel(found)) = found;
end
numbers = str2double([day,clock]);
if numbers(2) < 1 || numbers(2) > 12 || numbers(3) < 1 || numbers(3) > eomday(numbers(1),numbers(2)) ...
        || numbers(4) > 23 || numbers(5) > 59 || numbers(6) > 59
    return
end
text = sprintf('%04d-%02d-%02d %02d:%02d:%02d',numbers);
end
