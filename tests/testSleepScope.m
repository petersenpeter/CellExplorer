function tests = testSleepScope
%TESTSLEEPSCOPE The controls of SleepScope, driven without showing its window.
% A ten minute recording of four channels with states scored by hand: seconds
% 1-200 WAKE, 201-400 NREM, 401-600 REM. Keys go to the key function of the
% window, clicks to its mouse function with the pointer placed first.
tests = functiontests(localfunctions);
end

function setupOnce(t)
root = fileparts(fileparts(mfilename('fullpath')));
t.TestData.path = path;
addpath(root,genpath(fullfile(root,'calc_CellMetrics')));
folder = tempname;
mkdir(folder);
stream = RandStream('mt19937ar','Seed',11);
file = fopen(fullfile(folder,'night.lfp'),'w');
fwrite(file,int16(500*randn(stream,4,600*1250)),'int16');
fclose(file);
session.general = struct('name','night','basePath',folder);
session.extracellular = struct('nChannels',4,'sr',20000,'srLfp',1250,'nElectrodeGroups',1, ...
    'electrodeGroups',struct('channels',{{1:4}}));
t.TestData.session = session;
t.TestData.statesFile = fullfile(folder,'night.SleepState.states.mat');
SleepState.idx = struct('states',repelem([1;3;5],200),'timestamps',(1:600)','statenames',{{'WAKE','','NREM','','REM'}});
SleepState.ints = struct('WAKEstate',[1 200],'NREMstate',[201 400],'REMstate',[401 600]);
t.TestData.SleepState = SleepState;
save(t.TestData.statesFile,'SleepState');
% Other data of the session, as CellExplorer keeps it
temperature.timestamps = (0.05:0.1:599.95)'; temperature.data = 30 + temperature.timestamps/600; %ten samples in each second
save(fullfile(folder,'night.temperature.timeseries.mat'),'temperature');
ripples.timestamps = [100.2 100.3; 100.7 100.8; 250.1 250.2]; ripples.peaks = [100.25; 100.75; 250.15];
save(fullfile(folder,'night.ripples.events.mat'),'ripples');
spikes.times = {[10.2; 10.4; 300.5],[10.6; 300.1]}; spikes.numcells = 2;
save(fullfile(folder,'night.spikes.cellinfo.mat'),'spikes');
cooling.timestamps = [50 150; 400 450];
save(fullfile(folder,'night.cooling.manipulation.mat'),'cooling');
UpDown.ints = struct('UPstate',[10 20; 30 40],'DOWNstate',[20 30]);
save(fullfile(folder,'night.UpDown.states.mat'),'UpDown');
evalc('SleepScope(session,''channels'',[1 2],''motion'',''none'',''showGUI'',false)'); %spectrograms, once
end

function teardownOnce(t)
close all hidden
rmdir(t.TestData.session.general.basePath,'s');
path(t.TestData.path);
end

function setup(t)
SleepState = t.TestData.SleepState; %#ok<NASGU>
save(t.TestData.statesFile,'SleepState');
evalc('SleepScope(t.TestData.session)');
t.TestData.fig = findall(groot,'Type','figure','Tag','StateEditorMaster');
assert(isscalar(t.TestData.fig));
end

function teardown(~)
delete(findall(groot,'Type','figure'));
end

% ---------------------------------------------------------------------------

function testAStateIsAddedWithTwoClicksAndCanBeUndone(t)
fig = t.TestData.fig;
before = guidata(fig); before = before.States;
% Second k of the spectrogram starts at time k-1: seconds 2 to 201 are WAKE
verifyEqual(t,before(:)',[0 ones(1,200) 3*ones(1,200) 5*ones(1,198)]);
key(fig,'3');
click(fig,100.2,'main');
FO = guidata(fig);
verifyEqual(t,FO.currAction,'Add'); verifyNotEmpty(t,FO.startLine); verifyEqual(t,FO.States,before);
click(fig,160.7,'main');
FO = guidata(fig);
expected = before; expected(101:162) = 3;
verifyEqual(t,FO.States,expected);
verifyEqual(t,FO.currAction,'Browse'); verifyEmpty(t,FO.startLine); verifyEqual(t,FO.madeChanges,1);
% Undo gives back the states themselves, not only their colours; redo the edit
key(fig,'u'); FO = guidata(fig); verifyEqual(t,FO.States,before);
key(fig,'y'); FO = guidata(fig); verifyEqual(t,FO.States,expected);
key(fig,'y'); FO = guidata(fig); verifyEqual(t,FO.States,expected);
key(fig,'u'); key(fig,'u'); FO = guidata(fig); verifyEqual(t,FO.States,before);
% 0 removes states, the bounds in either order
key(fig,'0'); click(fig,50,'main'); click(fig,20,'main');
FO = guidata(fig); expected = before; expected(21:51) = 0;
verifyEqual(t,FO.States,expected);
% A new edit after an undo: what was undone can no longer be redone
key(fig,'u'); key(fig,'5'); click(fig,10,'main'); click(fig,12,'main'); key(fig,'y');
FO = guidata(fig); expected = before; expected(11:13) = 5;
verifyEqual(t,FO.States,expected);
end

function testAnAdditionIsCancelledWithoutATrace(t)
fig = t.TestData.fig;
before = guidata(fig);
key(fig,'1'); click(fig,300,'main'); key(fig,'c');
FO = guidata(fig);
verifyEqual(t,FO.currAction,'Browse'); verifyEmpty(t,FO.startLine); verifyEmpty(t,FO.startLocation);
verifyEqual(t,FO.States,before.States); verifyEqual(t,FO.madeChanges,0);
verifyEmpty(t,findall(fig,'Tag','stateBound'));
% The next addition starts anew
key(fig,'1'); click(fig,310,'main');
FO = guidata(fig); verifyEqual(t,FO.startLocation,310,'AbsTol',0.5);
% Keys with Cmd or Ctrl are the system's
key(fig,'c',{'command'});
FO = guidata(fig); verifyEqual(t,FO.currAction,'Add');
end

function testAClickInTheStateBarSelectsTheEpochUnderIt(t)
fig = t.TestData.fig;
click(fig,300,'states');
FO = guidata(fig);
verifyEqual(t,FO.currAction,'ResetState'); verifyEqual(t,FO.spanToReset,[202 401]);
key(fig,'5');
FO = guidata(fig);
verifyEqual(t,FO.States(:)',[0 ones(1,200) 5*ones(1,398)]); verifyEqual(t,FO.currAction,'Browse');
key(fig,'u'); FO = guidata(fig); verifyEqual(t,nnz(FO.States == 3),200);
% The first second of an epoch belongs to it, and the first second of the recording is no error
click(fig,201.2,'states'); FO = guidata(fig); verifyEqual(t,FO.spanToReset,[202 401]);
key(fig,'x'); FO = guidata(fig); verifyEqual(t,FO.currAction,'Browse'); verifyEqual(t,nnz(FO.States == 3),200);
click(fig,0.2,'states'); FO = guidata(fig); verifyEqual(t,FO.spanToReset,[1 1]);
key(fig,'1'); FO = guidata(fig); verifyEqual(t,FO.States(1),1);
% While a state is being added, a click there is a bound of it
key(fig,'3'); click(fig,500,'states'); FO = guidata(fig);
verifyEqual(t,FO.currAction,'Add'); verifyNotEmpty(t,FO.startLine);
end

function testTheViewKeepsItsWidthAtTheEndsOfTheRecording(t)
fig = t.TestData.fig;
FO = guidata(fig);
verifyEqual(t,FO.lims,[0 598]); verifyEqual(t,view(fig),[0 598]);
type(fig,FO.xlimbox,'100'); verifyEqual(t,view(fig),[249 349]);
type(fig,FO.gotosecondbox,'590'); verifyEqual(t,view(fig),[498 598]);
for repeat = 1:4, key(fig,'rightarrow'); end
verifyEqual(t,view(fig),[498 598]);
press(fig,FO.rightScreenOver); verifyEqual(t,view(fig),[498 598]);
type(fig,FO.gotosecondbox,'5'); verifyEqual(t,view(fig),[0 100]);
for repeat = 1:4, key(fig,'leftarrow'); end
verifyEqual(t,view(fig),[0 100]);
press(fig,FO.leftScreenOver); verifyEqual(t,view(fig),[0 100]);
key(fig,'rightarrow'); verifyEqual(t,view(fig),[15 115]);
% The scrollbar under the plots shows where the view is, and moves it
FO = guidata(fig);
verifyEqual(t,{char(get(FO.viewSlider,'Enable')),get(FO.viewSlider,'Min'),get(FO.viewSlider,'Max'),get(FO.viewSlider,'Value')},{'on',0,498,15});
set(FO.viewSlider,'Value',200); press(fig,FO.viewSlider); verifyEqual(t,view(fig),[200 300]);
set(FO.viewSlider,'Value',15); press(fig,FO.viewSlider); verifyEqual(t,view(fig),[15 115]);
% What is not a number changes nothing
type(fig,FO.gotosecondbox,'soon'); verifyEqual(t,view(fig),[15 115]);
type(fig,FO.xlimbox,'wide'); verifyEqual(t,view(fig),[15 115]);
FO = guidata(fig); verifyEqual(t,get(FO.xlimbox,'String'),'100');
% A click centers; zooming and the wheel act around the pointer
click(fig,90,'main'); verifyEqual(t,view(fig),[40 140],'AbsTol',1e-6);
key(fig,'z'); click(fig,90,'main'); verifyEqual(t,view(fig),[52.5 127.5],'AbsTol',1e-6);
key(fig,'z'); FO = guidata(fig); verifyEqual(t,FO.currAction,'Browse');
scroll(fig,90,1); verifyEqual(t,diff(view(fig)),93.75,'AbsTol',1e-6);
key(fig,'r'); verifyEqual(t,view(fig),[0 598]);
FO = guidata(fig); verifyEqual(t,char(get(FO.viewSlider,'Enable')),'off'); %the whole recording: nothing to scroll
% Every panel shows the same time
FO = guidata(fig);
verifyEqual(t,get(FO.sax{2},'XLim'),[0 598]); verifyEqual(t,get(FO.max,'XLim'),[0 598]); verifyEqual(t,get(FO.lax,'XLim'),[0 598]);
end

function testColourLimitsAndFrequenciesChangeOnEverySpectrogram(t)
fig = t.TestData.fig;
FO = guidata(fig);
before = [caxis(FO.sax{1});caxis(FO.sax{2})];
key(fig,'uparrow');
verifyEqual(t,[caxis(FO.sax{1});caxis(FO.sax{2})],before-0.1,'AbsTol',1e-9);
key(fig,'downarrow'); key(fig,'downarrow');
verifyEqual(t,[caxis(FO.sax{1});caxis(FO.sax{2})],before+0.1,'AbsTol',1e-9);
key(fig,'f'); key(fig,'uparrow');
FO = guidata(fig);
verifyEqual(t,FO.maxFreq,50); verifyEqual(t,max(get(FO.sax{2},'YLim')),50);
verifyEqual(t,[caxis(FO.sax{1});caxis(FO.sax{2})],before+0.1,'AbsTol',1e-9);
key(fig,'f'); FO = guidata(fig); verifyEqual(t,FO.currAction,'Browse');
end

function testEventsAreAddedVisitedDeletedAndSaved(t)
fig = t.TestData.fig;
FO = guidata(fig);
% Choosing a number before any event exists is no error, and without a number none is added
choose(fig,FO.eventDisp,1); key(fig,'e');
FO = guidata(fig); verifyEqual(t,FO.currAction,'Browse'); verifyEqual(t,FO.eventNum,0);
choose(fig,FO.eventDisp,3);
key(fig,'e'); click(fig,120,'main');
key(fig,'e'); click(fig,300,'main');
FO = guidata(fig);
verifyEqual(t,FO.Events,[2 120; 2 300],'AbsTol',0.5); verifyEqual(t,FO.currAction,'Browse');
verifyEqual(t,numel(findall(fig,'Tag','event')),2*5); %two events in five panels
labels = get(FO.eventDisp,'String');
verifyEqual(t,labels{3},'2 (2 events)');
% N and P go from event to event, from where the view is
type(fig,FO.xlimbox,'100'); type(fig,FO.gotosecondbox,'50');
key(fig,'n'); verifyEqual(t,mean(view(fig)),120,'AbsTol',0.5);
key(fig,'n'); verifyEqual(t,mean(view(fig)),300,'AbsTol',0.5);
key(fig,'n'); verifyEqual(t,mean(view(fig)),300,'AbsTol',0.5);
key(fig,'p'); verifyEqual(t,mean(view(fig)),120,'AbsTol',0.5);
% D and a click on an event delete it; a click elsewhere does not
key(fig,'d'); click(fig,150,'main');
FO = guidata(fig); verifySize(t,FO.Events,[2 2]); verifyEqual(t,FO.currAction,'DeleteEvent');
click(fig,120.3,'main');
FO = guidata(fig); verifyEqual(t,FO.Events,[2 300],'AbsTol',0.5); verifyEqual(t,FO.currAction,'Browse');
% Events are saved with the states and are there when the session is opened again
key(fig,'s');
FO = guidata(fig); verifyEqual(t,FO.madeChanges,0);
stored = load(t.TestData.statesFile);
verifyEqual(t,stored.SleepState.events,[2 300],'AbsTol',0.5);
delete(fig); evalc('SleepScope(t.TestData.session)');
fig = findall(groot,'Type','figure','Tag','StateEditorMaster');
FO = guidata(fig); verifyEqual(t,FO.Events,[2 300],'AbsTol',0.5);
end

function testSavingNamesTheStatesThatAreUsedAndLeavesNoGap(t)
fig = t.TestData.fig;
key(fig,'2'); click(fig,10,'main'); click(fig,20,'main');
key(fig,'4'); click(fig,590,'main'); click(fig,597.9,'main');
key(fig,'s');
FO = guidata(fig);
verifyEqual(t,FO.madeChanges,0); verifySubstring(t,get(fig,'Name'),'Saved to night.SleepState.states.mat');
stored = load(t.TestData.statesFile); saved = stored.SleepState;
verifyEqual(t,saved.idx.statenames,{'WAKE','DROWSY','NREM','INTERMEDIATE','REM'});
verifyEqual(t,saved.ints.DROWSYstate,[10 20]); verifyEqual(t,saved.ints.INTERMEDIATEstate,[590 600]);
verifyEqual(t,saved.ints.WAKEstate,[1 9; 21 200]); verifyEqual(t,saved.ints.REMstate,[401 589]);
verifyFalse(t,any(isnan(saved.idx.states))); verifyEqual(t,saved.idx.timestamps,(1:600)');
verifyTrue(t,isfield(saved.detectorinfo,'LastManualUpdate')); verifyTrue(t,isfield(saved,'episodes'));
% Opened again, the states are those that were saved
delete(fig); evalc('SleepScope(t.TestData.session)');
fig = findall(groot,'Type','figure','Tag','StateEditorMaster');
again = guidata(fig);
verifyEqual(t,again.States(:),FO.States(:));
end

function testTheLfpPanelFollowsClicksAndKeepsTheViewOfTheSpectrograms(t)
fig = t.TestData.fig;
FO = guidata(fig);
% The LFP is shown from the start, around the middle of the view
verifyNotEmpty(t,get(FO.Eplot{1},'XData')); verifyEqual(t,get(FO.updateEegOnClickCheckbox,'Value'),1);
verifyEqual(t,get(FO.eax{2},'XLim'),[298 300]); verifyEqual(t,get(FO.eegDisplayWidthBox,'String'),'2');
set(FO.updateEegOnClickCheckbox,'Value',0); press(fig,FO.updateEegOnClickCheckbox);
verifyEmpty(t,get(FO.Eplot{1},'XData'));
set(FO.updateEegOnClickCheckbox,'Value',1); press(fig,FO.updateEegOnClickCheckbox);
FO = guidata(fig);
verifyNotEmpty(t,get(FO.Eplot{1},'XData'));
type(fig,FO.xlimbox,'100'); type(fig,FO.gotosecondbox,'300');
verifyEqual(t,get(FO.eax{1},'XLim'),[299 301]);
% A click in the LFP centers it there; the spectrograms keep their width
click(fig,300.6,'lfp');
FO = guidata(fig);
verifyEqual(t,mean(get(FO.eax{1},'XLim')),300.6,'AbsTol',0.01); verifyEqual(t,diff(get(FO.eax{2},'XLim')),2,'AbsTol',1e-9);
verifyEqual(t,view(fig),[250.6 350.6],'AbsTol',0.01);
% Arrows move both; = and - and the wheel change the time shown in the LFP
key(fig,'leftarrow'); verifyEqual(t,mean(get(FO.eax{1},'XLim')),285.6,'AbsTol',0.01);
key(fig,'equal'); FO = guidata(fig); verifyEqual(t,FO.eegDisplaySeconds,2.5); verifyEqual(t,get(FO.eegDisplayWidthBox,'String'),'2.5');
key(fig,'hyphen'); key(fig,'hyphen'); FO = guidata(fig); verifyEqual(t,FO.eegDisplaySeconds,1.75);
scroll(fig,285.6,1,'lfp'); FO = guidata(fig); verifyEqual(t,FO.eegDisplaySeconds,2);
type(fig,FO.eegDisplayWidthBox,'much'); FO = guidata(fig); verifyEqual(t,FO.eegDisplaySeconds,2);
type(fig,FO.eegDisplayWidthBox,'500'); FO = guidata(fig); verifyEqual(t,FO.eegDisplaySeconds,60);
% A state can be bounded in the LFP, to a fraction of a second on screen
type(fig,FO.eegDisplayWidthBox,'2');
key(fig,'1'); click(fig,285.1,'lfp'); click(fig,286.4,'lfp');
FO = guidata(fig); verifyEqual(t,FO.States(285:288)',[3 1 1 3]);
% The LFP shown can be exported, and unchecking the box clears it
press(fig,FO.saveEEGButton);
exported = load(fullfile(t.TestData.session.general.basePath,'night.RawEEG.eegstates.mat'));
verifySize(t,exported.RawEegData.data,[1 2]); verifyNotEmpty(t,exported.RawEegData.data{1});
verifyEqual(t,exported.RawEegData.channels,[0;1]);
delete(fullfile(t.TestData.session.general.basePath,'night.RawEEG.eegstates.mat'));
set(FO.updateEegOnClickCheckbox,'Value',0); press(fig,FO.updateEegOnClickCheckbox);
verifyEmpty(t,get(FO.Eplot{2},'YData'));
end

function testThePanelOnTheLeftDoesWhatTheKeysDo(t)
fig = t.TestData.fig;
FO = guidata(fig);
% One panel of fixed width on the left holds every control; the plots take the rest
verifyEqual(t,get(fig,'MenuBar'),'none'); verifyEmpty(t,findall(fig,'Type','uitoolbar'));
window = getpixelposition(fig); left = getpixelposition(FO.leftPanel); plots = getpixelposition(FO.plotPanel);
bar = getpixelposition(FO.bottomBar);
verifyEqual(t,left([1 3 4]),[1 270 window(4)]); verifyEqual(t,plots,[271 27 window(3)-270 window(4)-26]); verifyEqual(t,bar,[271 1 window(3)-270 26]);
controls = findall(fig,'Type','uicontrol');
verifyTrue(t,all(arrayfun(@(control) any(ancestor(control,'uipanel','toplevel') == [FO.leftPanel FO.bottomBar]),controls)));
% Navigation comes first; the time and the lengths of the views are in the bar under the plots
groups = findall(FO.leftPanel,'Type','uipanel','-not','Title','');
tops = arrayfun(@(group) sum(getpixelposition(group,true)*[0;1;0;1]),groups); [~,highest] = max(tops);
verifyEqual(t,get(groups(highest),'Title'),'Navigation');
verifyEqual(t,ancestor(FO.xlimbox,'uipanel','toplevel'),FO.bottomBar); verifyEqual(t,ancestor(FO.eegDisplayWidthBox,'uipanel','toplevel'),FO.bottomBar);
buttons = findall(fig,'Type','uicontrol','Style','pushbutton'); toggles = findall(fig,'Type','uicontrol','Style','togglebutton');
verifyEqual(t,[numel(buttons) numel(toggles)],[23 9]);
verifyTrue(t,all(arrayfun(@(control) ~isempty(get(control,'Tooltip')),[buttons;toggles])));
verifyEqual(t,get(FO.actionDisp,'String'),'Browse');
% A state button starts adding that state and stays pressed meanwhile
button(fig,'3 NREM');
FO = guidata(fig);
verifyEqual(t,{FO.currAction,FO.currentState},{'Add',3});
verifyEqual(t,pressed(FO.controls.states),[0 0 1 0 0 0]);
verifyEqual(t,get(FO.actionDisp,'String'),'Add state 3: click its two bounds');
click(fig,30,'main'); click(fig,40,'main');
FO = guidata(fig);
verifyEqual(t,nnz(FO.States(1:100) == 3),11); verifyEqual(t,pressed(FO.controls.states),[0 0 0 0 0 0]);
button(fig,'Undo'); FO = guidata(fig); verifyEqual(t,nnz(FO.States(1:100) == 3),0);
button(fig,'Redo'); FO = guidata(fig); verifyEqual(t,nnz(FO.States(1:100) == 3),11);
button(fig,'0 Erase'); FO = guidata(fig); verifyEqual(t,{FO.currAction,FO.currentState},{'Add',0}); verifyEqual(t,pressed(FO.controls.states),[0 0 0 0 0 1]);
button(fig,'Zoom'); FO = guidata(fig); verifyEqual(t,FO.currAction,'Zoom'); verifyEqual(t,pressed(FO.controls.zoom),1);
button(fig,'Cancel'); FO = guidata(fig); verifyEqual(t,FO.currAction,'Browse'); verifyEqual(t,pressed(FO.controls.zoom),0);
tip(fig,'Show higher frequencies'); FO = guidata(fig); verifyEqual(t,FO.maxFreq,50);
tip(fig,'Show fewer frequencies'); FO = guidata(fig); verifyEqual(t,FO.maxFreq,40);
before = [caxis(FO.sax{1});caxis(FO.sax{2})]; tip(fig,'Brighter spectrogram 2');
verifyEqual(t,[caxis(FO.sax{1});caxis(FO.sax{2})],before-[0 0;0.1 0.1],'AbsTol',1e-9);
type(fig,FO.xlimbox,'100'); button(fig,'>'); verifyEqual(t,view(fig),[264 364]); button(fig,'All'); verifyEqual(t,view(fig),[0 598]);
% An epoch selected in the state bar takes the state of the button pressed next
click(fig,500,'states'); FO = guidata(fig); verifyEqual(t,get(FO.actionDisp,'String'),'Epoch selected: choose its state (0-5)');
button(fig,'1 Wake');
FO = guidata(fig); verifyEqual(t,nnz(FO.States == 5),0); verifyEqual(t,FO.currAction,'Browse');
button(fig,'Save'); FO = guidata(fig); verifyEqual(t,FO.madeChanges,0);
button(fig,'Help'); verifyNotEmpty(t,findall(groot,'Type','figure','Tag','SleepScopeHelp'));
button(fig,'Help'); verifySize(t,findall(groot,'Type','figure','Tag','SleepScopeHelp'),[1 1]);
% When the window changes its size the panel keeps its width
set(fig,'Units','pixels','Position',[40 40 1100 700]); drawnow; set(fig,'Units','normalized');
left = getpixelposition(FO.leftPanel); plots = getpixelposition(FO.plotPanel);
verifyEqual(t,[left(3) plots(1) plots(3)],[270 271 830]);
click(fig,300,'main'); FO = guidata(fig); verifyEqual(t,FO.clickPoint,300,'AbsTol',1e-6);
end

function testTheActiveTimeIsMarkedInEveryPanel(t)
fig = t.TestData.fig;
FO = guidata(fig);
% A line in the state bar, each spectrogram, the motion panel and each LFP panel
marked = arrayfun(@(line) ancestor(line,'axes'),FO.timeLines);
verifyEqual(t,sort(double(unique(marked))),sort(double([FO.lax,FO.sax{:},FO.max,FO.eax{:}])));
verifyEqual(t,unique(arrayfun(@(line) get(line,'Value'),FO.timeLines)),299); %the middle of the view at the start
click(fig,90.4,'main');
FO = guidata(fig);
verifyEqual(t,unique(arrayfun(@(line) get(line,'Value'),FO.timeLines)),90.4,'AbsTol',1e-6);
verifySubstring(t,get(FO.timeLabelLine,'Label'),'(0:01:30)');
% The bar under the plots says it too, as a clock and in seconds
verifyEqual(t,get(FO.timeDisp,'String'),'0:01:30'); verifyEqual(t,str2double(get(FO.gotosecondbox,'String')),90.4,'AbsTol',1e-3);
% Without the LFP the mark follows the clicks as well
set(FO.updateEegOnClickCheckbox,'Value',0); press(fig,FO.updateEegOnClickCheckbox);
click(fig,3725,'states'); click(fig,410,'main');
FO = guidata(fig);
verifyEqual(t,unique(arrayfun(@(line) get(line,'Value'),FO.timeLines)),410,'AbsTol',1e-6);
verifySubstring(t,get(FO.timeLabelLine,'Label'),'(0:06:50)');
end

function testAnotherChannelIsShownWhenItsNumberIsTyped(t)
fig = t.TestData.fig;
session = t.TestData.session;
cacheFile = fullfile(session.general.basePath,'night.eegstates.mat');
FO = guidata(fig);
verifyEqual(t,{get(FO.channelBox{1},'String'),get(FO.channelBox{2},'String')},{'1','2'});
before = get(FO.iSpec{2},'CData');
type(fig,FO.channelBox{2},'4');
FO = guidata(fig);
verifyEqual(t,FO.Chs(:)',[1 4]); verifyEqual(t,get(FO.eegChLabel{2},'String'),'Ch 4');
verifyNotEqual(t,get(FO.iSpec{2},'CData'),before); verifySize(t,get(FO.iSpec{2},'CData'),size(before));
% The LFP panel shows that channel, and the next start finds it in the cache
lfp = ce.lfp.load(session,4); shown = getappdata(fig,'eeg');
verifyEqual(t,shown{2},single(lfp.data(1:FO.downsample:end))');
cache = load(cacheFile);
verifyEqual(t,cache.StateInfo.channels,[1 4]); verifyEqual(t,cache.StateInfo.Chs,[0 3]);
verifyEqual(t,cache.StateInfo.fspec{2}.info.channel,4);
% The same channel in the other spectrogram gives the same spectrogram
type(fig,FO.channelBox{1},'4');
cache = load(cacheFile);
verifyEqual(t,cache.StateInfo.fspec{1}.spec,cache.StateInfo.fspec{2}.spec);
% What is not a channel of the recording changes nothing
type(fig,FO.channelBox{1},'9'); type(fig,FO.channelBox{2},'two');
FO = guidata(fig);
verifyEqual(t,FO.Chs(:)',[4 4]); verifyEqual(t,{get(FO.channelBox{1},'String'),get(FO.channelBox{2},'String')},{'4','4'});
evalc('SleepScope(session,''channels'',[1 2],''motion'',''none'',''showGUI'',false)'); %as the other tests expect
end

function testASpectrogramCanBeHiddenAndTheOthersTakeItsRoom(t)
fig = t.TestData.fig;
FO = guidata(fig);
both = get(FO.sax{1},'Position');
set(FO.viewBox{2},'Value',0); press(fig,FO.viewBox{2});
FO = guidata(fig);
verifyEqual(t,FO.viewShown,[true false]);
alone = get(FO.sax{1},'Position'); hidden = get(FO.sax{2},'Position');
verifyGreaterThan(t,alone(4),1.9*both(4)); verifyGreaterThan(t,hidden(1),1); %out of sight
verifySize(t,FO.yplotLFPLims,[1 2]);
lfp = get(FO.eax{1},'Position'); verifyEqual(t,FO.yplotLFPLims,[lfp(2) lfp(2)+lfp(4)],'AbsTol',1e-9);
% The mouse still works on what is shown
key(fig,'3'); click(fig,100,'main'); click(fig,110,'main');
FO = guidata(fig); verifyEqual(t,nnz(FO.States(1:150) == 3),11);
% The last spectrogram cannot be hidden
set(FO.viewBox{1},'Value',0); press(fig,FO.viewBox{1});
FO = guidata(fig); verifyEqual(t,FO.viewShown,[true false]); verifyEqual(t,get(FO.viewBox{1},'Value'),1);
set(FO.viewBox{2},'Value',1); press(fig,FO.viewBox{2});
FO = guidata(fig);
verifyEqual(t,get(FO.sax{1},'Position'),both,'AbsTol',1e-9); verifyEqual(t,FO.viewShown,[true true]);
end

function testTheOverviewOfTheChannelsHelpsToPickOne(t)
fig = t.TestData.fig;
session = t.TestData.session;
spectra = ce.lfp.channelSpectra(session,'windows',10);
verifyEqual(t,spectra.channels,1:4); verifySize(t,spectra.power,[numel(spectra.freqs) 4]);
verifyTrue(t,all(spectra.freqs > 0 & spectra.freqs <= 100)); verifyEqual(t,spectra.freqs(2)-spectra.freqs(1),0.25,'AbsTol',1e-9);
verifySize(t,spectra.windows,[10 2]); verifyEqual(t,spectra.windows([1 end]),[0 600],'AbsTol',1e-9);
for name = {'delta','theta','thetaRatio','slope'}
    verifySize(t,spectra.(name{1}),[1 4],name{1}); verifyTrue(t,all(isfinite(spectra.(name{1}))),name{1});
end
verifyLessThan(t,abs(spectra.slope),0.3); %the recording of the test is white noise
% Power of a sine at 7 Hz in one channel shows as theta there, and nowhere else
folder = tempname; mkdir(folder); remove = onCleanup(@() rmdir(folder,'s'));
data = int16(50*randn(RandStream('mt19937ar','Seed',3),3,60*1250));
data(2,:) = data(2,:) + int16(400*sin(2*pi*7*(0:60*1250-1)/1250));
file = fopen(fullfile(folder,'sine.lfp'),'w'); fwrite(file,data,'int16'); fclose(file);
other.general = struct('name','sine','basePath',folder);
other.extracellular = struct('nChannels',3,'sr',20000,'srLfp',1250);
sine = ce.lfp.channelSpectra(other);
verifyGreaterThan(t,sine.theta(2),100*sine.theta([1 3])); verifyGreaterThan(t,sine.thetaRatio(2),3*sine.thetaRatio([1 3]));
verifyEqual(t,ce.lfp.channelSpectra(other,'channels',[3 1]).channels,[3 1]);
% 'Pick' shows the three measures of every channel; a click there picks a channel
tip(fig,'Delta power, theta power and spectrum slope');
overview = findall(groot,'Type','figure','Tag','SleepScopeChannels');
verifySize(t,overview,[1 1]);
panels = findall(overview,'Type','axes'); verifySize(t,panels,[3 1]);
verifyEqual(t,cellfun(@(label) get(label,'String'),get(panels,'YLabel'),'UniformOutput',false), ...
    {'Slope of the spectrum, 4-90 Hz';'Theta power, 5-10 Hz (dB)';'Delta power, 1-4 Hz (dB)'});
pick = get(panels(1),'ButtonDownFcn');
evalc('pick(panels(1),[])');
FO = guidata(fig);
verifyTrue(t,ismember(FO.Chs(1),1:4)); verifyEqual(t,get(FO.channelBox{1},'String'),int2str(FO.Chs(1)));
verifySize(t,findall(groot,'Type','figure','Tag','SleepScopeChannels'),[1 1]);
evalc('SleepScope(session,''channels'',[1 2],''motion'',''none'',''showGUI'',false)'); %as the other tests expect
end

function testOtherSignalsOfTheSessionAreShownAsTraces(t)
fig = t.TestData.fig;
FO = guidata(fig);
% What the session has, found as NeuroScope2 finds it; the sleep states themselves are in the state bar
verifyEqual(t,FO.traceNames,{'Theta/delta ratio','timeseries: temperature','events: ripples','states: UpDown', ...
    'manipulation: cooling','Population firing rate'});
verifyEmpty(t,FO.traceAxes);
without = get(FO.sax{1},'Position'); motion = get(FO.max,'Position');
% A time series and the rate of events, each in a panel of its own under the motion signal
select(FO.traceList,[2 3]);
FO = guidata(fig);
verifySize(t,FO.traceAxes,[1 2]); verifyEqual(t,FO.tracesShown,{'timeseries: temperature','events: ripples'});
values = get(findall(FO.traceAxes{1},'Type','line'),'YData');
verifyEqual(t,values(:),30 + ((0:598)' + 0.5)/600,'AbsTol',1e-9); %the mean of each second
drawn = findall(FO.traceAxes{2},'Type','line');
ticks = drawn(strcmp(get(drawn,'Marker'),'|')); rate = drawn(~strcmp(get(drawn,'Marker'),'|'));
verifyEqual(t,get(ticks,'XData')',[100.25; 100.75; 250.15]);
verifyEqual(t,max(get(rate,'YData')),0.2,'AbsTol',1e-9); %two ripples in one second, over the ten seconds of the smoothing
verifyEqual(t,sum(get(rate,'YData')),3,'AbsTol',1e-9);
% The spectrograms make room, the panels are stacked, and the time is written under the lowest
with = get(FO.sax{1},'Position'); first = get(FO.traceAxes{1},'Position'); second = get(FO.traceAxes{2},'Position'); moved = get(FO.max,'Position');
verifyLessThan(t,with(4),without(4)); verifyGreaterThan(t,moved(2),first(2)+first(4)); verifyGreaterThan(t,first(2),second(2)+second(4));
verifyEqual(t,second(2),motion(2),'AbsTol',1e-9); verifyEmpty(t,get(FO.max,'XTickLabel')); verifyNotEmpty(t,get(FO.traceAxes{2},'XTickLabel'));
% They show the time of the view, mark the active time, and take clicks
type(fig,FO.xlimbox,'100'); type(fig,FO.gotosecondbox,'300');
verifyEqual(t,get(FO.traceAxes{1},'XLim'),[250 350]);
click(fig,320,'trace');
FO = guidata(fig);
verifyEqual(t,get(FO.traceAxes{2},'XLim'),[270 370],'AbsTol',1e-6);
verifyEqual(t,unique(arrayfun(@(line) get(line,'Value'),FO.timeLines)),320,'AbsTol',1e-6);
verifyEqual(t,numel(findall(FO.traceAxes{2},'Tag','activeTime')),2);
% The theta/delta ratio of each spectrogram, smoothed as the spectrograms are
select(FO.traceList,1);
FO = guidata(fig);
ratio = findall(FO.traceAxes{1},'Type','line'); verifySize(t,ratio,[2 1]);
verifyTrue(t,all(isfinite(get(ratio(1),'YData')))); smooth = get(ratio(1),'YData');
names = get(findall(FO.traceAxes{1},'Type','text'),'String'); names = names(cellfun(@ischar,names));
verifyEqual(t,sort(names(ismember(names,{'Ch 1','Ch 2'}))),{'Ch 1';'Ch 2'});
set(FO.hanningWDisp,'Value',1); press(fig,FO.hanningWDisp); %no smoothing
FO = guidata(fig);
rough = get(findall(FO.traceAxes{1},'Type','line'),'YData');
verifyGreaterThan(t,std(rough{1}),2*std(smooth));
% Intervals of states and manipulations are bars, a row for each kind
select(FO.traceList,[4 5]);
FO = guidata(fig);
verifyEqual(t,get(FO.traceAxes{1},'YTickLabel'),{'UPstate';'DOWNstate'}); verifyEqual(t,get(FO.traceAxes{2},'YTickLabel'),{'cooling'});
bars = get(findall(FO.traceAxes{2},'Type','line'),'XData'); verifyEqual(t,bars(~isnan(bars)),[50 150 400 450]);
% Spikes of all cells in each second, per cell
select(FO.traceList,6);
FO = guidata(fig);
rate = get(findall(FO.traceAxes{1},'Type','line'),'YData');
verifyEqual(t,rate([11 301]),[1.5 1]); verifyEqual(t,sum(rate),2.5);
% Without traces everything is where it was
select(FO.traceList,[]);
FO = guidata(fig);
verifyEmpty(t,FO.traceAxes); verifyEqual(t,get(FO.sax{1},'Position'),without,'AbsTol',1e-9); verifyEqual(t,get(FO.max,'Position'),motion,'AbsTol',1e-9);
verifyEqual(t,numel(FO.timeLines),2*4+2); verifyTrue(t,all(isgraphics(FO.timeLines)));
end

function testFourChannelsMoveTogetherAndEveryLfpPanelTakesClicks(t)
delete(t.TestData.fig);
evalc('SleepScope(t.TestData.session,''channels'',1:4,''motion'',''none'')');
fig = findall(groot,'Type','figure','Tag','StateEditorMaster');
FO = guidata(fig);
verifySize(t,FO.sax,[1 4]);
type(fig,FO.xlimbox,'60'); key(fig,'rightarrow');
expected = get(FO.sax{1},'XLim');
for panel = 2:4
    verifyEqual(t,get(FO.sax{panel},'XLim'),expected);
end
verifyEqual(t,get(FO.lax,'XLim'),expected);
% The whole height of each LFP panel answers to the mouse
heights = diff(FO.yplotLFPLims,[],2);
verifyGreaterThan(t,min(heights),0.02);
positions = cell2mat(cellfun(@(axes) get(axes,'Position'),FO.eax(:),'UniformOutput',false));
verifyEqual(t,heights,positions(:,4),'AbsTol',1e-9);
evalc('SleepScope(t.TestData.session,''channels'',[1 2],''motion'',''none'',''showGUI'',false)'); %as the other tests expect
end

% ---------------------------------------------------------------------------

function key(fig,name,modifiers)
% A key, as released in the window
if nargin < 3, modifiers = {}; end
callback = get(fig,'KeyReleaseFcn'); if iscell(callback), callback = callback{1}; end
evalc('callback(fig,struct(''Key'',name,''Modifier'',{modifiers}))');
end

function click(fig,time,panel)
% A short click at a time in the spectrograms ('main'), the state bar
% ('states') or the LFP ('lfp'): the button is released after 50 ms
FO = guidata(fig);
switch panel
    case 'main',   height = mean(FO.yplotLims(1,:));  shown = get(FO.sax{1},'XLim');
    case 'states', bar = get(FO.lax,'Position'); height = bar(2)+bar(4)/2; shown = get(FO.lax,'XLim');
    case 'lfp',    height = mean(FO.yplotLFPLims(1,:)); shown = get(FO.eax{1},'XLim');
    case 'trace',  place = get(FO.traceAxes{1},'Position'); height = place(2)+place(4)/2; shown = get(FO.sax{1},'XLim');
end
pointer(fig,FO,FO.xplotLims(1) + (time-shown(1))/diff(shown)*diff(FO.xplotLims),height);
up = get(fig,'WindowButtonUpFcn'); if iscell(up), up = up{1}; end
release = timer('StartDelay',0.05,'TimerFcn',@(~,~) up(fig,[]));
start(release);
down = get(fig,'WindowButtonDownFcn'); if iscell(down), down = down{1}; end
down(fig,[]);
stop(release); delete(release);
end

function scroll(fig,time,count,panel)
% The scroll wheel, with the pointer at a time
if nargin < 4, panel = 'main'; end
FO = guidata(fig);
if strcmp(panel,'lfp')
    height = mean(FO.yplotLFPLims(1,:)); shown = get(FO.eax{1},'XLim');
else
    height = mean(FO.yplotLims(1,:)); shown = get(FO.sax{1},'XLim');
end
pointer(fig,FO,FO.xplotLims(1) + (time-shown(1))/diff(shown)*diff(FO.xplotLims),height);
wheel = get(fig,'WindowScrollWheelFcn'); if iscell(wheel), wheel = wheel{1}; end
wheel(fig,struct('VerticalScrollCount',count));
end

function type(~,box,text)
% Text typed into a box, with Enter
set(box,'String',text);
press([],box);
end

function choose(~,list,value)
% An entry of a list
set(list,'Value',value);
press([],list);
end

function select(list,values)
% Entries of a list in which several can be selected
set(list,'Value',values);
press([],list);
end

function press(~,control)
% A button, a box or a list, as when used
callback = get(control,'Callback'); if iscell(callback), callback = callback{1}; end
callback(control,[]);
end

function pointer(fig,FO,x,y)
% Puts the pointer at a place in the panel of the plots (0 to 1 both ways)
window = getpixelposition(fig); plots = getpixelposition(FO.plotPanel);
set(fig,'CurrentPoint',(plots(1:2) + [x y].*plots(3:4))./window(3:4));
end

function button(fig,text)
% The button with this text, as when clicked
control = findall(fig,'Type','uicontrol','String',text);
control = control(ismember(get(control,'Style'),{'pushbutton','togglebutton'}));
assert(isscalar(control),'No single button "%s"',text);
callback = get(control,'Callback'); if iscell(callback), callback = callback{1}; end
evalc('callback(control,[])');
end

function tip(fig,tooltip)
% The button whose tooltip starts with this text
controls = findall(fig,'Type','uicontrol','Style','pushbutton');
tips = get(controls,'Tooltip');
control = controls(strncmp(tips,tooltip,numel(tooltip)));
if numel(control) > 1, control = control(end); end %the first of several spectrograms
assert(isscalar(control),'No single button for "%s"',tooltip);
callback = get(control,'Callback'); if iscell(callback), callback = callback{1}; end
evalc('callback(control,[])');
end

function states = pressed(toggles)
% 1 or 0 for each toggle button
states = arrayfun(@(toggle) double(get(toggle,'Value')),toggles(:)');
end

function limits = view(fig)
FO = guidata(fig);
limits = get(FO.sax{1},'XLim');
end
