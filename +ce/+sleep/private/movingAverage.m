function c = movingAverage(y,span)
%MOVINGAVERAGE Moving average of a vector over a centered window.
%
%   c = movingAverage(y,span)
%
%   y       vector; the result is a column
%   span    number of points of the window. It is rounded down, and to an odd
%           number, so that the window is centered: 15 and 16 both give 15.
%
% Towards both ends the window shrinks and stays centered: the first point is
% itself, the second the mean of the first three, and so on. NaN values are left
% out of the mean; a point whose whole window is NaN is NaN.
%
% Gives the same values as smooth(y,span) of the Curve Fitting Toolbox, which
% Buzcode's sleep scoring uses, without needing that toolbox.

y = y(:);
n = numel(y);
span = min(floor(span),n);
width = span-1+mod(span,2); %odd

missing = isnan(y);
if any(missing)
    % mean of the values that are there: sum of the values over their number
    filled = y;
    filled(missing) = 0;
    c = movingAverage(filled,span)./movingAverage(double(~missing),span);
    return
end
if width <= 1
    c = y;
    return
end

c = filter(ones(width,1)/width,1,y);
% both ends, where the centered window is shorter: 1, 3, 5, ... points
first = cumsum(y(1:width-2));
first = first(1:2:end)./(1:2:(width-2))';
last = cumsum(y(n:-1:n-width+3));
last = last(end:-2:1)./(width-2:-2:1)';
c = [first;c(width:end);last];

end
