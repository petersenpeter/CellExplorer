function key = nameKey(name)
%NAMEKEY A taxonomy name without case, spaces or punctuation, for comparison.
% "Long Evans", "Long-Evans" and "long evans" are one name. Letters and digits are
% kept, so names that differ in either stay different.
name = char(name);
key = lower(name(isstrprop(name,'alphanum')));
end
