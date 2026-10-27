function tests=testBookmarkEditor
tests=functiontests(localfunctions);
end
function setup(t)
t.TestData.path=path;
root=fileparts(fileparts(mfilename('fullpath'))); addpath(fullfile(root,'toolboxes','GUI Layout Toolbox 2.3.5'));
t.TestData.figure=figure('Visible','off');
t.TestData.editor=ce.ui.BookmarkEditor(t.TestData.figure);
end
function teardown(t)
delete(t.TestData.figure); path(t.TestData.path);
end
function testDraftEditingAndEmptyList(t)
e=t.TestData.editor; session=struct('notes','retained'); e.setSession(session);
verifyEqual(t,e.applyTo(session),session); % Viewing does not create metadata.
e.Add.Callback([],[]); e.Add.Callback([],[]);
e.Table.Data{1,2}='Theta'; e.Table.Data{1,3}=12.5;
draft=e.applyTo(session); verifyEqual(t,draft.bookmarks(1),struct('name','Theta','time',12.5));
verifyEqual(t,draft.notes,'retained'); verifyEqual(t,numel(draft.bookmarks),2);
e.Table.Data(:,1)={true}; e.Remove.Callback([],[]);
draft=e.applyTo(session); verifyEmpty(t,draft.bookmarks);
e.setSession(session); verifyEqual(t,e.applyTo(session),session); % Discard/reload.
end
function testInvalidDraftRemainsEditable(t)
e=t.TestData.editor; session=struct('bookmarks',struct('name','A','time',1)); e.setSession(session);
e.Add.Callback([],[]); e.Table.Data{2,2}='a';
verifyError(t,@() e.applyTo(session),'ce:ui:DuplicateBookmark');
verifyEqual(t,e.Table.Data{2,2},'a');
e.Table.Data{2,2}='B'; e.Table.Data{2,3}=-1;
verifyError(t,@() e.applyTo(session),'MATLAB:expectedNonnegative');
e.Table.Data{2,3}=nan; verifyError(t,@() e.applyTo(session),'MATLAB:expectedFinite');
e.Table.Data{2,3}=2; draft=e.applyTo(session); verifyEqual(t,[draft.bookmarks.time],[1 2]);
end
function testUnsupportedSourceIsPreserved(t)
e=t.TestData.editor; session=struct('bookmarks',struct('label','A','time',1));
e.setSession(session); verifyEqual(t,e.Add.Enable,'off');
verifyError(t,@() e.applyTo(session),'ce:ui:InvalidBookmarks');
verifyTrue(t,contains(e.Status.String,'Cannot edit'));
end
