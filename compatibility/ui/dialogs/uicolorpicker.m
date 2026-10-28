function  RGB = uicolorpicker(colorIn,title1)
%% ReadMe
% ======== Information ========
% Version: MATLAB R2021a
% Toolbox Requirement: None
% External File Requirement: ColorPicker.html
%
% Compilable uisetcolor function
%
% ColorPicker.html content credit to:
% Muhammet Enginar (https://codepen.io/enginaryus/pen/xxZXwEx)
%
%  Edit by Tim Yeh
% ========================
%
% Edited by Peter Petersen, May 2021:
% 1. Added color and title inputs
% 2. Center figure and return initial color on cancel

% Object initialization
% Compatibility entry point. Implementation: ce.ui.dialogs.pickColor.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = colorIn; end
if nargin >= 2, ceArgs{end+1} = title1; end
if nargout == 0
    ce.ui.dialogs.pickColor(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.ui.dialogs.pickColor(ceArgs{:});
    if nargout >= 1, RGB = ceOutputs{1}; end
end
end
