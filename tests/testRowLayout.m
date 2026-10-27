function tests=testRowLayout
tests=functiontests(localfunctions);
end
function setup(t)
root=fileparts(fileparts(mfilename('fullpath')));
t.TestData.oldPath=path; addpath(root); addpath(fullfile(root,'toolboxes','GUI Layout Toolbox 2.3.5'));
f=figure('Visible','off','Position',[100 100 360 700]); t.TestData.figure=f;
scroll=uix.ScrollingPanel('Parent',f); stack=uix.VBox('Parent',scroll,'Padding',3,'Spacing',5);
section=ce.ui.layout.RowSection(stack,'Test section',10);
t.TestData.section=section; t.TestData.stack=stack; t.TestData.scroll=scroll;
t.TestData.listener=ce.ui.layout.bindSection(section,stack,scroll); f.Visible='on'; settle(t);
end
function teardown(t)
delete(t.TestData.figure); path(t.TestData.oldPath);
end
function testAddingFieldUpdatesParentAndScrollWithoutDimensions(t)
s=t.TestData.section; before=t.TestData.scroll.MinimumHeights;
field=s.addField('gain','Gain','edit','String','10'); settle(t);
verifyGreaterThan(t,t.TestData.scroll.MinimumHeights,before);
verifyEqual(t,t.TestData.stack.Heights,s.PreferredHeight);
verifyEqual(t,t.TestData.stack.MinimumHeights,s.PreferredHeight);
verifyEqual(t,t.TestData.scroll.MinimumHeights,s.PreferredHeight+6);
verifyEqual(t,field.String,'10');
verifyError(t,@() s.addField('gain','Duplicate','edit'),'ce:ui:DuplicateRow');
end
function testBindingRepairsStaleChildGeometry(t)
s=t.TestData.section; field=s.addField('draft','Draft','edit','String','unsaved'); settle(t);
expected=s.PreferredHeight; order=t.TestData.stack.Contents;
% Reproduce a late ancestor redraw overwriting geometry with an older height.
bounds=getpixelposition(s.Panel); bounds(4)=expected-15; s.Panel.Position=bounds;
verifyEqual(t,t.TestData.stack.Heights,expected);
t.TestData.listener.flush(); bounds=getpixelposition(s.Panel);
verifyEqual(t,bounds(4),expected,'AbsTol',.5);
verifyEqual(t,t.TestData.stack.Contents,order); verifyEqual(t,field.String,'unsaved');
end
function testHideCollapseAndRemovePreserveDraftAndReleaseHeight(t)
s=t.TestData.section;
s.addField('first','First','edit','String','1'); field=s.addField('second','Second','edit','String','unsaved'); settle(t);
expanded=s.PreferredHeight;
s.setRowVisible('second',false); settle(t); hidden=s.PreferredHeight;
verifyLessThan(t,hidden,expanded); verifyEqual(t,field.String,'unsaved');
s.setRowVisible('second',true); settle(t); verifyEqual(t,s.PreferredHeight,expanded);
s.setCollapsed(true); settle(t); verifyLessThan(t,s.PreferredHeight,hidden);
s.setCollapsed(false); settle(t); verifyEqual(t,s.PreferredHeight,expanded);
s.removeRow('second'); settle(t); verifyFalse(t,isgraphics(field)); verifyEqual(t,s.PreferredHeight,hidden);
verifyError(t,@() s.removeRow('missing'),'ce:ui:UnknownRow');
end
function testBindingRepairsStaleSiblingPosition(t)
s=t.TestData.section; sibling=uipanel('Parent',t.TestData.stack);
t.TestData.stack.Heights=[s.PreferredHeight -1];
t.TestData.stack.MinimumHeights=[s.PreferredHeight 180]; settle(t);
parent=getpixelposition(t.TestData.stack); bounds=getpixelposition(sibling);
setpixelposition(sibling,[bounds(1) parent(4)+10 bounds(3) bounds(4)]);
t.TestData.listener.flush(); bounds=getpixelposition(sibling);
verifyLessThanOrEqual(t,bounds(2)+bounds(4),parent(4)+.5);
end
function testHeaderCallbackTogglesCollapseAndPreservesDraft(t)
s=t.TestData.section;
field=s.addField('draft','Draft value','edit','String','unsaved'); settle(t);
expanded=t.TestData.scroll.MinimumHeights;
% The title and triangle share this callback in uix.BoxPanel.
s.Panel.MinimizeFcn([],[]); settle(t);
verifyTrue(t,s.Panel.Minimized);
verifyLessThan(t,t.TestData.scroll.MinimumHeights,expanded);
verifyEqual(t,field.String,'unsaved');
s.Panel.MinimizeFcn([],[]); settle(t);
verifyFalse(t,s.Panel.Minimized);
verifyEqual(t,t.TestData.scroll.MinimumHeights,expanded);
verifyEqual(t,field.String,'unsaved');
end
function testNarrowWidthReflowsWithoutReplacingControls(t)
s=t.TestData.section; field=s.addField('lower','Lower frequency boundary for filtering (Hz)','edit','String','400');
f=t.TestData.figure; f.Position(3)=600; settle(t); wide=s.PreferredHeight;
count=numel(findall(f)); f.Position(3)=230; settle(t);
verifyGreaterThan(t,s.PreferredHeight,wide); verifyTrue(t,isgraphics(field));
verifyEqual(t,field.String,'400');
for i=1:5, f.Position(3)=600; settle(t); f.Position(3)=230; settle(t); end
verifyEqual(t,numel(findall(f)),count);
end
function testFontSizeAndLongLabels(t)
s=t.TestData.section;
field=s.addField('long','A longer field label which must wrap when the sidebar is narrow','edit','String','42');
t.TestData.figure.Position(3)=230; settle(t); normal=s.PreferredHeight;
s.setFontSize(16); settle(t);
verifyGreaterThan(t,s.PreferredHeight,normal); verifyEqual(t,field.FontSize,16);
verifyEqual(t,t.TestData.scroll.MinimumHeights,s.PreferredHeight+6);
end
function testExistingSectionsAndFlexibleMinimaAreIncluded(t)
s=t.TestData.section; s.addField('first','First','edit');
uipanel('Parent',t.TestData.stack); uipanel('Parent',t.TestData.stack);
t.TestData.stack.Heights=[s.PreferredHeight -1 50];
t.TestData.stack.MinimumHeights=[s.PreferredHeight 120 30];
ce.ui.layout.fitScrollingStack(t.TestData.stack,t.TestData.scroll); settle(t);
verifyEqual(t,t.TestData.scroll.MinimumHeights,s.PreferredHeight+120+50+6+10);
s.addField('extra','An optional field','edit','String','5'); settle(t);
verifyEqual(t,t.TestData.scroll.MinimumHeights,s.PreferredHeight+120+50+6+10);
end
function testShrinkingScrollExtentKeepsFirstPanelAtTop(t)
delete(t.TestData.section);
stack=t.TestData.stack; scroll=t.TestData.scroll;
tablePanel=uipanel('Parent',stack);
section=ce.ui.layout.RowSection(stack,'Actions',10);
for index=1:10
    section.addButtons(sprintf('row%d',index),{{'String','Previous event'}, ...
        {'String','Random event'},{'String','Next event'}});
