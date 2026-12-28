function tests = testBrainstemText
%TESTBRAINSTEMTEXT Line-by-line comparison and merge of text held by both sides.
tests = functiontests(localfunctions);
end

function testLinesAreAlignedMarkedAndMergedWithoutLoss(t)
mine = ['Linear track',newline,'Good session',newline,'A new line here',newline,'Two probes'];
theirs = ['Linear track',newline,'Good session, checked',newline,'Two probes',newline,'Entered in BrainSTEM'];
d = ce.brainstem.textDifference(mine,theirs);
verifyFalse(t,d.same);
verifyEqual(t,d.rows,{'Linear track','Linear track';'Good session','Good session, checked';'A new line here','';'Two probes','Two probes';'','Entered in BrainSTEM'});
verifyEqual(t,d.differs,logical([0 0;1 1;1 0;0 0;0 1]));
% Every line of both, once where they agree; the session file's version first where they differ.
verifyEqual(t,d.merged,strjoin({'Linear track','Good session','A new line here','Good session, checked','Two probes','Entered in BrainSTEM'},newline));
for line = [strsplit(mine,newline),strsplit(theirs,newline)]
    verifySubstring(t,d.merged,line{1});
end
% The order of the arguments is the order of the columns.
back = ce.brainstem.textDifference(theirs,mine);
verifyEqual(t,back.rows(:,[2 1]),d.rows); verifyEqual(t,back.differs(:,[2 1]),d.differs);
end

function testSameTextEmptyTextAndPaddingAreHandled(t)
text = ['one',newline,'two'];
d = ce.brainstem.textDifference(text,['one   ',newline,'two',newline,'  ',newline]);    % trailing spaces and empty last lines
verifyTrue(t,d.same); verifyFalse(t,any(d.differs(:))); verifyEqual(t,d.merged,text);
d = ce.brainstem.textDifference(text,'');
verifyEqual(t,d.rows,{'one','';'two',''}); verifyEqual(t,d.differs,logical([1 0;1 0])); verifyEqual(t,d.merged,text);
d = ce.brainstem.textDifference('',[]);
verifyTrue(t,d.same); verifyEqual(t,size(d.rows),[0 2]); verifyEqual(t,d.merged,'');
% A character grid from an edit box and a cell array of lines are read as their lines.
verifyTrue(t,getfield(ce.brainstem.textDifference(char({'one';'two'}),{'one','two'}),'same')); %#ok<GFLD>
% An empty line inside the text is a line.
d = ce.brainstem.textDifference(['one',newline,newline,'two'],['one',newline,'two']);
verifyEqual(t,d.rows,{'one','one';'','';'two','two'}); verifyEqual(t,d.merged,['one',newline,newline,'two']);
end

function testLongLinesContinueOnTheNextRow(t)
long = 'Linear track in the dark with reward and return point two thirds along its length';
d = ce.brainstem.textDifference(long,[long,' and more'],30);
verifyTrue(t,all(cellfun(@numel,d.rows(:)) <= 30));
verifyTrue(t,all(d.differs(:,1)));                                  % the whole line differs, on every row it takes
verifyEqual(t,strjoin(d.rows(~cellfun(@isempty,d.rows(:,1)),1)',' '),long);
verifyEqual(t,strjoin(d.rows(~cellfun(@isempty,d.rows(:,2)),2)',' '),[long,' and more']);
verifyEqual(t,d.merged,[long,newline,long,' and more']);            % the merge keeps the lines whole
end
