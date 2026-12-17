function [missing,creates] = requirements(plan)
%REQUIREMENTS What a plan still needs, and what it would create, for its current actions.
%   [missing,creates] = ce.integrations.brainstem.requirements(plan)
% Repeat after editing plan.items actions; applyPlan enforces the same rules.
[missing,creates] = planRequirements(plan);
end
