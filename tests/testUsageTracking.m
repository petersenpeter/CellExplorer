function tests = testUsageTracking
%TESTUSAGETRACKING The usage tracking sends one well-formed event and never holds
% up the work. No request is made: webwrite is replaced by a function that notes
% how it was called. The installation id in the MATLAB preferences is left as it is.
tests = functiontests(localfunctions);
end

function setup(t)
root = fileparts(fileparts(mfilename('fullpath')));
t.TestData.path = path; t.TestData.warnings = warning;
warning('off','MATLAB:dispatcher:nameConflict');
t.TestData.hadId = ispref('GoogleAnalytics','ClientID');
t.TestData.folder = tempname; mkdir(t.TestData.folder);
fid = fopen(fullfile(t.TestData.folder,'webwrite.m'),'w');
fprintf(fid,['function answer = webwrite(url,data,options)\n', ...
    'calls = getappdata(0,''ceTestWebwrite''); calls{end+1} = {url,data,options}; setappdata(0,''ceTestWebwrite'',calls);\n', ...
    'answer = getappdata(0,''ceTestWebwriteAnswer'');\n', ...
    'if ischar(answer), error(''test:Network'',''%%s'',answer); end\nend\n']);
fclose(fid);
addpath(fullfile(root,'calc_CellMetrics'));
addpath(t.TestData.folder,'-begin');
assumeEqual(t,fileparts(which('webwrite')),t.TestData.folder,'webwrite could not be replaced.');
setappdata(0,'ceTestWebwrite',{}); setappdata(0,'ceTestWebwriteAnswer',[]);
clear trackGoogleAnalytics
end

function teardown(t)
clear trackGoogleAnalytics
path(t.TestData.path); warning(t.TestData.warnings);
if ~t.TestData.hadId && ispref('GoogleAnalytics','ClientID'), rmpref('GoogleAnalytics','ClientID'); end
if isappdata(0,'ceTestWebwrite'), rmappdata(0,'ceTestWebwrite'); end
if isappdata(0,'ceTestWebwriteAnswer'), rmappdata(0,'ceTestWebwriteAnswer'); end
if isfolder(t.TestData.folder), rmdir(t.TestData.folder,'s'); end
end

function testOneEventPerUseWithAShortTimeout(t)
keys = {'measurementID','G-TEST000000','apiSecret','se cret'};
trackGoogleAnalytics('ProcessCellMetrics',2.1,keys{:});
trackGoogleAnalytics('gui_session',1,'session',struct('general',struct),keys{:});
calls = getappdata(0,'ceTestWebwrite');
verifyEqual(t,numel(calls),2);
% Where it goes: the collection address, with the stream's id and its secret
verifyEqual(t,calls{1}{1},'https://www.google-analytics.com/mp/collect?measurement_id=G-TEST000000&api_secret=se+cret');
% What it says: an anonymous installation, one page view named after the app
sent = jsondecode(calls{1}{2});
verifyMatches(t,sent.client_id,'^\d+\.\d+$');
verifyEqual(t,sent.events.name,'page_view');
verifyEqual(t,sent.events.params.page_title,'ProcessCellMetrics');
verifyEqual(t,sent.events.params.page_location,'https://app.cellexplorer.org/ProcessCellMetrics');
verifyEqual(t,sent.events.params.app_version,'2.1');
verifyMatches(t,sent.events.params.session_id,'^\d+$'); verifyGreaterThan(t,sent.events.params.engagement_time_msec,0);
verifyEqual(t,sent.device.browser,'MATLAB');
verifySubstring(t,calls{1}{2},'"events":[{');                                 % a list of events, also when it is one
% The same installation and the same session on the next use; nothing about the session passed in
again = jsondecode(calls{2}{2});
verifyEqual(t,again.client_id,sent.client_id); verifyEqual(t,again.events.params.session_id,sent.events.params.session_id);
verifyEqual(t,again.events.params.page_title,'gui_session');
verifyEmpty(t,setdiff(fieldnames(again),{'client_id';'events';'device';'user_location'}));
% It waits two seconds at most
verifyLessThanOrEqual(t,calls{1}{3}.Timeout,2); verifyEqual(t,char(calls{1}{3}.MediaType),'application/json');
end

