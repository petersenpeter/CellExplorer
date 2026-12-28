function summaryFigures(SleepState,session,showFigures)
%SUMMARYFIGURES Save the three figures that summarize a sleep state scoring.
%
%   ce.sleep.summaryFigures(SleepState,session)
%   ce.sleep.summaryFigures(SleepState,session,true)    also leave them on screen
%
% The figures are saved as jpeg files in the folder StateScoreFigures of the
% session:
%   basename_SSResults      spectrograms, states and the three scoring signals
%   basename_SSCluster2D    histograms and thresholds, and the signals in pairs
%   basename_SSCluster3D    the three signals against each other
%
%INPUTS
%   SleepState      states struct from scoreSleepStates, with its detectorinfo
%   session         session struct
%   showFigures     (default: false) keep the figures open and visible
%
% From Buzcode (ClusterStates_MakeFigure). DLevenstein and BWatson.
%
% Licence: GNU General Public License v3, as Buzcode (see +ce/+sleep/LICENSE).

if ~exist('showFigures','var') || isempty(showFigures)
    showFigures = false;
end
if showFigures
    visible = 'on';
else
    visible = 'off';
end

metrics = SleepState.detectorinfo.detectionparms.SleepScoreMetrics;
materials = SleepState.detectorinfo.StatePlotMaterials;
hat = metrics.histsandthreshs;

broadbandSlowWave = metrics.broadbandSlowWave;
thratio = metrics.thratio;
EMG = metrics.motiondata;
t_clus = metrics.t_clus;
swFFTfreqs = materials.swFFTfreqs;
swFFTspec = materials.swFFTspec;
thFFTfreqs = materials.thFFTfreqs;
thFFTspec = materials.thFFTspec;
swhist = hat.swhist; swhistbins = hat.swhistbins; swthresh = hat.swthresh;
MotionHist = hat.MotionHist; MotionHistBins = hat.MotionHistBins; MotionThresh = hat.MotionThresh;
THhist = hat.THhist; THhistbins = hat.THhistbins; THthresh = hat.THthresh;

states = {zeros(0,2),zeros(0,2),zeros(0,2)};
statefields = {'WAKEstate','NREMstate','REMstate'};
for ss = 1:3
    if isfield(SleepState.ints,statefields{ss})
        states{ss} = SleepState.ints.(statefields{ss});
    end
end

recordingname = session.general.name;

%Figure locations
figloc = fullfile(session.general.basePath,'StateScoreFigures');
if ~exist(figloc,'dir')
    mkdir(figloc)
end

