function tests = testInIntervals
%TESTININTERVALS Which values fall in which intervals (ce_InIntervals, InIntervals).
tests = functiontests(localfunctions);
end

function setup(t)
root = fileparts(fileparts(mfilename('fullpath')));
t.TestData.path = path;
addpath(fullfile(root,'calc_CellMetrics'),fullfile(root,'calc_CellMetrics','mex'));
end

function teardown(t)
path(t.TestData.path);
end

function testIntervalsBeforeTheFirstValueAreNotAnError(t)
% A cell that starts firing after the first sleep state: the search for the next
% interval used to start before the first value, and failed with "Array indices
% must be positive integers" whenever the memory there held a number in range.
% Repeated, because it depended on what that memory held.
values = [10;20;30];
intervals = [1 2; 3 4; 5 6; 15 25; 40 50];
for repeat = 1:500
    [status,interval,index] = ce_InIntervals(values,intervals);
    verifyEqual(t,status,logical([0;1;0])); verifyEqual(t,interval,[0;4;0]); verifyEqual(t,index,[0;1;0]);
end
verifyEqual(t,InIntervals(values,intervals),logical([0;1;0]));
% Every interval before the first value, and every interval after the last one
verifyEqual(t,ce_InIntervals(values,[1 2; 3 4]),false(3,1));
verifyEqual(t,ce_InIntervals(values,[31 32; 33 34]),false(3,1));
end

function testSingleAndIntegerValuesGiveTheSameAsDoubles(t)
% The compiled search reads doubles. Single timestamps (those of a spectrogram of
% single data, for example) were read as doubles, past the end of the array, and
% the answer depended on what the memory after it held.
values = (0:0.5:5000)';
intervals = [0 Inf];
for repeat = 1:50
    verifyEqual(t,ce_InIntervals(single(values),intervals),true(size(values)));
    verifyEqual(t,InIntervals(single(values),intervals),true(size(values)));
end
expected = ce_InIntervals(values,[10.2 20; 400 1000.7]);
verifyEqual(t,nnz(expected),20+1202);
verifyEqual(t,ce_InIntervals(single(values),single([10.2 20; 400 1000.7])),expected);
verifyEqual(t,ce_InIntervals(int32(0:5000)',[10 20; 400 1000]),[false(10,1);true(11,1);false(379,1);true(601,1);false(4000,1)]);
% No intervals: no value is in one
[status,interval,index] = ce_InIntervals(values,zeros(0,2));
verifyEqual(t,status,false(size(values))); verifyEqual(t,interval,zeros(size(values))); verifyEqual(t,index,zeros(size(values)));
end

function testResultIsTheSameAsComparingEveryValueWithEveryInterval(t)
% Sorted intervals that do not overlap (the fast search) and ones that do.
stream = RandStream('mt19937ar','Seed',7);
for repeat = 1:200
    values = sort(rand(stream,50,1)*100) + 100*rand(stream)*(rand(stream) > 0.5);
    starts = sort(rand(stream,12,1)*200);
    intervals = [starts,starts + rand(stream,12,1)*15];
    expected = any(values >= intervals(:,1)' & values <= intervals(:,2)',2);
    verifyEqual(t,ce_InIntervals(values,intervals),expected);
    verifyEqual(t,InIntervals(values,intervals),expected);
end
end