function testTheCountryIsTheOneOfTheComputersTimeZone(t)
% Named in the event, because Google Analytics does not work out where such a
% request comes from. The country only, from the table that comes with the function.
moment = datetime('now','TimeZone','local'); zone = char(moment.TimeZone);
listed = textscan(fileread(fullfile(fileparts(which('trackGoogleAnalytics')),'timeZoneCountries.tsv')),'%s%s','Delimiter','\t','CommentStyle','#');
verifyGreaterThan(t,numel(listed{1}),500); verifyEqual(t,numel(listed{1}),numel(unique(listed{1})));
verifyTrue(t,all(cellfun(@(code) ~isempty(regexp(code,'^[A-Z]{2}$','once')),listed{2})));
known = containers.Map(listed{1},listed{2});
verifyEqual(t,{known('Europe/Copenhagen'),known('America/New_York'),known('Asia/Calcutta'),known('US/Pacific')},{'DK','US','IN','US'});
verifyFalse(t,known.isKey('UTC'));
trackGoogleAnalytics('CellExplorer',2,'measurementID','G-TEST000000','apiSecret','secret');
calls = getappdata(0,'ceTestWebwrite'); sent = jsondecode(calls{1}{2});
if known.isKey(zone)
    verifyEqual(t,sent.user_location,struct('country_id',known(zone)));
else
    verifyFalse(t,isfield(sent,'user_location'));          % a zone without a country: no place is named
end
end

function testNothingIsSentUntilItIsSetUpAndAFailureIsNotRepeated(t)
% The measurement id and the secret that come with the function decide. Without
% them nothing is sent; with them, these calls send.
source = fileread(which('trackGoogleAnalytics'));
setUp = isempty(regexp(source,'measurementID = '''';','once')) && isempty(regexp(source,'apiSecret = '''';','once'));
trackGoogleAnalytics('CellExplorer',2);
verifyEqual(t,numel(getappdata(0,'ceTestWebwrite')),double(setUp));
% Not answered (no internet): that call returns, and no later call tries again.
clear trackGoogleAnalytics; setappdata(0,'ceTestWebwrite',{});
keys = {'measurementID','G-TEST000000','apiSecret','secret'};
setappdata(0,'ceTestWebwriteAnswer','no connection');
trackGoogleAnalytics('NeuroScope2',1,keys{:});
trackGoogleAnalytics('NeuroScope2',1,keys{:}); trackGoogleAnalytics('CellExplorer',2,keys{:});
verifyEqual(t,numel(getappdata(0,'ceTestWebwrite')),1);
% A problem of any other kind is no error either.
clear trackGoogleAnalytics
trackGoogleAnalytics('CellExplorer',2,'unknownOption',1);
verifyEqual(t,numel(getappdata(0,'ceTestWebwrite')),1);
end

function testValidationAsksTheValidationServerAndSaysWhatItObjectsTo(t)
keys = {'measurementID','G-TEST000000','apiSecret','secret','validate',true};
setappdata(0,'ceTestWebwriteAnswer',struct('validationMessages',[]));
verifyEmpty(t,trackGoogleAnalytics('CellExplorer',2,keys{:}));
calls = getappdata(0,'ceTestWebwrite');
verifySubstring(t,calls{1}{1},'/debug/mp/collect?');
verifyEqual(t,getfield(jsondecode(calls{1}{2}),'validation_behavior'),'ENFORCE_RECOMMENDATIONS'); %#ok<GFLD>
objection = struct('fieldPath','client_id','description','has invalid format','validationCode','VALUE_INVALID');
setappdata(0,'ceTestWebwriteAnswer',struct('validationMessages',objection));
verifyEqual(t,trackGoogleAnalytics('CellExplorer',2,keys{:}),objection);
% Asked to check, a failed request is said, and does not switch the tracking off.
setappdata(0,'ceTestWebwriteAnswer','no connection');
verifyError(t,@() trackGoogleAnalytics('CellExplorer',2,keys{:}),'test:Network');
setappdata(0,'ceTestWebwriteAnswer',[]); before = numel(getappdata(0,'ceTestWebwrite'));
trackGoogleAnalytics('CellExplorer',2,keys{1:4});
verifyEqual(t,numel(getappdata(0,'ceTestWebwrite')),before+1);
end