%% Figure
[~,mu,sig] = zscore(log10(swFFTspec)');
if sum(isinf(log10(thFFTspec(:))))==0
    [~,mu_th,sig_th] = zscore(log10(thFFTspec)');
else %For Theta over PSS (ThIRASA)
    [~,mu_th,sig_th] = zscore((thFFTspec)');
end

viewwin  =[t_clus(1) t_clus(end)];
clusterfig = figure('visible',visible);
	subplot(8,1,[1:2])
        imagesc(t_clus,log2(swFFTfreqs),log10(swFFTspec))
        axis xy
        set(gca,'YTick',(log2([1 2 4 8 16 32 64 128])))
        set(gca,'YTickLabel',{'1','2','4','8','16','32','64','128'})
        caxis(double([min(mu)-1.5*max(sig) max(mu)+1.5*max(sig)]))
        xlim(viewwin)
        colorbar('east')
        ylim([log2(swFFTfreqs(1)) log2(swFFTfreqs(end))+0.2])
        set(gca,'XTickLabel',{})
        ylabel({'swLFP','f (Hz)'})
        title([recordingname,': State Scoring Results']);

	subplot(8,1,3)
        imagesc(t_clus,log2(thFFTfreqs),log10(thFFTspec))
        axis xy
        set(gca,'YTick',(log2([1 2 4 8 16 32 64 128])))
        set(gca,'YTickLabel',{'1','2','4','8','16','32','64','128'})
        caxis(double([min(mu_th)-1.5*max(sig_th) max(mu_th)+1.5*max(sig_th)]))
        xlim(viewwin)
        % colorbar('east')
        ylim([log2(thFFTfreqs(1)) log2(thFFTfreqs(end))+0.2])
        ylabel({'thLFP','f (Hz)'})
        set(gca,'XTickLabel',{})
        
    subplot(8,1,4)
        % plot(t_clus,-IDX,'LineWidth',2)
        hold on
        plot(states{1}',-1*ones(size(states{1}))','k','LineWidth',8)
        plot(states{2}',-2*ones(size(states{2}))','b','LineWidth',8)
        plot(states{3}',-3*ones(size(states{3}))','r','LineWidth',8)
        xlim(viewwin)
        ylim([-4 0])
        set(gca,'YTick',[-3:-1])
        set(gca,'YTickLabel',{'REM','SWS','Wake/MA'})
        set(gca,'XTickLabel',{})
        
   	subplot(6,1,4)
        hold on
        plot(t_clus,broadbandSlowWave,'k')
        % plot(synchtimes',thresh*ones(size(synchtimes))','r')
        ylabel('SW')
        box on
        ylim([0 1])
        xlim(viewwin)
        set(gca,'XTickLabel',{})
        
   	subplot(6,1,5)
        hold on
        plot(t_clus,thratio,'k')
        % plot(synchtimes',thresh*ones(size(synchtimes))','r')
        ylabel('Theta')
        box on
        ylim([0 1])
        xlim(viewwin)
        set(gca,'XTickLabel',{})
        
   	subplot(6,1,6)
        hold on
        plot(t_clus,EMG,'k')
        % plot(synchtimes',thresh*ones(size(synchtimes))','r')
        ylabel('EMG')
        box on
        ylim([0 1])
        xlim(viewwin)
        xlabel('t (s)')
        
	saveas(clusterfig,fullfile(figloc,[recordingname,'_SSResults']),'jpeg')
        

        
%% Figure: Split REM/Arousal  
if ~isfield(SleepState,'idx')
    SleepState.idx = ce.sleep.intsToIdx(SleepState.ints,'statenames',{'WAKE','','NREM','','REM'});
end
%Get state at clustering timestamps
IDX = interp1(SleepState.idx.timestamps,SleepState.idx.states,t_clus,'nearest');
%IDX(1:t_clus(1)-1)=[];
%overSW = (broadbandSlowWave >swthresh);
%NREMtimes = IDX==3;

cluster2dfig = figure('visible',visible);
	subplot(3,2,1)
        hold on
        bar(swhistbins(swhistbins>swthresh),swhist(swhistbins>swthresh),'FaceColor','b','barwidth',0.9,'linewidth',1)
        bar(swhistbins(swhistbins<=swthresh),swhist(swhistbins<=swthresh),'FaceColor',0.9*[1 1 1],'barwidth',0.9,'linewidth',1)
        plot([swthresh swthresh],[0 max(swhist)],'r','LineWidth',1)
        xlabel('Broadband Slow Wave')
        title('Step 1: Broadband for NREM')
        
    subplot(3,2,3)
        hold on
        bar(MotionHistBins(MotionHistBins>MotionThresh),MotionHist(MotionHistBins>MotionThresh),'FaceColor','k','barwidth',0.9,'linewidth',1)
        bar(MotionHistBins(MotionHistBins<=MotionThresh),MotionHist(MotionHistBins<=MotionThresh),'FaceColor',0.9*[1 1 1],'barwidth',0.9,'linewidth',1)
        plot([MotionThresh MotionThresh],[0 max(MotionHist)],'r','LineWidth',1)
        xlabel('EMG')
        title('Step 2: EMG for Muscle Tone')

	subplot(3,2,5)
        hold on
        bar(THhistbins(THhistbins>=THthresh),THhist(THhistbins>=THthresh),'FaceColor','r','barwidth',0.9,'linewidth',1)
        bar(THhistbins(THhistbins<THthresh),THhist(THhistbins<THthresh),'FaceColor','k','barwidth',0.9,'linewidth',1)
        plot([THthresh THthresh],[0 max(THhist)],'r','LineWidth',1)
        xlabel('Theta')
        title('Step 3: Theta for REM')
        
  % [map,C] = hist3([broadbandSlowWave(:,1),EMG],[40 40]);
        
    subplot(2,2,2)
       % imagesc(C{1},C{2},map')
       % axis xy
       % hold on
        plot(broadbandSlowWave(IDX==3,1),EMG(IDX==3),'b.','markersize',0.1)
        hold on
        plot(broadbandSlowWave(EMG>MotionThresh & IDX==1,1),EMG(EMG>MotionThresh & IDX==1),'k.','markersize',0.1)
        plot(broadbandSlowWave(EMG<MotionThresh & IDX==1|IDX==5,1),EMG(EMG<MotionThresh & IDX==1|IDX==5),...
            '.','Color',0.8*[1 1 1],'markersize',0.1)
        plot(swthresh*[1 1],get(gca,'ylim'),'r','LineWidth',1)
        plot(swthresh*[0 1],MotionThresh*[1 1],'r','LineWidth',1)
        xlabel('Broadband SW');ylabel('EMG')
        
%[map,C] = hist3([thratio(NREMtimes==0,1),EMG(NREMtimes==0)],[40 40]);
        
	subplot(2,2,4)
       % imagesc(C{1},C{2},map')
        %axis xy
       % hold on
        %scatter(thratio(SWStimes==0,1),EMG(SWStimes==0,1),3,IDX(SWStimes==0),'filled')
        plot(thratio(IDX==1,1),EMG(IDX==1,1),'k.','markersize',0.1)
        hold on
        plot(thratio(IDX==5,1),EMG(IDX==5,1),'r.','markersize',0.1)
        xlabel('Narrowband Theta');ylabel('EMG')
        plot(THthresh*[1 1],MotionThresh*[0 1],'r','LineWidth',1)
        plot([0 1],MotionThresh*[1 1],'r','LineWidth',1)

saveas(cluster2dfig,fullfile(figloc,[recordingname,'_SSCluster2D']),'jpeg')
%% Figure: Clustering
colormat = [[0 0 0];[nan nan nan];[0 0 1];[nan nan nan];[1 0 0];[nan nan nan]];
if any(IDX==0) || any(isnan(IDX)) %not sure why this was here.... but here we are
    IDX(IDX==0 | isnan(IDX)) = 6;
end
coloridx = colormat(IDX,:);

cluster3dfig = figure('visible',visible);
    subplot(1,3,[2,3])
        hold on
        scatter3(broadbandSlowWave,thratio,EMG,1,coloridx,'filled')
        %rotate3d
        view(133.7,18.8);
        grid on
        xlabel('Broadband SW');ylabel('Narrowband Theta');zlabel('EMG')
      
	subplot(3,3,1)
        hold on
        bar(swhistbins,swhist,'FaceColor','none','barwidth',0.9,'linewidth',2)
        plot([swthresh swthresh],[0 max(swhist)],'r')
        xlabel('Slow Wave')
        title('Step 1: Broadband for NREM')
	subplot(3,3,4)
        hold on
        bar(MotionHistBins,MotionHist,'FaceColor','none','barwidth',0.9,'linewidth',2)
        plot([MotionThresh MotionThresh],[0 max(MotionHist)],'r')
        xlabel('EMG')
        title('Step 2: EMG for Muscle Tone')
	subplot(3,3,7)
        hold on
        bar(THhistbins,THhist,'FaceColor','none','barwidth',0.9,'linewidth',2)
        plot([THthresh THthresh],[0 max(THhist)],'r')
        xlabel('Theta')
        title('Step 3: Theta for REM')
        
	saveas(cluster3dfig,fullfile(figloc,[recordingname,'_SSCluster3D']),'jpeg')

if ~showFigures
    close([clusterfig,cluster2dfig,cluster3dfig])
end

end