end
stack.Heights=[-1 section.PreferredHeight]; stack.MinimumHeights=[180 section.PreferredHeight];
t.TestData.listener=ce.ui.layout.bindSection(section,stack,scroll);
for width=[240 500 240 500]
    t.TestData.figure.Position(3)=width; settle(t);
    bounds=getpixelposition(tablePanel); parent=getpixelposition(stack);
    verifyLessThanOrEqual(t,bounds(2)+bounds(4),parent(4)+1);
    verifyGreaterThanOrEqual(t,bounds(4),180);
end
end
function testTraceBuilderKeepsCallbacksAndControls(t)
delete(t.TestData.section);
settings=struct('fontsize',10,'plotStyle',2,'extraSpacing',true,'energyWindow',.01,'eventThreshold',80,'spikesDetectionThreshold',-100);
names={'changePlotStyle','changeColorScale','changeTraceFilter','extraSpacing','plotEnergy','toogleDetectEvents','toogleDetectSpikes'};
called=0; callbacks=struct; for name=names, callbacks.(name{1})=@callback; end
[section,controls]=ce.ui.neuroscope.buildTraceSection(t.TestData.stack,settings,callbacks);
t.TestData.listener=ce.ui.layout.bindSection(section,t.TestData.stack,t.TestData.scroll); settle(t);
verifyEqual(t,controls.plotStyle.Value,2); verifyEqual(t,controls.extraSpacing.Value,1);
verifyEqual(t,controls.lowerBand.String,'400'); verifyEqual(t,controls.detectThreshold.String,'-100');
verifyEqual(t,numel(fieldnames(controls)),13);
controls.lowerBand.Callback(controls.lowerBand,[]); verifyEqual(t,called,1);
t.TestData.figure.Position(3)=230; settle(t); section.setCollapsed(true); settle(t);
section.setCollapsed(false); section.setFontSize(12); settle(t);
verifyEqual(t,called,1,'Layout must not invoke analysis callbacks.');
    function callback(~,~)
        called=called+1;
    end
