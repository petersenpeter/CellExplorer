function chanCoords = generateChanCoords(session)
% Generates channel coordinates
% Original custom function by Brendon Watson and Sam McKenzie (from the KiloSortWrapper)

% By Peter Petersen
% petersen.peter@gmail.com
% Last edited: 13-09-2021

% Parameters: 
% layout: channel layout, see options below
% verticalSpacing: the vertical spacing between channels (on the same configuration line; in µm)
% shankSpacing (in µm)

electrodeLayouts = {'linear','poly2','poly3','poly4','poly5','twohundred','staggered','neurogrid'};
% The layouts the switch below has a case for
drawnLayouts = {'linear','edge','staggered','poly2','poly 2','poly3','poly 3','poly5','poly 5','neurogrid','twohundred'};

% Default parameters
source = 'defaults';
layout = 'poly2';
shankSpacing = 200; % in µm
verticalSpacing = 20; % in µm

ngroups = session.extracellular.nElectrodeGroups;
groups = session.extracellular.electrodeGroups.channels;

if isfield(session.animal,'probeImplants') && ~isempty(session.animal.probeImplants)
    % What the probe says is used; where it says nothing the defaults above stay.
    % A probe chosen from the BrainSTEM catalog has every field, empty where
    % BrainSTEM has no value, and can name a layout that is not drawn here.
    source = 'probeImplants';
    probe = session.animal.probeImplants{1};
    if isfield(probe,'layout') && (ischar(probe.layout) || (isstring(probe.layout) && isscalar(probe.layout))) && ~isempty(strtrim(char(probe.layout)))
        layout = lower(strtrim(char(probe.layout)));
        if ~any(strcmp(layout,drawnLayouts))
            warning('generateChanCoords:layout','The probe layout "%s" is not one this function draws (%s). The default layout (poly2) is used.',layout,strjoin(drawnLayouts,', '));
            layout = 'poly2';
        end
    end
    shankSpacing = spacingValue(probe,'shankSpacing',shankSpacing);
    verticalSpacing = spacingValue(probe,'verticalSpacing',verticalSpacing);
elseif isfield(session.extracellular,'chanCoords') && isfield(session.extracellular.chanCoords,'layout') && any(strcmpi(session.extracellular.chanCoords.layout,electrodeLayouts))
    source = 'chanCoords parameters';
    layout = session.extracellular.chanCoords.layout;
    if isfield(session.extracellular.chanCoords,'shankSpacing') & ~isempty(session.extracellular.chanCoords.shankSpacing) & isnumeric(session.extracellular.chanCoords.shankSpacing)
        shankSpacing = session.extracellular.chanCoords.shankSpacing;
    end
    if isfield(session.extracellular.chanCoords,'verticalSpacing') & ~isempty(session.extracellular.chanCoords.verticalSpacing) & isnumeric(session.extracellular.chanCoords.verticalSpacing) & ~isnan(session.extracellular.chanCoords.verticalSpacing)
        verticalSpacing = session.extracellular.chanCoords.verticalSpacing;
    end
end

disp(['Generating channel coords from ' source ' information. layout: ', layout, ', shank spacing: ' num2str(shankSpacing) 'um, and vertical channel spacing: ' num2str(verticalSpacing),'um'])

%%
xcoords = [];%eventual output arrays
ycoords = [];

