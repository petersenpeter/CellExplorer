function isi = calc_logISIs(times,varargin)
% Calculates the log distributed ISI of the spikes and displays them.
%
% By Peter Petersen
% petersen.peter@gmail.com
% Last edited: 16-06-2020

% Compatibility entry point; implementation: ce.metrics.calc_logISIs.
% Compatibility entry point. Implementation: ce.metrics.computeLogIsi.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = times; end
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.metrics.computeLogIsi(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.metrics.computeLogIsi(ceArgs{:});
    if nargout >= 1, isi = ceOutputs{1}; end
end
end