end

function settle(t)
drawnow;
if isvalid(t.TestData.listener), t.TestData.listener.flush(); end
drawnow;
end
function testDeferredUpdateAndTimerCleanup(t)
s=t.TestData.section; before=t.TestData.scroll.MinimumHeights;
s.addField('late','Deferred field','edit'); pause(.1); drawnow;
verifyGreaterThan(t,t.TestData.scroll.MinimumHeights,before);
binding=t.TestData.listener; delete(s.Panel);
verifyFalse(t,isvalid(binding));
verifyEmpty(t,timerfindall('Name','CellExplorer section layout'));
end

function testButtonRowsReflowInOrderAndKeepCallbacks(t)
s=t.TestData.section; called=0;
buttons=s.addButtons('actions',{{'String','Previous event','Callback',@callback}, ...
    {'String','Random event','Callback',@callback},{'String','Next event','Callback',@callback}});
check=s.addControl('show','checkbox','String','Show events','Value',1);
t.TestData.figure.Position(3)=650; settle(t); wide=s.PreferredHeight;
positions=arrayfun(@(h) getpixelposition(h),buttons,'UniformOutput',false);
verifyEqual(t,positions{1}(4),positions{3}(4)); verifyLessThan(t,positions{1}(1),positions{3}(1));
t.TestData.figure.Position(3)=220; settle(t);
verifyGreaterThan(t,s.PreferredHeight,wide);
positions=arrayfun(@(h) getpixelposition(h),buttons,'UniformOutput',false);
verifyGreaterThan(t,positions{1}(2),positions{2}(2)); verifyGreaterThan(t,positions{2}(2),positions{3}(2));
verifyEqual(t,check.Value,1); verifyEqual(t,called,0);
buttons(2).Callback([],[]); verifyEqual(t,called,1);
verifyError(t,@() s.addButtons('empty',{}),'ce:ui:EmptyRow');
    function callback(~,~), called=called+1; end
end

function testMultipleSectionsShareMeasuredStack(t)
s=t.TestData.section; s.addField('first','First field','edit');
second=ce.ui.layout.RowSection(t.TestData.stack,'Second',10);
second.addField('long','A longer descriptive field label','edit','String','draft');
binding=ce.ui.layout.bindSection(second,t.TestData.stack,t.TestData.scroll);
for width=[600 220 400 220]
    t.TestData.figure.Position(3)=width; settle(t); binding.flush(); settle(t);
    verifyEqual(t,t.TestData.stack.Heights,[s.PreferredHeight;second.PreferredHeight]);
    verifyEqual(t,t.TestData.scroll.MinimumHeights,s.PreferredHeight+second.PreferredHeight+11);
    firstBounds=getpixelposition(s.Panel); secondBounds=getpixelposition(second.Panel);
    verifyLessThanOrEqual(t,secondBounds(2)+secondBounds(4),firstBounds(2));
