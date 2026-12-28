function SleepState = updateFormat(SleepState)
%UPDATEFORMAT Give a sleep states struct of an older Buzcode version today's field names.
%
%   SleepState = ce.sleep.updateFormat(SleepState)
%
% Until June 2021 SleepScoreMaster named the motion signal after the EMG. In
% SleepState.detectorinfo.detectionparms these fields are renamed:
%
%   SleepScoreMetrics.EMG                   to  .motiondata
%   SleepScoreMetrics.EMGdiptest            to  .Motiondiptest
%   histsandthreshs.EMGhist, .EMGhistbins   to  .MotionHist, .MotionHistBins
%   histsandthreshs.EMGthresh               to  .MotionThresh
%   histsandthreshs.stickyEMG               to  .stickyMotion
%
% histsandthreshs is found in SleepScoreMetrics and, as histsandthreshs_orig,
% beside it. A struct that already has today's names is returned as it is.
% SleepScope applies this to every file it reads.

if ~isstruct(SleepState) || ~isfield(SleepState,'detectorinfo') || ~isfield(SleepState.detectorinfo,'detectionparms')
    return
end
dp = SleepState.detectorinfo.detectionparms;
if isfield(dp,'SleepScoreMetrics') && isstruct(dp.SleepScoreMetrics)
    dp.SleepScoreMetrics = rename(dp.SleepScoreMetrics,{'EMG','EMGdiptest'},{'motiondata','Motiondiptest'});
    for name = {'histsandthreshs','histsandthreshs_orig'}
        if isfield(dp.SleepScoreMetrics,name{1}) && isstruct(dp.SleepScoreMetrics.(name{1}))
            dp.SleepScoreMetrics.(name{1}) = thresholds(dp.SleepScoreMetrics.(name{1}));
        end
    end
end
for name = {'histsandthreshs','histsandthreshs_orig'}
    if isfield(dp,name{1}) && isstruct(dp.(name{1}))
        dp.(name{1}) = thresholds(dp.(name{1}));
    end
end
SleepState.detectorinfo.detectionparms = dp;

end

function hat = thresholds(hat)
hat = rename(hat,{'EMGhist','EMGhistbins','EMGthresh','stickyEMG'},{'MotionHist','MotionHistBins','MotionThresh','stickyMotion'});
end

function s = rename(s,old,new)
% Renames fields in place, keeping their order; a field that already has the new name wins
names = fieldnames(s);
for k = 1:numel(old)
    if isfield(s,old{k}) && ~isfield(s,new{k})
        names{strcmp(names,old{k})} = new{k};
    elseif isfield(s,old{k})
        s = rmfield(s,old{k});
        names(strcmp(names,old{k})) = [];
    end
end
values = struct2cell(s);
s = cell2struct(values,names,1);
end
