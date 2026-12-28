function [thresh,cross,bihist,diptest,overthresh,levels] = bimodalThreshold(bimodaldata,varargin)
%[thresh,cross,bihist,diptest,overthresh] = bimodalThreshold(bimodaldata) 
%takes bimodal time series data, calculates the threshold between the modes
%(i.e. UP vs DOWN states), and returns the crossing times (i.e. UP/DOWN onset/offset times)
%
%INPUTS
%   bimodaldata     vector of bimodal data
%
%       (optional)  for optional inputs, use: ('inputoption', inputvalue)
%       'maxthresh' sets a maximum threshold
%       'Schmidt'   Schmidt trigger uses halfway points between trough and 
%                   lower/upper peaks for DOWN/UP state thresholds
%                   (default: false)
%       'maxhistbins' Maximum number of hist bins to try before giving up
%       'startbins'  minimum number of hist bins (initial hist)
%       'setthresh'     set your own threshold
%       'diptest'   accepted and ignored: the dip test is not run here
%       '0Inf'      include 0 and inf as the start/end (default:false)
%
%OUTPUS
%   thresh          threshold
%   cross
%       .upints     intervals of UP states [onsets offsets]
%       .downints   intervals of DOWN states [onsets offsets]
%   bihist
%       .bins       bin centers
%       .hist       counts
%   diptest         empty (kept for the order of the outputs)
%   overthresh      whether each sample is in the UP state
%   levels          [down up] the two levels of the Schmidt trigger: the data
%                   are UP from where they pass the upper level until they
%                   fall under the lower. Without 'Schmidt' both are the threshold.
%
% From Buzcode (bz_BimodalThresh). The bootstrapped dip test of the original is
% left out: the sleep scoring always switched it off.
%
% Licence: GNU General Public License v3, as Buzcode (see +ce/+sleep/LICENSE).
%
%DLevenstein Spring 2016
%-Updated Spring 2017 to include Schmidt trigger, maxthresh
%-TO DO: add hartigans dip test to determine if bimodal... also to find the
%best threshold?  Or ISO-CUT from Simons foundation?
%%
%Optional input defaults
maxthresh = inf;
Schmidt = false;
maxhistbins = 25;
SETTHRESH = false;
starthistbins = 10;
ZINF = false;

%Replace this with inputparser
for i = 1:length(varargin)
	switch(lower(varargin{i}))
        case 'maxthresh'
            maxthresh = varargin{i+1};
        case 'maxhistbins'
            maxhistbins = varargin{i+1};
        case 'startbins'
            starthistbins = varargin{i+1};
        case 'schmidt'
            Schmidt = varargin{i+1};
        case 'setthresh'
            thresh = varargin{i+1};
            SETTHRESH = true;
        case 'diptest'
        case '0inf'
            ZINF = varargin{i+1}; 
    end
end

diptest = [];
levels = [NaN NaN];

%Remove data over the threshold... this is klugey
%overmax = bimodaldata>=maxthresh;
%bimodaldata(overmax) = nan;

numpeaks = 1;
numbins = starthistbins; 
while numpeaks ~=2
    [bihist.hist,bihist.bins]= hist(bimodaldata,numbins);

    [PKS,LOCS] = findpeaks([0 bihist.hist 0],'NPeaks',2);
    LOCS = sort(LOCS)-1;
    numbins = numbins+1;
    numpeaks = length(LOCS);
    if numbins==maxhistbins && ~SETTHRESH
        disp('Unable to find trough')
    	cross.upints = []; cross.downints = []; thresh=nan;
        overthresh = nan(size(bimodaldata));
        return
    end
end

betweenpeaks = bihist.bins(LOCS(1):LOCS(2));
[dip,diploc] = findpeaks(-bihist.hist(LOCS(1):LOCS(2)),'NPeaks',1,'SortStr','descend');

if ~SETTHRESH
    thresh = betweenpeaks(diploc);
end

if thresh>maxthresh 
        disp('Threshold over max')
    	cross.upints = []; cross.downints = []; thresh=nan;
        overthresh = nan(size(bimodaldata));
        return
end




%%

%The Schmidt trigger uses thresholds halfway between trough and peak
%on each end
if Schmidt
    threshUP = thresh + 0.5.*(betweenpeaks(end)-thresh);
    threshDOWN = thresh + 0.5.*(betweenpeaks(1)-thresh);
    levels = [threshDOWN threshUP];
    
    overUP = bimodaldata>threshUP;
    overDOWN = bimodaldata>threshDOWN;
    
    crossup = find(diff(overUP)==1);
    crossdown = find(diff(overDOWN)==-1);
    
    %Delete incomplete (repeat) crossings
    allcrossings = [crossup ones(size(crossup)) ;...
        crossdown zeros(size(crossdown))];
    [~,sortorder] = sort(allcrossings(:,1));
    allcrossings = allcrossings(sortorder,:);
    updownswitch = diff(allcrossings(:,2));
    samestate = find(updownswitch==0)+1;
    allcrossings(samestate,:)=[];
    
    crossup = allcrossings(allcrossings(:,2)==1,1);
    crossdown = allcrossings(allcrossings(:,2)==0,1);
    
else
    levels = [thresh thresh];
    overind = bimodaldata>thresh;
    crossup = find(diff(overind)==1);
    crossdown = find(diff(overind)==-1);
end

%%
upforup = crossup;
upfordown = crossup;
downforup = crossdown;
downfordown = crossdown;

switch ZINF
    case false
        if (isempty(crossup) || isempty(crossdown)) %Only one crossing...
            cross.upints = []; cross.downints = []; overthresh = nan(size(bimodaldata)); return
        end
        if crossup(1) < crossdown(1)
            upfordown(1) = [];
        end
        if crossdown(end) > crossup(end)
            downfordown(end) = [];
        end
        if crossdown(1) < crossup(1)
            downforup(1) = [];
        end
        if crossup(end) > crossdown(end)
            upforup(end) = [];
        end
    case true
        if isempty(crossup) %Only one crossing...
            upforup = 0; upfordown = Inf;
            
        elseif isempty(crossdown)
            downfordown = 0; downforup = Inf;
            
        else
        
            switch Schmidt
                case false   %Regular threshold assumes first state 
                             %is opposite first crossing
                    if crossup(1) < crossdown(1)
                        downfordown = [0;downfordown];
                    end
                    if crossdown(end) > crossup(end)
                        upfordown = [upfordown;Inf];
                    end
                    if crossdown(1) < crossup(1)
                        upforup = [0;upforup];
                    end
                    if crossup(end) > crossdown(end)
                        downforup = [downforup;Inf];
                    end
                case true   %Sticky threshold assumes first threshold crossing  
                             %is in first state
                    if crossup(1) < crossdown(1)
                        upfordown(1) = [];
                        upforup(1) = 0;
                    end
                    if crossdown(end) > crossup(end)
                        upfordown = [upfordown;Inf];
                    end
                    if crossdown(1) < crossup(1)
                        downforup(1) = [];
                        downfordown(1) = 0;
                    end
                    if crossup(end) > crossdown(end)
                        downforup = [downforup;Inf];
                    end
            end
        
        end
        
end
    


cross.upints = [upforup downforup];
cross.downints = [downfordown upfordown];

overthresh = ce.sleep.intsToIdx({cross.downints,cross.upints},'length',length(bimodaldata))-1;
overthresh(overthresh==-1) = nan;
overthresh = logical(overthresh);

end