end
s.setCollapsed(true); settle(t); binding.flush(); settle(t);
verifyEqual(t,t.TestData.scroll.MinimumHeights,s.PreferredHeight+second.PreferredHeight+11);
delete(second); verifyFalse(t,isvalid(binding));
end

function testNewBuildersPreserveDefaultsAndCallbackWiring(t)
delete(t.TestData.section); called=0; key=@callback;
names={'play','playEnd','back','advance','increaseAmplitude','decreaseAmplitude','keyPress', ...
    'showEventsIntervals','processing_steps','saveEvent','gotoEvents','previousEvent','randomEvent', ...
    'nextEvent','flagEvent','addEvent','addInterval','removeInterval'};
callbacks=struct; for name=names, callbacks.(name{1})=key; end
settings=struct('fontsize',10,'spectrogram',struct('channel',2,'window',.2,'freq_low',4,'freq_step_size',2,'freq_high',250));
[nav,n]=ce.ui.neuroscope.buildNavigationSection(t.TestData.stack,settings,callbacks);
[events,e]=ce.ui.neuroscope.buildEventsSection(t.TestData.stack,settings,callbacks);
[spectral,p]=ce.ui.neuroscope.buildSpectrogramSection(t.TestData.stack,settings,key);
t.TestData.stack.Heights=[65 events.PreferredHeight spectral.PreferredHeight];
verifyEqual(t,n.increaseAmplitude.Position,[0.33 0.5 0.34 0.49]);
verifyEqual(t,n.back.Position,[0.17 0.01 0.15 0.98]);
verifyEqual(t,n.main,nav);
bindings={ce.ui.layout.bindSection(events,t.TestData.stack,t.TestData.scroll), ...
    ce.ui.layout.bindSection(spectral,t.TestData.stack,t.TestData.scroll)};
verifyEqual(t,p.spectrogramChannel.String,'2'); verifyEqual(t,p.freq_high.String,'250');
verifyEqual(t,e.eventCount.Enable,'off'); verifyEqual(t,e.flagCount.Enable,'off');
verifyEqual(t,n.play2.KeyPressFcn,key); verifyEqual(t,e.nextEvent.KeyPressFcn,key);
n.advance.Callback([],[]); e.nextEvent.Callback([],[]); p.freq_high.Callback([],[]);
verifyEqual(t,called,3);
t.TestData.figure.Position(3)=220; drawnow;
for k=1:numel(bindings), bindings{k}.flush(); end
events.setCollapsed(true); events.setCollapsed(false); drawnow;
verifyEqual(t,called,3,'Resizing must not run navigation or analysis callbacks.');
    function callback(~,~), called=called+1; end
end

function testAnalysisBuildersPreserveValuesAndCallbacks(t)
delete(t.TestData.section); called=0;
settings=struct('fontsize',10,'plotRMSnoise_apply_filter',3,'plotRMSnoise_lowerBand',20, ...
    'plotRMSnoise_higherBand',200,'instantaneousMetrics',struct('channel',2,'lowerBand',4,'higherBand',12), ...
    'audioGain',3,'audioChannels',[2 4]);