switch(layout)
    case {'linear','edge'}
        for a= 1:ngroups
            x = [];
            y = [];
            tchannels  = groups{a};
            for i =1:length(tchannels)
                x(i) = 0;
                y(i) = -(i-1);
            end
            x = x+(a-1)*shankSpacing;
            xcoords = cat(1,xcoords,x(:));
            ycoords = cat(1,ycoords,y(:))*verticalSpacing;
        end
    case 'staggered'
        horz_offset = flip([0,8.5,17:4:2080]);
        horz_offset(1:2:end) = -horz_offset(1:2:end);
        for a= 1:ngroups % being super lazy and making this map with loops
            x = [];
            y = [];
            tchannels  = groups{a};
            for i =1:length(tchannels)
                x(i) = horz_offset(end-length(tchannels)+i);
                y(i) = -(i-1)*verticalSpacing;
            end
            x = x+(a-1)*shankSpacing;
            xcoords = cat(1,xcoords,x(:));
            ycoords = cat(1,ycoords,y(:));
        end
        
     case {'poly3', 'poly 3'}
        for a= 1:ngroups
            tchannels  = groups{a};
            x = nan(1,length(tchannels));
            y = nan(1,length(tchannels));
            extrachannels = mod(length(tchannels),3);
            polyline = mod([1:length(tchannels)-extrachannels],3);
            x(find(polyline==1)+extrachannels) = -18;
            x(find(polyline==2)+extrachannels) = 0;
            x(find(polyline==0)+extrachannels) = 18;
            x(1:extrachannels) = 0;
            y(find(x == 18))  = [0:length(find(x == 18))-1]*-verticalSpacing;
            y(find(x == 0))   = [0:length(find(x == 0))-1]*-verticalSpacing-verticalSpacing/2+extrachannels*verticalSpacing;
            y(find(x == -18)) = [0:length(find(x == -18))-1]*-verticalSpacing;
            x = x+(a-1)*shankSpacing;
            xcoords = cat(1,xcoords,x(:));
            ycoords = cat(1,ycoords,y(:));
        end
        
    case {'poly2', 'poly 2'}
        for a= 1:ngroups
            tchannels  = groups{a};
            x = nan(1,length(tchannels));
            y = nan(1,length(tchannels));
            extrachannels = mod(length(tchannels),2);
            polyline = mod([1:length(tchannels)-extrachannels],2);
            x(find(polyline==1)+extrachannels) = 0;
            x(find(polyline==0)+extrachannels) = 20;
            x(1:extrachannels) = 0;
            y(find(x == 0))  = [0:length(find(x == 0))-1]*-verticalSpacing;
            y(find(x == 20)) = [0:length(find(x == 20))-1]*-verticalSpacing-verticalSpacing/2;
            x = x+(a-1)*shankSpacing;
            xcoords = cat(1,xcoords,x(:));
            ycoords = cat(1,ycoords,y(:));
        end
    case {'poly5', 'poly 5'}
        for a= 1:ngroups
            tchannels  = groups{a};
            x = nan(1,length(tchannels));
            y = nan(1,length(tchannels));
            extrachannels = mod(length(tchannels),5);
            polyline = mod([1:length(tchannels)-extrachannels],5);
            x(find(polyline==1)+extrachannels) = -2*18;
            x(find(polyline==2)+extrachannels) = -18;
            x(find(polyline==3)+extrachannels) = 0;
            x(find(polyline==4)+extrachannels) = 18;
            x(find(polyline==0)+extrachannels) = 2*18;
            x(1:extrachannels) = 18*(-1).^[1:extrachannels];
            
            y(find(x == 2*18))  = [0:length(find(x == 2*18))-1]*-verticalSpacing;
            y(find(x == 18))    = [0:length(find(x == 18))-1]*-verticalSpacing-verticalSpacing/2;
            y(find(x == 0))     = [0:length(find(x == 0))-1]*-verticalSpacing;
            y(find(x == -18))   = [0:length(find(x == -18))-1]*-verticalSpacing-verticalSpacing/2;
            y(find(x == 2*-18)) = [0:length(find(x == 2*-18))-1]*-verticalSpacing;
            
            x = x+(a-1)*shankSpacing;
            xcoords = cat(1,xcoords,x(:));
            ycoords = cat(1,ycoords,y(:));
        end
    case 'neurogrid'
        for a= 1:ngroups
            x = [];
            y = [];
            tchannels  = groups{a};
            for i =1:length(tchannels)
                x(i) = length(tchannels)-i;
                y(i) = -(i-1)*verticalSpacing;
            end
            x = x+(a-1)*verticalSpacing;
            xcoords = cat(1,xcoords,x(:));
            ycoords = cat(1,ycoords,y(:));
        end
    case 'twohundred'
        for a= 1:ngroups 
            x = [];
            y = [];
            tchannels  = groups{a};
            for i =1:length(tchannels)
                x(i) = 0;%length(tchannels)-i;
                if mod(i,2)
                    y(i) = 0;%odds
                else
                    y(i) = shankSpacing;%evens
                end
            end
            x = x+(a-1)*shankSpacing;
            xcoords = cat(1,xcoords,x(:));
            ycoords = cat(1,ycoords,y(:));
        end
    otherwise
        error('layout not detected')
end
[~,I] =  sort(horzcat(groups{:}));
chanCoords.x = xcoords(I);
chanCoords.y = ycoords(I);
chanCoords.x = chanCoords.x(:);
chanCoords.y = chanCoords.y(:);
chanCoords.source = source;
chanCoords.layout = layout;
chanCoords.shankSpacing = shankSpacing;
chanCoords.verticalSpacing = verticalSpacing;
end

function value = spacingValue(probe,name,value)
% A spacing of the probe in micrometres, as a number or as text; the given default
% when the probe has no such field or its value is empty or not one finite number.
if ~isfield(probe,name), return; end
found = probe.(name);
if ischar(found) || (isstring(found) && isscalar(found)), found = str2double(found); end
if isnumeric(found) && isscalar(found) && isfinite(found), value = double(found); end
end

