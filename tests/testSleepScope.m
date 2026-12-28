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
animal = struct('timestamps',(0:0.1:598)','position',struct('x',3*(0:0.1:598)','y',4*(0:0.1:598)')); %#ok<NASGU> 5 a second
save(fullfile(folder,'night.animal.behavior.mat'),'animal');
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
% While a state is being added a drag paints it, and stays ready for the next; while browsing a drag moves the view
key(fig,'u'); key(fig,'4'); drag(fig,400.3,420.6,'main');
FO = guidata(fig); expected = before; expected(401:422) = 4;
verifyEqual(t,FO.States,expected); verifyEqual(t,FO.currAction,'Add'); verifyEmpty(t,findall(fig,'Tag','stateBound'));
drag(fig,450,440,'main'); FO = guidata(fig); expected(441:451) = 4; verifyEqual(t,FO.States,expected);
key(fig,'u'); key(fig,'u'); key(fig,'c');
type(fig,FO.xlimbox,'100'); type(fig,FO.gotosecondbox,'300'); drag(fig,300,280,'main');
FO = guidata(fig); verifyEqual(t,get(FO.sax{1},'XLim'),[270 370],'AbsTol',1e-6); verifyEqual(t,FO.States,before);
key(fig,'r');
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
FO = guidata(fig);
type(fig,FO.xlimbox,'400'); click(fig,150,'main'); %a time is active, and the LFP is there
FO = guidata(fig);
focus = {unique(arrayfun(@(line) get(line,'Value'),FO.timeLines)),get(FO.eax{1},'XLim'),view(fig),get(FO.gotosecondbox,'String')};
click(fig,300,'states');
FO = guidata(fig);
% Selecting an epoch leaves the active time, the LFP and the view where they are
verifyEqual(t,{unique(arrayfun(@(line) get(line,'Value'),FO.timeLines)),get(FO.eax{1},'XLim'),view(fig),get(FO.gotosecondbox,'String')},focus);
verifyEqual(t,focus{1},150,'AbsTol',1e-6);
verifyEqual(t,FO.currAction,'ResetState'); verifyEqual(t,FO.spanToReset,[202 401]);
% The epoch is marked while it is selected: its two bounds in every panel, and a band over it in the state bar
bounds = findall(fig,'Type','constantline','Tag','selectedEpoch'); band = findall(fig,'Type','patch','Tag','selectedEpoch');
verifySize(t,bounds,[8 1]); verifyEqual(t,unique(arrayfun(@(line) get(line,'Value'),bounds))',[200.5 400.5]);
marked = arrayfun(@(line) ancestor(line,'axes'),bounds);
verifyEqual(t,sort(reshape(double(unique(marked)),1,[])),sort(double([FO.lax,FO.sax{:},FO.max])));
verifySize(t,band,[1 1]); verifyEqual(t,ancestor(band,'axes'),FO.lax); verifyEqual(t,[min(get(band,'XData')) max(get(band,'XData'))],[200.5 400.5]);
key(fig,'5');
FO = guidata(fig);
verifyEqual(t,FO.States(:)',[0 ones(1,200) 5*ones(1,398)]); verifyEqual(t,FO.currAction,'Browse');
verifyEmpty(t,findall(fig,'Tag','selectedEpoch')); %it has its state: the marks are gone
key(fig,'u'); FO = guidata(fig); verifyEqual(t,nnz(FO.States == 3),200);
% The first second of an epoch belongs to it, and the first second of the recording is no error
click(fig,201.2,'states'); FO = guidata(fig); verifyEqual(t,FO.spanToReset,[202 401]);
click(fig,100,'states'); %another epoch: the marks move to it
verifyEqual(t,unique(arrayfun(@(line) get(line,'Value'),findall(fig,'Type','constantline','Tag','selectedEpoch')))',[0.5 200.5]);
click(fig,201.2,'states');
key(fig,'x'); FO = guidata(fig); verifyEqual(t,FO.currAction,'Browse'); verifyEqual(t,nnz(FO.States == 3),200);
verifyEmpty(t,findall(fig,'Tag','selectedEpoch')); %given up: no marks
click(fig,0.2,'states'); FO = guidata(fig); verifyEqual(t,FO.spanToReset,[1 1]);
verifyEqual(t,unique(arrayfun(@(line) get(line,'Value'),findall(fig,'Type','constantline','Tag','selectedEpoch')))',[0 0.5]);
key(fig,'1'); FO = guidata(fig); verifyEqual(t,FO.States(1),1);
% While a state is being added, a click there is a bound of it
key(fig,'3'); click(fig,350,'states'); FO = guidata(fig);
verifyEqual(t,FO.currAction,'Add'); verifyNotEmpty(t,FO.startLine);
end

function testTheViewKeepsItsWidthAtTheEndsOfTheRecording(t)
fig = t.TestData.fig;
FO = guidata(fig);
verifyEqual(t,FO.lims,[0 599]); verifyEqual(t,view(fig),[0 599]); %to the end of the last second of the spectrograms
type(fig,FO.xlimbox,'100'); verifyEqual(t,view(fig),[249.5 349.5]);
type(fig,FO.gotosecondbox,'590'); verifyEqual(t,view(fig),[499 599]);
for repeat = 1:4, key(fig,'rightarrow'); end
verifyEqual(t,view(fig),[499 599]);
press(fig,FO.rightScreenOver); verifyEqual(t,view(fig),[499 599]);
type(fig,FO.gotosecondbox,'5'); verifyEqual(t,view(fig),[0 100]);
for repeat = 1:4, key(fig,'leftarrow'); end
verifyEqual(t,view(fig),[0 100]);
press(fig,FO.leftScreenOver); verifyEqual(t,view(fig),[0 100]);
key(fig,'rightarrow'); verifyEqual(t,view(fig),[15 115]);
% The scrollbar under the plots shows where the view is, and moves it
FO = guidata(fig);
verifyEqual(t,{char(get(FO.viewSlider,'Enable')),get(FO.viewSlider,'Min'),get(FO.viewSlider,'Max'),get(FO.viewSlider,'Value')},{'on',0,499,15});
set(FO.viewSlider,'Value',200); press(fig,FO.viewSlider); verifyEqual(t,view(fig),[200 300]);
set(FO.viewSlider,'Value',15); press(fig,FO.viewSlider); verifyEqual(t,view(fig),[15 115]);
% What is not a number changes nothing
type(fig,FO.gotosecondbox,'soon'); verifyEqual(t,view(fig),[15 115]);
type(fig,FO.xlimbox,'wide'); verifyEqual(t,view(fig),[15 115]);
FO = guidata(fig); verifyEqual(t,get(FO.xlimbox,'String'),'100');
% A click centers; the wheel zooms around the pointer
click(fig,90,'main'); verifyEqual(t,view(fig),[40 140],'AbsTol',1e-6);
scroll(fig,90,-1); verifyEqual(t,view(fig),[50 130],'AbsTol',1e-6); %in the middle of the view: it shrinks evenly
scroll(fig,90,1); verifyEqual(t,view(fig),[38 142],'AbsTol',1e-6);
% The time under the pointer stays under it, as in CellExplorer and NeuroScope2: a quarter from the left before and after
type(fig,FO.gotosecondbox,'300'); type(fig,FO.xlimbox,'100'); verifyEqual(t,view(fig),[250 350],'AbsTol',1e-6);
scroll(fig,275,-1); verifyEqual(t,view(fig),[255 335],'AbsTol',1e-6);
scroll(fig,275,-1); verifyEqual(t,view(fig),[259 323],'AbsTol',1e-6);
scroll(fig,275,1); verifyEqual(t,view(fig),[254.2 337.4],'AbsTol',1e-6);
% At an end of the recording the view stays inside it
type(fig,FO.gotosecondbox,'5'); verifyEqual(t,view(fig),[0 83.2],'AbsTol',1e-6);
scroll(fig,80,1); verifyEqual(t,view(fig),[0 108.16],'AbsTol',1e-6);
% A double click shows the whole recording again; the active time is where the first of the two clicks was
click(fig,60,'main'); FO = guidata(fig); zoomed = view(fig);
verifyLessThan(t,diff(zoomed),200);
doubleClick(fig,60); FO = guidata(fig);
verifyEqual(t,view(fig),[0 599]); verifyEqual(t,unique(arrayfun(@(line) get(line,'Value'),FO.timeLines)),60,'AbsTol',1e-6);
verifyEqual(t,get(FO.actionDisp,'String'),'The whole recording is shown');
% While a state is added, two quick clicks are its two bounds
type(fig,FO.xlimbox,'100'); type(fig,FO.gotosecondbox,'300'); before = view(fig);
key(fig,'2'); click(fig,300,'main'); doubleClick(fig,310); FO = guidata(fig);
verifyEqual(t,nnz(FO.States == 2),11); verifyEqual(t,diff(view(fig)),diff(before),'AbsTol',1e-6);
key(fig,'u');
type(fig,FO.xlimbox,'100'); type(fig,FO.gotosecondbox,'90'); click(fig,90,'main');
key(fig,'z'); FO = guidata(fig); verifyEqual(t,FO.currAction,'Browse'); %no zoom mode: the wheel does it
key(fig,'r'); verifyEqual(t,view(fig),[0 599]);
FO = guidata(fig); verifyEqual(t,char(get(FO.viewSlider,'Enable')),'off'); %the whole recording: nothing to scroll
% Every panel shows the same time
FO = guidata(fig);
verifyEqual(t,get(FO.sax{2},'XLim'),[0 599]); verifyEqual(t,get(FO.max,'XLim'),[0 599]); verifyEqual(t,get(FO.lax,'XLim'),[0 599]);
% A row of a spectrogram is drawn over the second that it is of
verifyEqual(t,reshape(get(FO.iSpec{1},'XData'),[],1),(0.5:1:598.5)'); verifyEqual(t,FO.to(:),(0:598)');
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
verifyEqual(t,FO.madeChanges,0); verifySubstring(t,get(FO.actionDisp,'String'),'Saved to night.SleepState.states.mat');
verifyEqual(t,get(fig,'Name'),'States: night');
stored = load(t.TestData.statesFile); saved = stored.SleepState;
verifyEqual(t,saved.idx.statenames,{'WAKE','DROWSY','NREM','MA','REM'}); %4: microarousal
verifyEqual(t,saved.ints.DROWSYstate,[10 20]); verifyEqual(t,saved.ints.MAstate,[590 600]);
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
verifyEqual(t,get(FO.eax{2},'XLim'),[298.5 300.5]); verifyEqual(t,get(FO.eegDisplayWidthBox,'String'),'2');
% Without its box the LFP panels are gone, and the other plots take their room
places = @(FO) cell2mat(cellfun(@(ax) get(ax,'Position'),[FO.sax(:);{FO.max};FO.eax(:)],'UniformOutput',false));
with = places(FO);
set(FO.updateEegOnClickCheckbox,'Value',0); press(fig,FO.updateEegOnClickCheckbox);
FO = guidata(fig); without = places(FO);
verifyEmpty(t,get(FO.Eplot{1},'XData'));
verifyGreaterThan(t,without(4:5,1),1); %out of sight
verifyEqual(t,without(3,2),0.04,'AbsTol',1e-9); verifyLessThan(t,without(3,2),with(3,2)); %the motion signal is at the bottom
verifyGreaterThan(t,without(1:2,4),with(1:2,4)); verifyNotEmpty(t,get(FO.max,'XTickLabel'));
verifyEmpty(t,FO.yplotLFPLims); %nothing there to click
set(FO.updateEegOnClickCheckbox,'Value',1); press(fig,FO.updateEegOnClickCheckbox);
FO = guidata(fig);
verifyNotEmpty(t,get(FO.Eplot{1},'XData')); verifyEqual(t,places(FO),with,'AbsTol',1e-9);
type(fig,FO.xlimbox,'100'); type(fig,FO.gotosecondbox,'300');
verifyEqual(t,get(FO.eax{1},'XLim'),[299 301]);
% A click in the LFP centers it there; the spectrograms keep their width
click(fig,300.6,'lfp');
FO = guidata(fig);
verifyEqual(t,mean(get(FO.eax{1},'XLim')),300.6,'AbsTol',0.01); verifyEqual(t,diff(get(FO.eax{2},'XLim')),2,'AbsTol',1e-9);
verifyEqual(t,view(fig),[250.6 350.6],'AbsTol',0.01);
% Arrows move the view, not the LFP; = and - and the wheel change the time shown in the LFP
key(fig,'leftarrow'); verifyEqual(t,mean(get(FO.eax{1},'XLim')),300.6,'AbsTol',0.01); verifyEqual(t,view(fig),[235.6 335.6],'AbsTol',0.01);
key(fig,'equal'); FO = guidata(fig); verifyEqual(t,FO.eegDisplaySeconds,2.5); verifyEqual(t,get(FO.eegDisplayWidthBox,'String'),'2.5');
key(fig,'hyphen'); key(fig,'hyphen'); FO = guidata(fig); verifyEqual(t,FO.eegDisplaySeconds,1.75);
scroll(fig,300.6,1,'lfp'); FO = guidata(fig); verifyEqual(t,FO.eegDisplaySeconds,2);
type(fig,FO.eegDisplayWidthBox,'much'); FO = guidata(fig); verifyEqual(t,FO.eegDisplaySeconds,2);
type(fig,FO.eegDisplayWidthBox,'500'); FO = guidata(fig); verifyEqual(t,FO.eegDisplaySeconds,60);
% A state can be bounded in the LFP, to a fraction of a second on screen
type(fig,FO.eegDisplayWidthBox,'2');
key(fig,'1'); click(fig,300.1,'lfp'); click(fig,301.4,'lfp');
FO = guidata(fig); verifyEqual(t,FO.States(300:303)',[3 1 1 3]);
% The LFP shown is kept, so that the next start need not read the LFP file
kept = load(fullfile(t.TestData.session.general.basePath,'night.RawEEG.eegstates.mat'));
verifySize(t,kept.RawEegData.data,[1 2]); verifyEqual(t,kept.RawEegData.channels,[0;1]);
lfp = ce.lfp.load(t.TestData.session,2);
verifyEqual(t,kept.RawEegData.data{2}(:),lfp.data(1:FO.downsample:end));
verifyEqual(t,FO.eegAlreadyDownsampled,1); %this start took it from there
set(FO.updateEegOnClickCheckbox,'Value',0); press(fig,FO.updateEegOnClickCheckbox);
verifyEmpty(t,get(FO.Eplot{2},'YData'));
end

function testThePanelOnTheLeftDoesWhatTheKeysDo(t)
fig = t.TestData.fig;
FO = guidata(fig);
% One panel on the left holds the controls, a bar under the plots the time, a strip above them what the mouse does;
% the plots take the rest, beside a strip of 5 pixels
verifyEqual(t,get(fig,'MenuBar'),'none'); verifyEmpty(t,findall(fig,'Type','uitoolbar')); verifyEmpty(t,findall(fig,'Type','uitabgroup'));
window = getpixelposition(fig); left = getpixelposition(FO.leftPanel); plots = getpixelposition(FO.plotPanel); bar = getpixelposition(FO.bottomBar);
verifyEqual(t,left([1 3 4]),[1 300 window(4)]); verifyEqual(t,plots,[306 27 window(3)-305 window(4)-52]); verifyEqual(t,bar,[306 1 window(3)-305 26]);
verifyEqual(t,getpixelposition(FO.topBar),[306 window(4)-25 window(3)-305 26]);
verifyEqual(t,getpixelposition(FO.divider),[301 1 5 window(4)]);
controls = [findall(fig,'Type','uicontrol');findall(fig,'Type','uitable')];
verifyTrue(t,all(arrayfun(@(control) any(ancestor(control,'uipanel','toplevel') == [FO.leftPanel FO.bottomBar FO.topBar]),controls)));
% The groups are stacked from the top of the window, Navigation first, and all of them are inside it
groups = findall(FO.leftPanel,'Type','uipanel','-not','Title','');
places = cell2mat(arrayfun(@(group) getpixelposition(group),groups,'UniformOutput',false));
[~,order] = sort(places(:,2),'descend');
verifyEqual(t,get(groups(order),'Title')',{'Navigation','File','States','Events','Spectrograms','Spectrogram 1','Spectrogram 2','LFP', ...
    'Time series (*.timeseries.mat)','Events (*.events.mat)','Other traces'});
verifyEqual(t,places(order(1),2)+places(order(1),4),window(4)-2,'AbsTol',2); verifyGreaterThanOrEqual(t,min(places(:,2)),0);
verifyEqual(t,diff(places(order,2)+places(order,4))',-places(order(1:end-1),4)'-2,'AbsTol',1e-6); %each under the one before
verifyEqual(t,ancestor(FO.xlimbox,'uipanel','toplevel'),FO.bottomBar); verifyEqual(t,ancestor(FO.eegDisplayWidthBox,'uipanel','toplevel'),FO.bottomBar);
buttons = findall(fig,'Type','uicontrol','Style','pushbutton'); toggles = findall(fig,'Type','uicontrol','Style','togglebutton');
verifyEqual(t,[numel(buttons) numel(toggles)],[29 8]);
verifyTrue(t,all(arrayfun(@(control) ~isempty(get(control,'Tooltip')),[buttons;toggles])));
% What the mouse does is written above the plots, as wide as they are; messages in the bar under them
verifyEqual(t,ancestor(FO.modeDisp,'uipanel','toplevel'),FO.topBar); verifyEqual(t,ancestor(FO.actionDisp,'uipanel','toplevel'),FO.bottomBar);
verifyEqual(t,strtrim(get(FO.modeDisp,'String')),'Browse: click to go to a time, drag to move the view, scroll to zoom, double click for all'); verifyEmpty(t,get(FO.actionDisp,'String'));
place = getpixelposition(FO.modeDisp); verifyEqual(t,place([1 3]),[0.06 0.915]*plots(3),'AbsTol',1);
verifyEqual(t,get(FO.modeDisp,'FontWeight'),'bold'); verifyEqual(t,get(FO.modeDisp,'HorizontalAlignment'),'center'); verifyEqual(t,get(FO.modeDisp,'BackgroundColor'),get(fig,'Color'));
% A state button starts adding that state and stays pressed meanwhile
button(fig,'3 NREM');
FO = guidata(fig);
verifyEqual(t,{FO.currAction,FO.currentState},{'Add',3});
verifyEqual(t,pressed(FO.controls.states),[0 0 1 0 0 0]);
% Where a button takes no colour (a Java figure) its colour is a picture as large as the button, framed while pressed
picture = get(FO.controls.states(3),'CData');
if ~isempty(picture)
    place = getpixelposition(FO.controls.states(3));
    verifyEqual(t,size(picture),[round(place(4)) round(place(3)) 3]);
    verifyEqual(t,squeeze(picture(1,1,:))',[1 1 1]); verifyEqual(t,squeeze(picture(4,4,:))',reshape(FO.colors.states{3},1,3),'AbsTol',1e-9);
    other = get(FO.controls.states(5),'CData'); %not pressed: its colour to the edge
    verifyEqual(t,squeeze(other(1,1,:))',reshape(FO.colors.states{5},1,3),'AbsTol',1e-9);
    verifyEqual(t,size(other),[round(place(4)) round(place(3)) 3]);
else
    verifyEqual(t,get(FO.controls.states(3),'BackgroundColor'),reshape(FO.colors.states{3},1,3),'AbsTol',1e-9);
end
verifyEqual(t,strtrim(get(FO.modeDisp,'String')),'Add state 3, NREM: drag over it, or click its two bounds');
verifyEqual(t,get(FO.modeDisp,'BackgroundColor'),reshape(FO.colors.states{3},1,3),'AbsTol',1e-9); %in the colour of the state
click(fig,30,'main'); click(fig,40,'main');
FO = guidata(fig);
verifyEqual(t,nnz(FO.States(1:100) == 3),11); verifyEqual(t,pressed(FO.controls.states),[0 0 0 0 0 0]);
button(fig,'Undo'); FO = guidata(fig); verifyEqual(t,nnz(FO.States(1:100) == 3),0);
verifyEqual(t,get(FO.actionDisp,'String'),'History rewound to 0 of 1'); verifySubstring(t,get(FO.modeDisp,'String'),'Browse:');
button(fig,'Redo'); FO = guidata(fig); verifyEqual(t,nnz(FO.States(1:100) == 3),11);
button(fig,'4 MA'); FO = guidata(fig); verifyEqual(t,{FO.currAction,FO.currentState},{'Add',4});
button(fig,'0 Erase'); FO = guidata(fig); verifyEqual(t,{FO.currAction,FO.currentState},{'Add',0}); verifyEqual(t,pressed(FO.controls.states),[0 0 0 0 0 1]);
verifyEqual(t,strtrim(get(FO.modeDisp,'String')),'Remove states: drag over them, or click the two bounds');
button(fig,'Cancel'); FO = guidata(fig); verifyEqual(t,FO.currAction,'Browse'); verifyEqual(t,pressed(FO.controls.states),[0 0 0 0 0 0]);
verifyEmpty(t,findall(fig,'Type','uicontrol','String','Zoom'));
tip(fig,'Show higher frequencies'); FO = guidata(fig); verifyEqual(t,FO.maxFreq,50);
tip(fig,'Show fewer frequencies'); FO = guidata(fig); verifyEqual(t,FO.maxFreq,40);
before = [caxis(FO.sax{1});caxis(FO.sax{2})]; tip(fig,'Brighter spectrogram 2');
verifyEqual(t,[caxis(FO.sax{1});caxis(FO.sax{2})],before-[0 0;0.1 0.1],'AbsTol',1e-9);
tip(fig,'Colour scale of spectrogram 2'); verifyEqual(t,[caxis(FO.sax{1});caxis(FO.sax{2})],before,'AbsTol',1e-6);
type(fig,FO.xlimbox,'100'); button(fig,'>'); verifyEqual(t,view(fig),[264.5 364.5]); button(fig,'All'); verifyEqual(t,view(fig),[0 599]);
% An epoch selected in the state bar takes the state of the button pressed next
click(fig,500,'states'); FO = guidata(fig); verifyEqual(t,strtrim(get(FO.modeDisp,'String')),'Epoch selected: choose its state (0-5)');
verifyEqual(t,get(FO.actionDisp,'String'),'Epoch from 400.5 to 598.5 s selected'); %a state is centred on its second
button(fig,'1 Wake');
FO = guidata(fig); verifyEqual(t,nnz(FO.States == 5),0); verifyEqual(t,FO.currAction,'Browse');
button(fig,'Save'); FO = guidata(fig); verifyEqual(t,FO.madeChanges,0);
button(fig,'Help'); verifyNotEmpty(t,findall(groot,'Type','figure','Tag','SleepScopeHelp'));
button(fig,'Help'); verifySize(t,findall(groot,'Type','figure','Tag','SleepScopeHelp'),[1 1]);
% When the window changes its size the panel keeps its width, and the tables of traces take what height is left
set(fig,'Units','pixels','Position',[40 40 1100 860]); drawnow; set(fig,'Units','normalized');
resize = get(fig,'SizeChangedFcn'); resize(fig,[]);
left = getpixelposition(FO.leftPanel); plots = getpixelposition(FO.plotPanel);
verifyEqual(t,[left(3) plots(1) plots(3)],[300 306 795]);
places = cell2mat(arrayfun(@(group) getpixelposition(group),groups,'UniformOutput',false));
verifyEqual(t,max(places(:,2)+places(:,4)),858,'AbsTol',2); verifyGreaterThanOrEqual(t,min(places(:,2)),0);
click(fig,300,'main'); FO = guidata(fig); verifyEqual(t,FO.clickPoint,300,'AbsTol',1e-6);
end

function testTheActiveTimeIsMarkedInEveryPanel(t)
fig = t.TestData.fig;
FO = guidata(fig);
% A line in the state bar, each spectrogram, the motion panel and each LFP panel
marked = arrayfun(@(line) ancestor(line,'axes'),FO.timeLines);
verifyEqual(t,sort(double(unique(marked))),sort(double([FO.lax,FO.sax{:},FO.max,FO.eax{:}])));
verifyEqual(t,unique(arrayfun(@(line) get(line,'Value'),FO.timeLines)),299.5); %the middle of the view at the start
click(fig,90.4,'main');
FO = guidata(fig);
verifyEqual(t,unique(arrayfun(@(line) get(line,'Value'),FO.timeLines)),90.4,'AbsTol',1e-6);
% The bar under the plots says it too, as a clock and in seconds
verifyEqual(t,get(FO.timeDisp,'String'),'0:01:30'); verifyEqual(t,str2double(get(FO.gotosecondbox,'String')),90.4,'AbsTol',1e-3);
% Without the LFP the mark follows the clicks as well
set(FO.updateEegOnClickCheckbox,'Value',0); press(fig,FO.updateEegOnClickCheckbox);
click(fig,410,'main');
FO = guidata(fig);
verifyEqual(t,unique(arrayfun(@(line) get(line,'Value'),FO.timeLines)),410,'AbsTol',1e-6);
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
verifyEqual(t,FO.Chs(:)',[1 4]); verifyEqual(t,get(get(FO.eax{2},'YLabel'),'String'),'LFP Ch 4'); verifyEqual(t,get(get(FO.sax{2},'YLabel'),'String'),'Ch 4: Freq. (Hz)');
verifyEqual(t,get(get(FO.eax{1},'YLabel'),'String'),'LFP Ch 1'); verifyEqual(t,get(get(FO.sax{1},'YLabel'),'String'),'Ch 1: Freq. (Hz)');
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
% 'Pick...' opens the three measures of every channel. The channel under the pointer is named,
% and a click shows it in the spectrogram chosen at the top
tip(fig,'Delta power, theta power and spectrum slope');
overview = findall(groot,'Type','figure','Tag','SleepScopeChannels');
verifySize(t,overview,[1 1]);
picker = getappdata(overview,'picker');
verifySize(t,findall(overview,'Type','axes'),[3 1]); verifyEqual(t,picker.order,1:4);
verifySubstring(t,get(picker.readout,'String'),'Move the pointer over the plots');
over = @(index) [picker.place(1) + (index-0.5)/4*picker.place(3), picker.place(2) + picker.place(4)/2];
hover = get(overview,'WindowButtonMotionFcn'); press = get(overview,'WindowButtonDownFcn');
set(overview,'CurrentPoint',over(3)); hover(overview,[]);
verifySubstring(t,get(picker.readout,'String'),'Channel 3 (electrode group 1):   delta');
verifyEqual(t,get(picker.cursor(1),'Value'),3);
set(picker.viewList,'Value',2); set(overview,'CurrentPoint',over(4));
evalc('press(overview,[])');
FO = guidata(fig);
verifyEqual(t,FO.Chs(:)',[1 4]); verifyEqual(t,get(FO.channelBox{2},'String'),'4');
verifyEqual(t,get(picker.readout,'String'),'Spectrogram 2 now shows channel 4.');
picker = getappdata(overview,'picker');
verifyEqual(t,sort(arrayfun(@(mark) get(mark,'Value'),picker.marks)),[1 1 1 4 4 4]); %the channels of the two spectrograms, in three plots
% Outside the plots a click does nothing
set(overview,'CurrentPoint',[0.01 0.99]); evalc('press(overview,[])');
FO = guidata(fig); verifyEqual(t,FO.Chs(:)',[1 4]);
evalc('SleepScope(session,''channels'',[1 2],''motion'',''none'',''showGUI'',false)'); %as the other tests expect
end

function testTheStripBesideTheControlsIsDraggedToChangeTheirWidth(t)
fig = t.TestData.fig;
FO = guidata(fig);
window = getpixelposition(fig);
down = get(fig,'WindowButtonDownFcn'); if iscell(down), down = down{1}; end
move = get(fig,'WindowButtonMotionFcn'); if iscell(move), move = move{1}; end
up = get(fig,'WindowButtonUpFcn'); if iscell(up), up = up{1}; end
at = @(x) set(fig,'CurrentPoint',[x/window(3) 0.5]);
width = @() subsref(getpixelposition(FO.leftPanel),substruct('()',{3}));
names = get(FO.evTable,'ColumnWidth');
% Over the strip the pointer shows that it can be dragged; elsewhere it is that of the action
at(303); move(fig,[]); verifyEqual(t,get(fig,'Pointer'),'left');
at(500); move(fig,[]); verifyEqual(t,get(fig,'Pointer'),'hand'); verifyEqual(t,width(),300);
% Dragged, the controls get wider, the plots narrower, and the names in the tables take the room
at(303); down(fig,[]); at(382); move(fig,[]);
verifyEqual(t,width(),380); verifyEqual(t,getpixelposition(FO.divider),[381 1 5 window(4)]);
verifyEqual(t,getpixelposition(FO.plotPanel),[386 27 window(3)-385 window(4)-52]); verifyEqual(t,getpixelposition(FO.bottomBar),[386 1 window(3)-385 26]);
groups = findall(FO.leftPanel,'Type','uipanel','-not','Title','');
verifyEqual(t,unique(arrayfun(@(group) subsref(getpixelposition(group),substruct('()',{3})),groups)),374);
wider = get(FO.evTable,'ColumnWidth'); verifyEqual(t,[wider{:}] - [names{:}],[0 80 0 0 0]);
up(fig,[]); at(600); move(fig,[]); verifyEqual(t,width(),380); %let go: it stays
% Neither the controls nor the plots can be dragged away
at(382); down(fig,[]); at(10); move(fig,[]); verifyEqual(t,width(),150); at(window(3)-20); move(fig,[]); verifyEqual(t,width(),window(3)-300,'AbsTol',1);
at(302); move(fig,[]); up(fig,[]); verifyEqual(t,width(),300); verifyEqual(t,get(FO.evTable,'ColumnWidth'),names);
% The plots take clicks where they now are
before = FO.States; view = get(FO.sax{1},'XLim');
at(303); down(fig,[]); up(fig,[]); FO = guidata(fig); verifyEqual(t,FO.States,before); verifyEqual(t,get(FO.sax{1},'XLim'),view); %a click on the strip does nothing
click(fig,410,'main'); FO = guidata(fig);
verifyEqual(t,unique(arrayfun(@(line) get(line,'Value'),FO.timeLines)),410,'AbsTol',1e-6);
end

function testOtherSignalsOfTheSessionAreShownAsTraces(t)
fig = t.TestData.fig;
FO = guidata(fig);
% What the session has, found as NeuroScope2 finds it, in three tables; the sleep states themselves are in the state bar
series = get(FO.tsTable,'Data'); events = get(FO.evTable,'Data'); others = get(FO.otherTable,'Data');
verifyEqual(t,get(FO.tsTable,'ColumnName')',{'','Name','Show','Range','Custom'}); verifyEqual(t,series(:,2:5),{'temperature',false,'Full trace',''});
verifyEqual(t,get(FO.evTable,'ColumnName')',{'','Name','Show','Active','Below'}); verifyEqual(t,events(:,2:5),{'ripples',false,false,false});
verifyEqual(t,others(:,2)',{'Theta/delta ratio','Population firing rate','behavior: animal','states: UpDown','manipulation: cooling'});
verifyEmpty(t,FO.traceAxes);
without = get(FO.sax{1},'Position'); motion = get(FO.max,'Position');
% A time series, and the rate of events 'Below': each in a panel of its own under the motion signal
tick(FO.tsTable,'temperature',3,true); tick(FO.evTable,'ripples',5,true);
FO = guidata(fig);
verifySize(t,FO.traceAxes,[1 2]); verifyEqual(t,FO.tracesShown,{'timeseries: temperature','events: ripples'});
values = get(findall(FO.traceAxes{1},'Tag','trace'),'YData');
verifyEqual(t,values(:),30 + ((0:598)' + 0.5)/600,'AbsTol',1e-9); %the mean of each second
ticks = findall(FO.traceAxes{2},'Tag','marks'); rate = findall(FO.traceAxes{2},'Tag','trace');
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
% Range: the limits of the whole trace, of what the window shows, or as typed
verifyEqual(t,get(FO.traceAxes{1},'YLim'),30 + [0.5 598.5]/600,'AbsTol',1e-9);
tick(FO.tsTable,'temperature',4,'Window'); FO = guidata(fig);
verifyEqual(t,get(FO.traceAxes{1},'YLim'),30 + [270.5 369.5]/600,'AbsTol',1e-9); %the seconds whose middle is in the window
key(fig,'rightarrow'); verifyEqual(t,get(FO.traceAxes{1},'YLim'),30 + [285.5 384.5]/600,'AbsTol',1e-9);
tick(FO.tsTable,'temperature',5,'0 40'); tick(FO.tsTable,'temperature',4,'Custom'); FO = guidata(fig);
verifyEqual(t,get(FO.traceAxes{1},'YLim'),[0 40]);
% Events with Show are lines over each spectrogram; those that are Active are what Next and Previous step through
verifyEmpty(t,findall(fig,'Tag','eventOverlay'));
tick(FO.evTable,'ripples',3,true); tick(FO.evTable,'ripples',4,true); tick(FO.evTable,'ripples',5,false);
FO = guidata(fig);
verifySize(t,findall(fig,'Tag','eventOverlay'),[2 1]); verifySize(t,FO.traceAxes,[1 1]); verifyEqual(t,FO.activeEvents,'events: ripples');
type(fig,FO.gotosecondbox,'50'); key(fig,'n'); verifyEqual(t,mean(view(fig)),100.25,'AbsTol',1e-6);
key(fig,'n'); verifyEqual(t,mean(view(fig)),100.75,'AbsTol',1e-6); key(fig,'n'); key(fig,'n'); verifyEqual(t,mean(view(fig)),250.15,'AbsTol',1e-6);
tick(FO.evTable,'ripples',3,false); tick(FO.evTable,'ripples',4,false); tick(FO.tsTable,'temperature',3,false);
FO = guidata(fig); verifyEmpty(t,findall(fig,'Tag','eventOverlay')); verifyEmpty(t,FO.activeEvents); verifyEmpty(t,FO.traceAxes);
% The theta/delta ratio of each spectrogram, smoothed as the spectrograms are
tick(FO.otherTable,'Theta/delta ratio',3,true);
FO = guidata(fig);
ratio = findall(FO.traceAxes{1},'Tag','trace'); verifySize(t,ratio,[2 1]);
verifyTrue(t,all(isfinite(get(ratio(1),'YData')))); smooth = get(ratio(1),'YData');
names = get(findall(FO.traceAxes{1},'Type','text'),'String'); names = names(cellfun(@ischar,names));
verifyEqual(t,sort(names(ismember(names,{'Ch 1','Ch 2'}))),{'Ch 1';'Ch 2'});
set(FO.hanningWDisp,'Value',1); press(fig,FO.hanningWDisp); %no smoothing
FO = guidata(fig);
rough = get(findall(FO.traceAxes{1},'Tag','trace'),'YData');
verifyGreaterThan(t,std(rough{1}),2*std(smooth));
tick(FO.otherTable,'Theta/delta ratio',3,false);
% Intervals of states and manipulations are bars, a row for each kind
tick(FO.otherTable,'states: UpDown',3,true); tick(FO.otherTable,'manipulation: cooling',3,true);
FO = guidata(fig);
verifyEqual(t,get(FO.traceAxes{1},'YTickLabel'),{'UPstate';'DOWNstate'}); verifyEqual(t,get(FO.traceAxes{2},'YTickLabel'),{'cooling'});
bars = get(findall(FO.traceAxes{2},'Type','line','-not','Tag','activeTime'),'XData'); verifyEqual(t,bars(~isnan(bars)),[50 150 400 450]);
tick(FO.otherTable,'states: UpDown',3,false); tick(FO.otherTable,'manipulation: cooling',3,false);
% Spikes of all cells in each second, per cell
tick(FO.otherTable,'Population firing rate',3,true);
FO = guidata(fig);
rate = get(findall(FO.traceAxes{1},'Tag','trace'),'YData');
verifyEqual(t,rate([11 301]),[1.5 1]); verifyEqual(t,sum(rate),2.5);
tick(FO.otherTable,'Population firing rate',3,false);
% The speed of the animal, from its position where the file has no speed
tick(FO.otherTable,'behavior: animal',3,true);
FO = guidata(fig);
speed = get(findall(FO.traceAxes{1},'Tag','trace'),'YData');
verifyEqual(t,speed(1:597),repmat(5,1,597),'AbsTol',1e-9); verifyEqual(t,get(get(FO.traceAxes{1},'YLabel'),'String'),{'animal';'speed'});
tick(FO.otherTable,'behavior: animal',3,false);
% Without traces everything is where it was
FO = guidata(fig);
verifyEmpty(t,FO.traceAxes); verifyEqual(t,get(FO.sax{1},'Position'),without,'AbsTol',1e-9); verifyEqual(t,get(FO.max,'Position'),motion,'AbsTol',1e-9);
verifyEqual(t,numel(FO.timeLines),2*4+2); verifyTrue(t,all(isgraphics(FO.timeLines)));
% A file that is not what its name says is not shown, and says why
broken = 1; save(fullfile(t.TestData.session.general.basePath,'night.broken.events.mat'),'broken'); %#ok<NASGU>
remove = onCleanup(@() delete(fullfile(t.TestData.session.general.basePath,'night.broken.events.mat')));
delete(fig); evalc('SleepScope(t.TestData.session)');
fig = findall(groot,'Type','figure','Tag','StateEditorMaster'); FO = guidata(fig);
tick(FO.evTable,'broken',5,true);
FO = guidata(fig); events = get(FO.evTable,'Data');
verifyEqual(t,events(strcmp(events(:,2),'broken'),3:5),{false,false,false}); verifyEmpty(t,FO.traceAxes);
verifySubstring(t,get(FO.actionDisp,'String'),'Not shown:');
end

function testMovingOrZoomingTheViewLeavesTheActiveTimeWhereItIs(t)
fig = t.TestData.fig;
FO = guidata(fig);
marked = @() unique(arrayfun(@(line) get(line,'Value'),getfield(guidata(fig),'timeLines')));
lfp = @() get(getfield(guidata(fig),'eax',{1}),'XLim');
type(fig,FO.xlimbox,'100'); click(fig,320,'main');
verifyEqual(t,marked(),320,'AbsTol',1e-6); verifyEqual(t,view(fig),[270 370],'AbsTol',1e-6);
shown = get(FO.eax{1},'XLim'); verifyEqual(t,shown,[319 321],'AbsTol',1e-6);
unchanged = @() verifyEqual(t,{marked(),get(FO.eax{1},'XLim'),str2double(get(FO.gotosecondbox,'String'))},{320,shown,320},'AbsTol',1e-6);
% The arrows and the paging buttons
key(fig,'rightarrow'); verifyEqual(t,view(fig),[285 385],'AbsTol',1e-6); unchanged();
press(fig,FO.rightScreenOver); verifyEqual(t,view(fig),[375 475],'AbsTol',1e-6); unchanged(); %the active time is out of the view now
press(fig,FO.leftScreenOver); key(fig,'leftarrow'); unchanged();
% The wheel and a drag of the view
before = view(fig); scroll(fig,300,1); verifyGreaterThan(t,diff(view(fig)),diff(before)); unchanged();
before = view(fig); drag(fig,300,280,'main'); verifyNotEqual(t,view(fig),before); unchanged();
% The scrollbar, the length of the window and the whole recording
set(FO.viewSlider,'Value',100); press(fig,FO.viewSlider); verifyEqual(t,subsref(view(fig),substruct('()',{1})),100,'AbsTol',1e-6); unchanged();
type(fig,FO.xlimbox,'50'); verifyEqual(t,diff(view(fig)),50,'AbsTol',1e-6); unchanged();
key(fig,'r'); verifyEqual(t,view(fig),[0 599]); unchanged();
% The LFP hidden and shown again is at the active time, as is another length of it
set(FO.updateEegOnClickCheckbox,'Value',0); press(fig,FO.updateEegOnClickCheckbox);
set(FO.updateEegOnClickCheckbox,'Value',1); press(fig,FO.updateEegOnClickCheckbox); unchanged();
type(fig,FO.eegDisplayWidthBox,'4'); verifyEqual(t,get(FO.eax{1},'XLim'),[318 322],'AbsTol',1e-6); verifyEqual(t,marked(),320,'AbsTol',1e-6);
% What points at a time does change it: a drag of the LFP, whose middle is the active time
type(fig,FO.xlimbox,'100');
drag(fig,320.5,319.5,'lfp');
FO = guidata(fig);
verifyEqual(t,marked(),mean(get(FO.eax{1},'XLim')),'AbsTol',1e-6); verifyEqual(t,marked(),321,'AbsTol',0.05);
verifyEqual(t,str2double(get(FO.gotosecondbox,'String')),marked(),'AbsTol',1e-3);
end

function testTheNextAndThePreviousChangeOfStateAreOneKeyAway(t)
fig = t.TestData.fig;
FO = guidata(fig);
marked = @() unique(arrayfun(@(line) get(line,'Value'),getfield(guidata(fig),'timeLines')));
type(fig,FO.xlimbox,'100'); type(fig,FO.gotosecondbox,'100');
% Forwards: the view is centered on the change, which becomes the active time, and the bar says what changes
key(fig,'period');
FO = guidata(fig);
verifyEqual(t,view(fig),[150.5 250.5]); verifyEqual(t,marked(),200.5); verifyEqual(t,get(FO.eax{1},'XLim'),[199.5 201.5]);
verifyEqual(t,get(FO.actionDisp,'String'),'Wake to NREM at 0:03:20');
button(fig,'State >');
FO = guidata(fig);
verifyEqual(t,view(fig),[350.5 450.5]); verifyEqual(t,marked(),400.5); verifyEqual(t,get(FO.actionDisp,'String'),'NREM to REM at 0:06:40');
key(fig,'period'); %there is none after it
FO = guidata(fig);
verifyEqual(t,view(fig),[350.5 450.5]); verifyEqual(t,get(FO.actionDisp,'String'),'No change of state after this time');
% Backwards, to the start of the recording, where the view cannot be centered
button(fig,'< State'); verifyEqual(t,marked(),200.5);
key(fig,'comma');
FO = guidata(fig);
verifyEqual(t,marked(),0.5); verifyEqual(t,view(fig),[0 100]); verifyEqual(t,get(FO.actionDisp,'String'),'No state to Wake at 0:00:00');
key(fig,'comma');
FO = guidata(fig);
verifyEqual(t,marked(),0.5); verifyEqual(t,get(FO.actionDisp,'String'),'No change of state before this time');
% Without the LFP the active time follows as well
set(FO.updateEegOnClickCheckbox,'Value',0); press(fig,FO.updateEegOnClickCheckbox);
key(fig,'period'); verifyEqual(t,marked(),200.5);
set(FO.updateEegOnClickCheckbox,'Value',1); press(fig,FO.updateEegOnClickCheckbox);
% One second at a time: Shift with an arrow, or the two buttons. The LFP follows; the view stays while the time is in it
before = view(fig);
key(fig,'rightarrow','shift'); FO = guidata(fig);
verifyEqual(t,marked(),201.5); verifyEqual(t,get(FO.eax{1},'XLim'),[200.5 202.5]); verifyEqual(t,view(fig),before);
verifyEqual(t,str2double(get(FO.gotosecondbox,'String')),201.5);
button(fig,'+1 s'); verifyEqual(t,marked(),202.5);
button(fig,'-1 s'); key(fig,'leftarrow','shift'); key(fig,'leftarrow','shift'); verifyEqual(t,marked(),199.5); verifyEqual(t,view(fig),before);
key(fig,'rightarrow'); verifyEqual(t,view(fig),before + 15); %without Shift the arrows move the view, as before
% Where the time would leave the view, the view is centered on it
type(fig,FO.gotosecondbox,'300'); type(fig,FO.xlimbox,'10'); click(fig,304.6,'main');
FO = guidata(fig); verifyEqual(t,view(fig),[299.6 309.6],'AbsTol',1e-6);
for step = 1:5, key(fig,'rightarrow','shift'); end
verifyEqual(t,marked(),309.6,'AbsTol',1e-6); verifyEqual(t,view(fig),[299.6 309.6],'AbsTol',1e-6);
key(fig,'rightarrow','shift');
verifyEqual(t,marked(),310.6,'AbsTol',1e-6); verifyEqual(t,view(fig),[305.6 315.6],'AbsTol',1e-6);
% At the ends of the recording it stops
type(fig,FO.gotosecondbox,'598.7'); key(fig,'rightarrow','shift'); key(fig,'rightarrow','shift');
verifyEqual(t,marked(),599,'AbsTol',1e-6);
end

function testTheControlsAreScrolledInAWindowTooLowForThem(t)
fig = t.TestData.fig;
FO = guidata(fig);
groups = findall(FO.leftPanel,'Type','uipanel','-not','Title','');
places = @() cell2mat(arrayfun(@(group) getpixelposition(group),groups,'UniformOutput',false));
scroller = getfield(getappdata(fig,'SleepScopePanels'),'scroller');
% A window with room for all groups has no scrollbar
resizeWindow(fig,[1100 900]);
tall = places();
verifyEqual(t,char(get(scroller,'Visible')),'off'); verifyGreaterThanOrEqual(t,min(tall(:,2)),0); verifyEqual(t,unique(tall(:,3)),294);
% In a low window the groups keep their heights and run under it; a scrollbar takes their right side
resizeWindow(fig,[1100 500]);
low = places();
verifyEqual(t,char(get(scroller,'Visible')),'on'); verifyEqual(t,getpixelposition(scroller),[287 1 14 500]);
verifyEqual(t,max(low(:,2)+low(:,4)),498,'AbsTol',2); verifyLessThan(t,min(low(:,2)),-100); verifyEqual(t,unique(low(:,3)),280);
overflow = get(scroller,'Max'); verifyEqual(t,overflow,-min(low(:,2)) + 3,'AbsTol',3); verifyEqual(t,get(scroller,'Value'),overflow);
% The wheel over the controls moves them, and leaves the plots alone
wheel = get(fig,'WindowScrollWheelFcn'); if iscell(wheel), wheel = wheel{1}; end
before = view(fig);
set(fig,'CurrentPoint',[100/1100 0.5]); wheel(fig,struct('VerticalScrollCount',2));
verifyEqual(t,places() - low,repmat([0 80 0 0],size(low,1),1),'AbsTol',1e-9); verifyEqual(t,get(scroller,'Value'),overflow-80,'AbsTol',1e-9);
verifyEqual(t,view(fig),before);
% The scrollbar goes to the end, where the last group is inside the window; the wheel goes no further
set(scroller,'Value',0); press(fig,scroller);
ended = places();
verifyEqual(t,min(ended(:,2)),3,'AbsTol',3); verifyGreaterThan(t,max(ended(:,2)+ended(:,4)),500);
wheel(fig,struct('VerticalScrollCount',5)); verifyEqual(t,places(),ended);
wheel(fig,struct('VerticalScrollCount',-100)); verifyEqual(t,places(),low,'AbsTol',1e-9); %back at the top
% Over the plots the wheel still zooms
scroll(fig,300,1); verifyGreaterThan(t,diff(before),0); verifyEqual(t,places(),low,'AbsTol',1e-9);
% With room again the groups are where they were
resizeWindow(fig,[1100 900]);
verifyEqual(t,places(),tall,'AbsTol',1e-9); verifyEqual(t,char(get(scroller,'Visible')),'off');
end

function testWhatIsUnderThePointerIsWrittenInTheBar(t)
fig = t.TestData.fig;
FO = guidata(fig);
move = get(fig,'WindowButtonMotionFcn'); if iscell(move), move = move{1}; end
at = @(time) FO.xplotLims(1) + time/599*diff(FO.xplotLims);
verifyEqual(t,ancestor(FO.pointerDisp,'uipanel','toplevel'),FO.bottomBar); verifyEmpty(t,get(FO.pointerDisp,'String'));
% In a spectrogram: the time, the frequency and the state
place = get(FO.sax{1},'Position'); range = get(FO.sax{1},'YLim');
pointer(fig,FO,at(250),place(2) + place(4)/4); move(fig,[]);
verifyEqual(t,get(FO.pointerDisp,'String'),sprintf('250.0 s   %.1f Hz   NREM',range(1) + diff(range)/4));
pointer(fig,FO,at(450.4),place(2) + place(4)/2); move(fig,[]);
verifyEqual(t,get(FO.pointerDisp,'String'),sprintf('450.4 s   %.1f Hz   REM',mean(range)));
% In the motion panel and the state bar: no frequency
place = get(FO.max,'Position');
pointer(fig,FO,at(100),place(2) + place(4)/2); move(fig,[]);
verifyEqual(t,get(FO.pointerDisp,'String'),'100.0 s   Wake');
place = get(FO.lax,'Position');
pointer(fig,FO,at(0.2),place(2) + place(4)/2); move(fig,[]);
verifyEqual(t,get(FO.pointerDisp,'String'),'0.2 s   No state');
% In the LFP: the time of the LFP
place = get(FO.eax{1},'Position');
pointer(fig,FO,FO.xplotLims(1) + 0.75*diff(FO.xplotLims),place(2) + place(4)/2); move(fig,[]);
verifyEqual(t,get(FO.pointerDisp,'String'),'300.0 s   NREM'); %three quarters of 298.5 to 300.5
% Beside the plots: nothing
pointer(fig,FO,0.01,0.5); move(fig,[]);
verifyEmpty(t,get(FO.pointerDisp,'String'));
end

function testColoursTheNamesOfTheStatesAndTheMarkOfUnsavedChanges(t)
fig = t.TestData.fig;
FO = guidata(fig);
% The colours of the spectrograms are chosen from a list
maps = get(FO.colormapDisp,'String');
verifyEqual(t,maps{1},'jet'); verifyTrue(t,ismember('parula',maps));
verifyEqual(t,colormap(FO.sax{1}),jet(size(colormap(FO.sax{1}),1)));
choose(fig,FO.colormapDisp,find(strcmp(maps,'parula')));
verifyEqual(t,colormap(FO.sax{1}),parula(size(colormap(FO.sax{1}),1))); verifyEqual(t,colormap(FO.sax{2}),parula(size(colormap(FO.sax{2}),1)));
% The state bar names its rows
verifyEqual(t,get(FO.lax,'YTickLabel'),{'Wake';'Drowsy';'NREM';'MA';'REM'}); verifyEqual(t,get(FO.lax,'YTick'),1:5);
% The title of the window has a star while there are changes that are not saved
verifyEqual(t,get(fig,'Name'),'States: night');
key(fig,'2'); drag(fig,100,120,'main');
verifyEqual(t,get(fig,'Name'),'States: night *');
key(fig,'s'); verifyEqual(t,get(fig,'Name'),'States: night');
key(fig,'u'); verifyEqual(t,get(fig,'Name'),'States: night *');
% The buttons for the frequencies have names and room
fewer = findall(fig,'Type','uicontrol','String','Fewer'); more = findall(fig,'Type','uicontrol','String','More');
verifySize(t,fewer,[1 1]); verifySize(t,more,[1 1]);
verifyGreaterThan(t,subsref(getpixelposition(more),substruct('()',{3})),80);
% The tables say what their boxes do
verifySubstring(t,get(FO.evTable,'Tooltip'),'Active: Next and Previous (N and P) step through these events.');
verifySubstring(t,get(FO.evTable,'Tooltip'),'Below: a panel under the motion signal'); verifySubstring(t,get(FO.tsTable,'Tooltip'),'Range:');
end

function testTheWindowOpensAsItWasClosed(t)
fig = t.TestData.fig;
FO = guidata(fig);
session = t.TestData.session;
file = fullfile(session.general.basePath,'night.eegstates.mat');
before = load(file);
verifyFalse(t,isfield(before,'StateView'));
restore = onCleanup(@() restoreFile(file,before)); %the other tests start afresh
% Change what is shown
type(fig,FO.xlimbox,'100'); type(fig,FO.gotosecondbox,'300'); click(fig,320,'main');
tick(FO.tsTable,'temperature',3,true); tick(FO.tsTable,'temperature',4,'Window'); tick(FO.evTable,'ripples',4,true);
tick(FO.otherTable,'Theta/delta ratio',3,true);
FO = guidata(fig);
set(FO.hanningWDisp,'Value',1); press(fig,FO.hanningWDisp); %no smoothing
tip(fig,'Show higher frequencies'); tip(fig,'Brighter spectrogram 2');
FO = guidata(fig);
maps = get(FO.colormapDisp,'String'); choose(fig,FO.colormapDisp,find(strcmp(maps,'parula')));
type(fig,FO.eegDisplayWidthBox,'4');
window = getpixelposition(fig);
down = get(fig,'WindowButtonDownFcn'); if iscell(down), down = down{1}; end
move = get(fig,'WindowButtonMotionFcn'); if iscell(move), move = move{1}; end
up = get(fig,'WindowButtonUpFcn'); if iscell(up), up = up{1}; end
set(fig,'CurrentPoint',[303/window(3) 0.5]); down(fig,[]); set(fig,'CurrentPoint',[382/window(3) 0.5]); move(fig,[]); up(fig,[]);
FO = guidata(fig);
colours = [caxis(FO.sax{1});caxis(FO.sax{2})];
% Closed as by its close button, it is kept in the file of the spectrograms, which keeps the rest
closing = get(fig,'CloseRequestFcn'); if iscell(closing), closing = closing{1}; end
evalc('closing(fig,[])');
verifyFalse(t,isgraphics(fig));
kept = load(file);
verifyEqual(t,kept.StateInfo,before.StateInfo); verifyEqual(t,kept.StateView.window,[270 370],'AbsTol',1e-6);
% Opened again, the window is as it was
evalc('SleepScope(session)');
fig = findall(groot,'Type','figure','Tag','StateEditorMaster'); FO = guidata(fig);
verifyEqual(t,view(fig),[270 370],'AbsTol',1e-6);
verifyEqual(t,unique(arrayfun(@(line) get(line,'Value'),FO.timeLines)),320,'AbsTol',1e-6); verifyEqual(t,get(FO.eax{1},'XLim'),[318 322],'AbsTol',1e-6);
verifyEqual(t,subsref(getpixelposition(FO.leftPanel),substruct('()',{3})),380);
verifyEqual(t,{FO.hanningW,FO.maxFreq,FO.eegDisplaySeconds},{0,50,4}); verifyEqual(t,get(FO.hanningWDisp,'Value'),1);
verifyEqual(t,get(FO.sax{1},'YLim'),[min(FO.fo) 50]); verifyEqual(t,get(FO.eegDisplayWidthBox,'String'),'4');
verifyEqual(t,[caxis(FO.sax{1});caxis(FO.sax{2})],colours,'AbsTol',1e-9);
verifyEqual(t,colormap(FO.sax{1}),parula(size(colormap(FO.sax{1}),1))); verifyEqual(t,maps{get(FO.colormapDisp,'Value')},'parula');
verifyEqual(t,FO.tracesShown,{'timeseries: temperature','Theta/delta ratio'}); verifySize(t,FO.traceAxes,[1 2]); verifyEqual(t,FO.activeEvents,'events: ripples');
series = get(FO.tsTable,'Data'); events = get(FO.evTable,'Data');
verifyEqual(t,series(:,2:5),{'temperature',true,'Window',''}); verifyEqual(t,events(:,2:5),{'ripples',false,true,false});
verifyEqual(t,get(FO.traceAxes{1},'YLim'),30 + [270.5 369.5]/600,'AbsTol',1e-9); %the range of the window
verifyEqual(t,strtrim(get(FO.modeDisp,'String')),'Browse: click to go to a time, drag to move the view, scroll to zoom, double click for all'); verifyEmpty(t,get(FO.actionDisp,'String'));
% Closed without a change, the file is not written again; with the LFP hidden, that is kept too
written = dir(file);
closing = get(fig,'CloseRequestFcn'); if iscell(closing), closing = closing{1}; end
evalc('closing(fig,[])');
verifyEqual(t,getfield(dir(file),'datenum'),written.datenum);
evalc('SleepScope(session)');
fig = findall(groot,'Type','figure','Tag','StateEditorMaster'); FO = guidata(fig);
set(FO.updateEegOnClickCheckbox,'Value',0); press(fig,FO.updateEegOnClickCheckbox);
closing = get(fig,'CloseRequestFcn'); if iscell(closing), closing = closing{1}; end
evalc('closing(fig,[])');
evalc('SleepScope(session)');
fig = findall(groot,'Type','figure','Tag','StateEditorMaster'); FO = guidata(fig);
verifyEqual(t,get(FO.updateEegOnClickCheckbox,'Value'),0); verifyEmpty(t,get(FO.Eplot{1},'XData')); verifyEmpty(t,FO.yplotLFPLims);
verifyEqual(t,unique(arrayfun(@(line) get(line,'Value'),FO.timeLines)),320,'AbsTol',1e-6);
% On request the window starts afresh
delete(fig); evalc('SleepScope(session,''restoreView'',false)');
fig = findall(groot,'Type','figure','Tag','StateEditorMaster'); FO = guidata(fig);
verifyEqual(t,view(fig),[0 599]); verifyEmpty(t,FO.traceAxes); verifyEqual(t,subsref(getpixelposition(FO.leftPanel),substruct('()',{3})),300);
verifyEqual(t,{FO.hanningW,FO.maxFreq},{10,40});
% Another channel in a spectrogram keeps the view in the file
type(fig,FO.channelBox{2},'3');
kept = load(file); verifyTrue(t,isfield(kept,'StateView')); verifyEqual(t,kept.StateInfo.channels,[1 3]);
end

function resizeWindow(fig,extent)
% Gives the window a width and a height, and waits until it has them: a hidden
% window of a newer MATLAB takes its size, and reports it, with a delay
set(fig,'Units','pixels','Position',[40 40 extent]); drawnow; set(fig,'Units','normalized');
started = tic;
while toc(started) < 5 && any(abs(subsref(getpixelposition(fig),substruct('()',{3:4})) - extent) > 1)
    pause(0.1);
end
resize = get(fig,'SizeChangedFcn'); resize(fig,[]);
end

function restoreFile(file,contents) %#ok<INUSD>
save(file,'-struct','contents');
end

function testStatesAreGivenWithAPolygonAndByClusteringInTheStateSpace(t)
fig = t.TestData.fig;
% Key K (and a button) opens the state space: a point for each second, in the plane of two signals
button(fig,'State space');
FO = guidata(fig);
window = FO.stateSpaceFig; S = getappdata(window,'space');
verifyEqual(t,get(window,'Name'),'State space: night');
verifyEqual(t,S.features.names,{'Delta power, ch 1','Theta/delta ratio, ch 1','Spectrogram component 1, ch 1', ...
    'Spectrogram component 2, ch 1','Spectrogram component 3, ch 1','Spectrogram component 4, ch 1'});
verifySize(t,S.features.values,[599 6]); verifyEqual(t,{S.features.sets.name},{'Spectrogram components and motion','The two signals shown'});
x = S.features.values(:,get(S.xList,'Value')); y = S.features.values(:,get(S.yList,'Value'));
there = isfinite(x) & isfinite(y);
verifyGreaterThan(t,nnz(there),590);
points = @() arrayfun(@(h) numel(get(h,'XData')),S.points);
before = FO.States(:);
verifyEqual(t,points(),arrayfun(@(state) nnz(there & before == state),0:5)); %no state, then the five states
key(fig,'k'); verifySize(t,findall(groot,'Type','figure','Tag','SleepScopeStateSpace'),[1 1]); %it is there already
% The state buttons have the colours of their states, as in the main window
for index = 1:5
    main = FO.controls.states(index); here = S.stateButtons(index);
    verifyEqual(t,get(here,'ForegroundColor'),get(main,'ForegroundColor')); verifyEqual(t,get(here,'FontWeight'),'bold');
    if isempty(get(main,'CData'))
        verifyEqual(t,get(here,'BackgroundColor'),get(main,'BackgroundColor'));
    else
        verifyEqual(t,squeeze(subsref(get(here,'CData'),substruct('()',{1,1,':'})))',squeeze(subsref(get(main,'CData'),substruct('()',{1,1,':'})))');
    end
end
verifyEmpty(t,get(S.stateButtons(6),'CData')); %'No state' has none
% A polygon: a state is chosen, its corners are clicked, Enter closes it. The seconds inside get the state.
place = get(S.axes,'Position'); across = get(S.axes,'XLim');
at = @(a,u) set(window,'CurrentPoint',[place(1) + a*place(3), place(2) + u*place(4)]);
clicked = get(window,'WindowButtonDownFcn'); typed = get(window,'KeyPressFcn');
arm = @(index) armState(S.stateButtons(index));
at(0.2,0.2); clicked(window,[]); verifyEmpty(t,getfield(getappdata(window,'space'),'vertices')); %without a state a click does nothing
arm(5); %REM
verifySubstring(t,get(S.message,'String'),'REM: click the corners of a polygon');
at(0,0); clicked(window,[]); at(0.5,0); clicked(window,[]); at(0.5,1); clicked(window,[]); at(0,1); clicked(window,[]);
verifySize(t,getfield(getappdata(window,'space'),'vertices'),[4 2]); verifyEqual(t,numel(get(S.outline,'XData')),5);
typed(window,struct('Key','return'));
FO = guidata(fig);
inside = there & x < mean(across);
verifyGreaterThan(t,nnz(inside),0); verifyLessThan(t,nnz(inside),nnz(there));
verifyEqual(t,FO.States(inside)',repmat(5,1,nnz(inside))); verifyEqual(t,FO.States(~inside)',before(~inside)');
verifySubstring(t,get(FO.actionDisp,'String'),sprintf('Polygon, REM (%d s inside): %d s changed state',nnz(inside),nnz(inside & before ~= 5)));
verifyEqual(t,get(S.message,'String'),get(FO.actionDisp,'String'));
verifyEqual(t,points(),arrayfun(@(state) nnz(there & FO.States(:) == state),0:5)); %the points have their new colours
verifyEqual(t,get(S.stateButtons(5),'Value'),0); verifyTrue(t,all(isnan(get(S.outline,'XData'))));
% It is one step that Undo takes back, in both windows
key(fig,'u'); FO = guidata(fig);
verifyEqual(t,FO.States(:),before); verifyEqual(t,points(),arrayfun(@(state) nnz(there & before == state),0:5));
% Two corners are no polygon; Esc gives it up
arm(3); at(0.1,0.1); clicked(window,[]); at(0.9,0.1); clicked(window,[]);
typed(window,struct('Key','return')); verifySubstring(t,get(S.message,'String'),'three corners');
typed(window,struct('Key','escape'));
FO = guidata(fig); verifyEqual(t,FO.States(:),before); verifyEmpty(t,getfield(getappdata(window,'space'),'polygonState'));
% A state that is set by hand in the main window shows here too
key(fig,'4'); drag(fig,100,120,'main'); FO = guidata(fig);
verifyEqual(t,points(),arrayfun(@(state) nnz(there & FO.States(:) == state),0:5));
key(fig,'u'); FO = guidata(fig);
% Density: how many seconds lie where
choose(fig,S.showList,2);
verifyEqual(t,char(get(S.density,'Visible')),'on'); verifyEqual(t,char(get(S.points(2),'Visible')),'off');
verifyEqual(t,sum(sum(10.^get(S.density,'CData') - 1)),nnz(there),'AbsTol',1e-6);
% Clustering: the seconds are grouped by the two signals shown; the clusters are those of ce.sleep.clusterStates
set(S.setList,'Value',2); set(S.countBox,'String','2'); set(S.smoothBox,'String','0');
find = findall(window,'Type','uicontrol','String','Find clusters'); press([],find);
S = getappdata(window,'space');
expected = ce.sleep.clusterStates([x y],2);
verifyEqual(t,S.labels,expected); verifyEqual(t,get(S.showList,'Value'),3);
rows = get(S.table,'Data');
verifyEqual(t,rows(:,2:3),{'Cluster 1',nnz(expected == 1);'Cluster 2',nnz(expected == 2)});
verifyTrue(t,all(ismember(rows(:,4),S.choices)));
verifyEqual(t,arrayfun(@(h) numel(get(h,'XData')),S.clusterPoints(1:2)),[nnz(expected == 1) nnz(expected == 2)]);
verifySubstring(t,get(S.message,'String'),'2 clusters by: The two signals shown');
verifyEqual(t,{char(get(S.wakeFirstBox,'Enable')),get(S.wakeFirstBox,'Value')},{'off',0}); %this session has no motion signal
% Each cluster is given a state in the table; one can be left as it is
rows{1,4} = 'NREM'; rows{2,4} = 'Leave as is'; set(S.table,'Data',rows);
edited = get(S.table,'CellEditCallback'); edited(S.table,struct('Indices',[1 4]));
give = findall(window,'Type','uicontrol','String','Give these states to the recording'); press([],give);
FO = guidata(fig);
verifyEqual(t,FO.States(expected == 1)',repmat(3,1,nnz(expected == 1))); verifyEqual(t,FO.States(expected ~= 1)',before(expected ~= 1)');
verifySubstring(t,get(FO.actionDisp,'String'),sprintf('Clusters: %d s changed state',nnz(expected == 1 & before ~= 3)));
key(fig,'u'); FO = guidata(fig); verifyEqual(t,FO.States(:),before);
% What cannot be clustered is said
set(S.countBox,'String','12'); press([],find);
verifySubstring(t,get(S.message,'String'),'from 2 to 8');
end

function armState(button)
% A state button of the state space, pressed
set(button,'Value',1);
callback = get(button,'Callback');
callback(button,[]);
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
down = get(fig,'WindowButtonDownFcn'); if iscell(down), down = down{1}; end
up = get(fig,'WindowButtonUpFcn'); if iscell(up), up = up{1}; end
down(fig,[]); up(fig,[]);
end

function doubleClick(fig,time)
% The second press of a double click in the spectrograms, at a time
FO = guidata(fig);
shown = get(FO.sax{1},'XLim');
pointer(fig,FO,FO.xplotLims(1) + (time-shown(1))/diff(shown)*diff(FO.xplotLims),mean(FO.yplotLims(1,:)));
down = get(fig,'WindowButtonDownFcn'); if iscell(down), down = down{1}; end
up = get(fig,'WindowButtonUpFcn'); if iscell(up), up = up{1}; end
set(fig,'SelectionType','open');
restore = onCleanup(@() set(fig,'SelectionType','normal'));
down(fig,[]); up(fig,[]);
end

function drag(fig,from,to,panel)
% Presses the button at one time, moves the pointer to another and lets go
FO = guidata(fig);
switch panel
    case 'main', height = mean(FO.yplotLims(1,:));  shown = get(FO.sax{1},'XLim');
    case 'lfp',  height = mean(FO.yplotLFPLims(1,:)); shown = get(FO.eax{1},'XLim');
end
place = @(time) FO.xplotLims(1) + (time-shown(1))/diff(shown)*diff(FO.xplotLims);
down = get(fig,'WindowButtonDownFcn'); if iscell(down), down = down{1}; end
move = get(fig,'WindowButtonMotionFcn'); if iscell(move), move = move{1}; end
up = get(fig,'WindowButtonUpFcn'); if iscell(up), up = up{1}; end
pointer(fig,FO,place(from),height); down(fig,[]);
pointer(fig,FO,place((from+to)/2),height); move(fig,[]);
pointer(fig,FO,place(to),height); move(fig,[]); up(fig,[]);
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

function tick(table,name,column,value)
% A box or a list of a row of a table, as when changed by hand
data = get(table,'Data');
row = find(strcmp(data(:,2),name));
data{row,column} = value;
set(table,'Data',data);
edited = get(table,'CellEditCallback');
evalc('edited(table,struct(''Indices'',[row column],''NewData'',value))');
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