[a,csd]=ce.ui.neuroscope.buildCSDSection(t.TestData.stack,settings,@callback);
[b,rms]=ce.ui.neuroscope.buildRMSSection(t.TestData.stack,settings,@callback);
[c,instant]=ce.ui.neuroscope.buildInstantaneousSection(t.TestData.stack,settings,@callback);
[d,audio]=ce.ui.neuroscope.buildAudioSection(t.TestData.stack,settings,@callback);
sections={a,b,c,d}; bindings=cell(size(sections));
for k=1:4, bindings{k}=ce.ui.layout.bindSection(sections{k},t.TestData.stack,t.TestData.scroll); end
verifyEqual(t,rms.filter.Value,3); verifyEqual(t,rms.lowerBand.String,'20');
verifyEqual(t,instant.channel.String,'2'); verifyEqual(t,instant.higherBand.String,'12');
verifyEqual(t,audio.gain.Value,3); verifyEqual(t,audio.rightChannel.String,'4');
controls={csd,rms,instant,audio};
for k=1:4
    names=fieldnames(controls{k});
    for j=1:numel(names)
        h=controls{k}.(names{j});
        if isa(h,'matlab.ui.control.UIControl'), h.Callback(h,[]); end
    end
end
verifyEqual(t,called,15);
instant.showPhase.Value=1; instant.channel.String='draft';
for width=[600 220 330]
    t.TestData.figure.Position(3)=width; drawnow;
    for pass=1:2
        for k=1:4, bindings{k}.flush(); end
        drawnow;
    end
    expected=cellfun(@(s) s.PreferredHeight,sections);
    verifyEqual(t,t.TestData.stack.Heights,expected(:));
    verifyEqual(t,t.TestData.scroll.MinimumHeights,sum(expected)+21);
end
c.setCollapsed(true); bindings{3}.flush(); c.setCollapsed(false); bindings{3}.flush();
verifyEqual(t,instant.channel.String,'draft'); verifyEqual(t,instant.showPhase.Value,1);
verifyEqual(t,called,15,'Reflow and collapse must not invoke scientific or audio callbacks.');
    function callback(~,~), called=called+1; end
end

function testSpikeBuildersPreserveControlsAndCallbackContracts(t)
delete(t.TestData.section); called=0;
names={'toggleSpikes','showSpikesBelowTrace','setSpikesGroupColors','setSpikesYData', ...
    'showSpikeWaveforms','showSpikesPCAspace','showSpikeMatrix','reverseSpikeSorting', ...
    'toggleMetrics','defineGroupData','setGroupMetric','setSortingMetric','filterCellsByText', ...
    'keyPress','metricsButtons','tooglePopulationRate','showKilosort','showKlusta','showSpykingcircus'};
callbacks=struct; for name=names, callbacks.(name{1})=@callback; end
settings=struct('fontsize',10,'waveformsRelativeWidth',.2,'PCAspace_electrodeGroup',2, ...
    'populationRateWindow',.01,'populationRateSmoothing',3);
[a,spikes]=ce.ui.neuroscope.buildSpikesSection(t.TestData.stack,settings,callbacks);
[b,metrics]=ce.ui.neuroscope.buildMetricsSection(t.TestData.stack,settings,callbacks);
[c,selection]=ce.ui.neuroscope.buildCellSelectionSection(t.TestData.stack,settings,callbacks);
[d,population]=ce.ui.neuroscope.buildPopulationSection(t.TestData.stack,settings,callbacks);
[e,sorting]=ce.ui.neuroscope.buildSortingSection(t.TestData.stack,settings,callbacks);
sections={a,b,c,d,e}; bindings=cell(size(sections));
for k=1:5, bindings{k}=ce.ui.layout.bindSection(sections{k},t.TestData.stack,t.TestData.scroll); end
verifyEqual(t,spikes.waveformsRelativeWidth.String,'0.2'); verifyEqual(t,spikes.PCA_electrodeGroup.String,'2');
verifyEqual(t,population.populationRateSmoothing.String,'3');
verifyEqual(t,spikes.setSpikesGroupColors.Enable,'off'); verifyEqual(t,metrics.textFilter.Enable,'off');
verifyEqual(t,selection.none.String,'None'); verifyEqual(t,selection.metrics.KeyPressFcn,callbacks.keyPress);
verifyEqual(t,sorting.showKilosort.Callback,sorting.kilosortBelowTrace.Callback);
for item={spikes,metrics,selection,population,sorting}
    names=fieldnames(item{1});
    for k=1:numel(names)
        h=item{1}.(names{k});
        if isa(h,'matlab.ui.control.UIControl'), h.Callback(h,[]); end
    end
