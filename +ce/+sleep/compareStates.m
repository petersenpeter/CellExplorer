function agreement = compareStates(a,b,varargin)
%COMPARESTATES How well two scorings of the same recording agree.
%
%   agreement = ce.sleep.compareStates(a,b)
%   agreement = ce.sleep.compareStates(a,b,'states',[1 3 5])
%
% For comparing an automatic scoring with a manual one, or two methods with
% each other: the share of the seconds that have the same state, Cohen's
% kappa (agreement beyond what chance would give), and for each state how
% much of it the two scorings share.
%
%INPUTS
%   a, b        the two scorings: each a vector with the state of every second
%               (1 WAKE, 3 NREM, 5 REM, ...; 0 or NaN for not scored), or a
%               states struct with .idx.states and .idx.timestamps, such as
%               SleepState of scoreSleepStates. Two structs are compared at
%               the timestamps that both have; two vectors need the same
%               length.
%
%   (options)
%   'states'    the states to compare (default: all that occur in either)
%
%OUTPUT
%   agreement
%       .states         the states compared
%       .confusion      [states x states] seconds with state i in a (rows)
%                       and state j in b (columns)
%       .seconds        seconds compared: scored, with one of these states,
%                       in both
%       .accuracy       share of these seconds with the same state
%       .kappa          Cohen's kappa
%       .precision      per state: of the seconds that b gives it, the share
%                       that a gives it too (a taken as the reference)
%       .recall         per state: of the seconds that a gives it, the share
%                       that b gives it too
%       .f1             per state: harmonic mean of the two
%       .macroF1        mean of f1 over the states
%
% See also scoreSleepStates, ce.sleep.clusterStates

p = inputParser;
addParameter(p,'states',[],@isnumeric);
parse(p,varargin{:});

if isstruct(a) && isstruct(b)
    [~,inA,inB] = intersect(double(a.idx.timestamps(:)),double(b.idx.timestamps(:)));
    a = a.idx.states(inA);
    b = b.idx.states(inB);
elseif isstruct(a) || isstruct(b)
    error('ce:sleep:compareStates:input','Give two states structs, or two vectors of states.')
end
a = double(a(:));
b = double(b(:));
if numel(a) ~= numel(b)
    error('ce:sleep:compareStates:length','The two scorings have %d and %d seconds.',numel(a),numel(b))
end

states = p.Results.states(:)';
if isempty(states)
    states = unique([a(a > 0 & isfinite(a)); b(b > 0 & isfinite(b))])';
end
both = ismember(a,states) & ismember(b,states);
[~,rowsOf] = ismember(a(both),states);
[~,columnsOf] = ismember(b(both),states);
n = numel(states);
confusion = accumarray([rowsOf,columnsOf],1,[n n]);

total = sum(confusion(:));
same = sum(diag(confusion));
agreement.states = states;
agreement.confusion = confusion;
agreement.seconds = total;
agreement.accuracy = same/total;
chance = sum(sum(confusion,1).*sum(confusion,2)')/total^2;
agreement.kappa = (agreement.accuracy - chance)/(1 - chance);
agreement.precision = diag(confusion)'./sum(confusion,1);
agreement.recall = diag(confusion)'./sum(confusion,2)';
agreement.f1 = 2*agreement.precision.*agreement.recall./(agreement.precision + agreement.recall);
agreement.f1(diag(confusion)' == 0) = 0; %a state that the two never share
agreement.macroF1 = mean(agreement.f1);

end
