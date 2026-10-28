function ccf = bregma_to_CCF(chanCoords,implantCoordinate,varargin)
% Translates chanCoords to CCF using implant translation
%
% INPUTS:
% chanCoords
% .x : vector with x-coordinates of each electrode (locations to translate)
% .y : vector with y-coordinates of each electrode (locations to translate)
% .z : vector with z-coordinates of each electrode (locations to translate)
%
% implantCoordinate (origin: bregma)
% .ap : Anteripr-Posterior coordinates (mm)
% .ml  : Medial-lateral coordinates (mm)
% .depth : implantation depth (mm)
% .ap_ration : AP angle (degrees)
% .ml_roation : ML angles (degrees)
% .rotation : Rotation of the probe. 0 degrees when electrode surface is facing AP
%
% OUTPUT:
% ccf
% .x : Anterior->Posterior
% .y : Superior->Inferior
% .z : Left->Right
% implantVector : implant vector from brain surface to implanted position

% By Peter Petersen & Sara
% Compatibility entry point. Implementation: ce.processing.transformBregmaToCcf.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = chanCoords; end
if nargin >= 2, ceArgs{end+1} = implantCoordinate; end
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.processing.transformBregmaToCcf(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.processing.transformBregmaToCcf(ceArgs{:});
    if nargout >= 1, ccf = ceOutputs{1}; end
end
end
