function tests = testMultilineText
%TESTMULTILINETEXT Notes edited in a multi-line edit box keep their text and gain no padding.
tests = functiontests(localfunctions);
end

function testPaddingOfAnEditBoxIsNotStoredAsText(t)
notes = ['Linear track in the dark with reward and return point 2/3 length.',newline,'Good session',newline,'Two probes'];
% What MATLAB returns for a multi-line edit box: one row per line, padded to the longest.
grid = char(strsplit(notes,newline));
verifyEqual(t,size(grid,1),3); verifyTrue(t,endsWith(grid(2,:),'   '));
verifyEqual(t,multilineText(grid),notes);
verifyEqual(t,multilineText(strsplit(notes,newline)),notes);          % a cell array of lines
verifyEqual(t,multilineText(string(strsplit(notes,newline))),notes);  % a string array of lines
verifyEqual(t,multilineText(notes),notes);                            % already clean: unchanged
% Notes that were saved with the padding are repaired; spaces inside a line stay.
padded = ['Good session   Notes from xml: Rat MS22         ',newline,'Two probes      ',newline,'   ',newline];
verifyEqual(t,multilineText(padded),['Good session   Notes from xml: Rat MS22',newline,'Two probes']);
% Empty lines between lines are kept; nothing is no text.
verifyEqual(t,multilineText({'first','','third',''}),['first',newline,newline,'third']);
verifyEqual(t,multilineText(''),''); verifyEqual(t,multilineText({}),''); verifyEqual(t,multilineText([]),'');
verifyEqual(t,multilineText(char({'   ';'  '})),'');
end

function testRoundTripThroughARealEditBoxAddsNothing(t)
notes = ['Linear track in the dark',newline,'short',newline,newline,'last line after an empty one'];
fig = figure('Visible','off'); cleanup = onCleanup(@() delete(fig));
box = uicontrol(fig,'Style','edit','Min',0,'Max',200);
box.String = strsplit(multilineText(notes),newline,'CollapseDelimiters',false);
verifyEqual(t,multilineText(box.String),notes);
% Shown and read back a second time: still the same.
box.String = strsplit(multilineText(multilineText(box.String)),newline,'CollapseDelimiters',false);
verifyEqual(t,multilineText(box.String),notes);
% The old way stored the padded grid; reading that grid back gives clean text too.
box.String = char(strsplit(notes,newline,'CollapseDelimiters',false));
verifyEqual(t,multilineText(box.String),notes);
end
