function deepSuperficialfromRipple = gui_DeepSuperficial(basepath,basename)
% Plotting the average ripple with sharp wave one spike groups at the time
% Allows for adjustment of reversal channels and assignment of
% deep-superfical groups ('Cortical', 'Deep', 'Superficial', 'Unknown')

% By Peter Petersen
% petersen.peter@gmail.com
% Last edited: 21-12-2020
% Compatibility entry point. Implementation: ce.ui.deepsuperficial.editClassification.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = basepath; end
if nargin >= 2, ceArgs{end+1} = basename; end
if nargout == 0
    ce.ui.deepsuperficial.editClassification(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.ui.deepsuperficial.editClassification(ceArgs{:});
    if nargout >= 1, deepSuperficialfromRipple = ceOutputs{1}; end
end
end
