function [map,names]=activityPalette(index)
%ACTIVITYPALETTE Display-only palette choices for the dark activity inset.
names={'Turbo (bright)','Blue-yellow (bright)','Parula','Hot (bright)','Grayscale (bright)'};
if nargin<1, index=1; end
validateattributes(index,{'numeric'},{'scalar','integer','>=',1,'<=',numel(names)});
switch index
    case 1
        map=interp1(linspace(0,1,256),turbo(256),linspace(.15,.85,256));
    case 2
        map=interp1([0 .4 .7 1],[.12 .62 .95;.12 .85 .8;.6 .9 .45;1 .95 .15],linspace(0,1,256));
    case 3
        map=parula(256);
    case 4
        map=interp1(linspace(0,1,256),hot(256),linspace(.3,1,256));
    case 5
        map=repmat(linspace(.3,1,256)',1,3);
end
end