end
verifyEqual(t,called,27);
metrics.textFilter.String='.firingRate > 10';
for width=[220 330 600]
    t.TestData.figure.Position(3)=width; drawnow;
    for pass=1:2
        for k=1:5, bindings{k}.flush(); end
        drawnow;
    end
    heights=cellfun(@(section) section.PreferredHeight,sections);
    verifyEqual(t,t.TestData.stack.Heights,heights(:));
    verifyEqual(t,t.TestData.scroll.MinimumHeights,sum(heights)+26);
end
b.setCollapsed(true); bindings{2}.flush(); b.setCollapsed(false); bindings{2}.flush();
verifyEqual(t,metrics.textFilter.String,'.firingRate > 10'); verifyEqual(t,called,27);
    function callback(~,~), called=called+1; end
end

function testStatusStripWrapsAndPreservesEditableValues(t)
delete(t.TestData.section); called=0;
callbacks=struct('setTime',@callback,'setWindowsSize',@callback,'setScaling',@callback,'moveSlider',@callback,'keyPress',@callback);
bar=ce.ui.neuroscope.StatusStrip(t.TestData.stack,struct('fontsize',10,'windowDuration',1,'scalingFactor',50),callbacks);
binding=ce.ui.layout.bindSection(bar,t.TestData.stack);
c=bar.Controls; c.time.String='draft'; c.timeText.String='Time (s) 00:12:34.500'; c.scalingText.String='Scaling (range: 20 uV)';
t.TestData.figure.Position(3)=1300; drawnow; binding.flush(); wide=bar.PreferredHeight;
for width=[420 700 1300 420]
    t.TestData.figure.Position(3)=width; drawnow; binding.flush(); drawnow;
    verifyEqual(t,t.TestData.stack.Heights,bar.PreferredHeight);
    bounds=getpixelposition(bar.Panel);
    names=fieldnames(c); positions=zeros(numel(names),4);
    for k=1:numel(names)
        positions(k,:)=getpixelposition(c.(names{k}));
        verifyGreaterThanOrEqual(t,positions(k,1:2),[0 0]);
        verifyLessThanOrEqual(t,positions(k,1)+positions(k,3),bounds(3)+1);
        verifyLessThanOrEqual(t,positions(k,2)+positions(k,4),bounds(4)+1);
    end
    for a=1:size(positions,1)
        for b=a+1:size(positions,1)
            overlap=min(positions(a,1:2)+positions(a,3:4),positions(b,1:2)+positions(b,3:4))-max(positions(a,1:2),positions(b,1:2));
            verifyFalse(t,all(overlap>0),'Status controls must not overlap.');
        end
    end
end
verifyGreaterThan(t,bar.PreferredHeight,wide); verifyEqual(t,c.time.String,'draft'); verifyEqual(t,called,0);
c.performance.String='A long status message'; verifyEqual(t,c.performance.TooltipString,c.performance.String);
c.time.Callback([],[]); c.windowsSize.Callback([],[]); c.scaling.Callback([],[]); c.slider.Callback([],[]); verifyEqual(t,called,4);
delete(bar); verifyFalse(t,isvalid(binding));
    function callback(~,~), called=called+1; end
end

function testStatesAndBehaviorBuildersKeepNavigationCallbacks(t)
delete(t.TestData.section); called=0;
names={'setStatesData','showStates','previousStates','nextStates','gotoState','setBehaviorData','showBehavior', ...
    'previousBehavior','nextBehavior','showBehaviorBelowTrace','plotBehaviorLinearized','showTrials','previousTrial','nextTrial','gotoTrial','keyPress'};
