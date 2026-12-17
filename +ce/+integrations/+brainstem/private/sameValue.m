function tf = sameValue(a,b)
%SAMEVALUE Equality of two document values; empties of any shape or class are equal.
tf = (isempty(a) && isempty(b)) || isequaln(a,b);
end
