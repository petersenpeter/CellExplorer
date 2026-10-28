function PSTH = calc_PSTH(event,spikes,varargin)
% This is a generalized way for creating a PSTH for units for various events
%
% INPUTS
% event  : event times formatted according to the CellExplorer's convention
% spikes : spikes formatted according to the CellExplorer's convention
%
% See description of parameters below
%
% OUTPUT
% PSTH : struct
% .modulationIndex : the difference between the averages of the stimulation interval and the pre-stimulation interval (the baseline) divided by their sum. Scaled from -1 to 1.
% .modulationRatio : The ratio between the averages of the stimulation interval and the pre-stimulation interval (the baseline).
% .modulationPeakResponseTime : The delay between the alignment and the peak response of the average response, post-smoothing.
% .modulationSignificanceLevel : KS-test (kstest2) between the stimulation values and the pre-stimulation values, pre-smoothing
%
% Dependencies: CCG
%
% By Peter Petersen
% petersen.peter@gmail.com
% Last edited 10-11-2022
% Compatibility entry point. Implementation: ce.metrics.computePsth.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = event; end
if nargin >= 2, ceArgs{end+1} = spikes; end
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.metrics.computePsth(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.metrics.computePsth(ceArgs{:});
    if nargout >= 1, PSTH = ceOutputs{1}; end
end
end
