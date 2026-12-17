function text = durationText(seconds)
%DURATIONTEXT Seconds from session onset as a BrainSTEM duration: [D ]HH:MM:SS[.ffffff].
micro = round(seconds*1e6);
assert(isscalar(micro) && isfinite(micro) && micro >= 0, ...
    'ce:integrations:brainstem:InvalidDuration','Epoch times must be finite and nonnegative.');
whole = floor(micro/1e6); fraction = micro - whole*1e6;
days = floor(whole/86400); rest = whole - days*86400;
text = sprintf('%02d:%02d:%02d',floor(rest/3600),floor(mod(rest,3600)/60),mod(rest,60));
if fraction > 0, text = sprintf('%s.%06d',text,fraction); end
if days > 0, text = sprintf('%d %s',days,text); end
end
