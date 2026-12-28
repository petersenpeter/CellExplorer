function levels = stickyLevels(SleepScoreMetrics,histsandthreshs)
%STICKYLEVELS The two levels of each sticky threshold of the sleep scoring.
%
%   levels = ce.sleep.stickyLevels(SleepScoreMetrics)
%   levels = ce.sleep.stickyLevels(SleepScoreMetrics,histsandthreshs)
%
% With a sticky threshold (a Schmitt trigger) a signal counts as high from
% where it passes an upper level until it falls under a lower one, which keeps
% a signal that hovers at the threshold from flickering between states. The
% levels are halfway between the threshold and the two peaks of the histogram
% of the signal, as ce.sleep.determineStates uses them.
%
%INPUTS
%   SleepScoreMetrics   from ce.sleep.stateMetrics
%   histsandthreshs     (optional) thresholds to use in place of those in
%                       SleepScoreMetrics, such as those set in SleepScope
%
%OUTPUT
%   levels      [3 x 2] lower and upper level of the slow wave, the theta and
%               the motion signal. NaN where the histogram of a signal has no
%               two peaks.
%
% Whether a threshold is sticky is in histsandthreshs (stickySW, stickyTH,
% stickyMotion); the levels are given for all three.
%
% Licence: GNU General Public License v3, as the scoring that it belongs to
% (see +ce/+sleep/LICENSE).

if nargin < 2 || isempty(histsandthreshs)
    histsandthreshs = SleepScoreMetrics.histsandthreshs;
end
signals = {SleepScoreMetrics.broadbandSlowWave,SleepScoreMetrics.thratio,SleepScoreMetrics.motiondata};
thresholds = [histsandthreshs.swthresh,histsandthreshs.THthresh,histsandthreshs.MotionThresh];
levels = nan(3,2);
for k = 1:3
    try %#ok<TRYNC>  a signal without two peaks has no such levels
        [~,~,~,~,~,found] = bimodalThreshold(double(signals{k}(:)),'startbins',15, ...
            'setthresh',thresholds(k),'diptest',false,'Schmidt',true,'0Inf',true);
        levels(k,:) = found;
    end
end

end
