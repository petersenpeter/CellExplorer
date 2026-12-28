function [take,unfit] = fittingPulls(session,items,take)
%FITTINGPULLS Which of the values to be taken from BrainSTEM the session can hold.
% take marks the plan items whose BrainSTEM value is to be taken without a review.
% A value that alone makes the session invalid is unmarked, and unfit{index} says
% why: a channel tag on a channel the recording does not have. The others are
% still taken. A session that is invalid as it is leaves every mark alone;
% applyPlan then refuses the plan with the reason.
unfit = cell(size(take));
if ~ce.brainstem.validateSession(session).valid, return; end
for index = find(take)
    alone = items; [alone.action] = deal('skip'); alone(index).action = 'pull';
    check = ce.brainstem.validateSession(sessionWithPulls(session,alone));
    if ~check.valid
        take(index) = false;
        unfit{index} = regexprep(check.errors(1).message,'\.$','');
    end
end
end