callbacks=struct; for name=names, callbacks.(name{1})=@callback; end
[a,states]=ce.ui.neuroscope.buildStatesSection(t.TestData.stack,struct('fontsize',10),callbacks);
[b,behavior]=ce.ui.neuroscope.buildBehaviorSection(t.TestData.stack,struct('fontsize',10),callbacks);
bindings={ce.ui.layout.bindSection(a,t.TestData.stack,t.TestData.scroll),ce.ui.layout.bindSection(b,t.TestData.stack,t.TestData.scroll)};
verifyEqual(t,states.statesCount.Enable,'off'); verifyEqual(t,behavior.trialCount.Enable,'off');
verifyEqual(t,behavior.nextBehavior.BusyAction,'cancel'); verifyEqual(t,states.nextStates.KeyPressFcn,callbacks.keyPress);
for item={states,behavior}
    for name=fieldnames(item{1})'
        h=item{1}.(name{1});
        if isa(h,'matlab.ui.control.UIControl') && isa(h.Callback,'function_handle'), h.Callback(h,[]); end
    end
end
verifyEqual(t,called,15); states.statesNumber.String='draft'; behavior.trialNumber.String='2';
t.TestData.figure.Position(3)=220; drawnow;
for k=1:2, bindings{k}.flush(); end
a.setCollapsed(true); bindings{1}.flush(); a.setCollapsed(false); bindings{1}.flush();
verifyEqual(t,states.statesNumber.String,'draft'); verifyEqual(t,behavior.trialNumber.String,'2'); verifyEqual(t,called,15);
    function callback(~,~), called=called+1; end
end

function testGeneralActionsAndMultilineNotes(t)
delete(t.TestData.section); called=0;
names={'buttonsElectrodeGroups','buttonsChannelTags','showTimeseriesBelowTrace','editIntanMeta','plotTimeSeries','keyPress'};
callbacks=struct; for name=names, callbacks.(name{1})=@callback; end
settings=struct('fontsize',10);
[a,channels]=ce.ui.neuroscope.buildChannelActions(t.TestData.stack,settings,callbacks);
[b,tags]=ce.ui.neuroscope.buildTagActions(t.TestData.stack,settings,callbacks);
[c,notes]=ce.ui.neuroscope.buildNotesSection(t.TestData.stack,settings,@callback);
[d,raw]=ce.ui.neuroscope.buildRawTimeseriesActions(t.TestData.stack,settings,callbacks);
[e,series]=ce.ui.neuroscope.buildTimeseriesActions(t.TestData.stack,settings,callbacks);
sections={a,b,c,d,e}; bindings=cell(size(sections));
for k=1:5, bindings{k}=ce.ui.layout.bindSection(sections{k},t.TestData.stack,t.TestData.scroll); end
verifyEqual(t,channels.none.String,'None'); verifyEqual(t,tags.remove.String,'Delete tag(s)');
verifyEqual(t,notes.text.Max,200); verifyEqual(t,raw.metadata.KeyPressFcn,callbacks.keyPress);
notes.text.String={'Unsaved first line';'Second line'}; height=c.PreferredHeight;
c.setFontSize(16); bindings{3}.flush(); verifyGreaterThan(t,c.PreferredHeight,height);
c.setCollapsed(true); bindings{3}.flush(); c.setCollapsed(false); bindings{3}.flush();
for width=[220 330]
    t.TestData.figure.Position(3)=width; drawnow;
    for pass=1:2
        for k=1:5, bindings{k}.flush(); end
        drawnow;
    end
    heights=cellfun(@(section) section.PreferredHeight,sections);
    verifyEqual(t,t.TestData.stack.Heights,heights(:));
end
verifyEqual(t,notes.text.String,{'Unsaved first line';'Second line'}); verifyEqual(t,called,0);
verifyError(t,@() c.addTextArea('invalid',0),'MATLAB:expectedPositive');
for item={channels,tags,notes,raw,series}
    for name=fieldnames(item{1})'
        h=item{1}.(name{1});
        if isa(h,'matlab.ui.control.UIControl'), h.Callback(h,[]); end
    end
end
verifyEqual(t,called,9);
    function callback(~,~), called=called+1; end
end
