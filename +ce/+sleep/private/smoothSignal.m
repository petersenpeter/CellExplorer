function c = smoothSignal(y,span)
%SMOOTHSIGNAL Smooth a scoring signal over a centered window, filling in missing values.
%
%   c = smoothSignal(y,span)
%
%   y       vector; the result is a column
%   span    number of points of the window, rounded down
%
% A signal without NaN gets a moving average (see movingAverage). A signal with
% NaN values, such as one with transients taken out, gets a local linear fit
% instead (LOWESS): each point is the value at that point of a line fitted to
% the span nearest values that are there, weighted by their distance. This also
% gives the missing points a value.
%
% The two cases are those of smooth(y,span) of the Curve Fitting Toolbox, which
% Buzcode's sleep scoring uses and which changes its method when it meets a
% NaN. This function gives the same values without needing that toolbox.

y = y(:);
present = ~isnan(y);
if all(present)
    c = movingAverage(y,span);
    return
end

n = numel(y);
span = min(floor(span),n);
c = y;
if span <= 1
    return
end

where = find(present);          %positions of the values that are there
nPresent = numel(where);
before = cumsum(present);       %how many of them up to each point
for i = 1:n
    % The span nearest values, and any other as near as the farthest of them
    if nPresent <= span
        idx = where;
    else
        candidates = where(max(1,before(i)-span+1):min(nPresent,before(i)+span));
        distance = abs(candidates-i);
        sorted = sort(distance);
        idx = candidates(distance <= sorted(span));
    end
    if isempty(idx)
        c(i) = NaN;
        continue
    end
    x1 = idx-i;
    d1 = abs(x1);
    % Tricube weights (their square root, as the line is fitted by least squares)
    if max(d1) > 0
        d1 = d1/max(d1);
    end
    weight = (1 - d1.^3).^1.5;
    if all(weight < sqrt(eps))
        weight(:) = 1;
    end
    v = [weight, weight.*x1];
    y1 = weight.*y(idx);
    if size(v,1) == size(v,2)
        b = [v;zeros(1,size(v,2))]\[y1;0];
    else
        b = v\y1;
    end
    c(i) = b(1);
end

end
