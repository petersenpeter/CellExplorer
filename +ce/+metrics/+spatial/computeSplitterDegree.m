function spatialSplitterDegree = computeSplitterDegree(a,b)
% By Peter Petersen
    spatialSplitterDegree = sum(abs(a-b))/sum(a+b);
end
