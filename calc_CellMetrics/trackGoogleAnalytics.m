function messages = trackGoogleAnalytics(appName,appVersion,varargin)
%TRACKGOOGLEANALYTICS Anonymous count of usage: one event per use of an app, to Google Analytics 4.
%
%   trackGoogleAnalytics(appName,appVersion)
%
% Sent with the Measurement Protocol of Google Analytics 4: one page view named
% after the app (ProcessCellMetrics, CellExplorer, NeuroScope2, gui_session), so
% that the property's "Pages and screens" report counts the uses of each app. The
% events go to a data stream of their own, "CellExplorer - MATLAB", with the
% address app.cellexplorer.org: a label only, no page is loaded from it. They
% are kept apart from the visitors of the website that way.
%
% What is sent: a random id of this MATLAB installation (kept in the MATLAB
% preferences; it says nothing about the user or the computer), the name and
% version of the app, the MATLAB release and language, the kind of computer
% (operating system and its version, processor architecture and screen size), and
% the country, read from the time zone the computer is set to. No IP address is
% looked up or passed on, nothing more precise than the country is sent, and no
% file names, no paths, no session or cell data.
%
% It is never in the way of the work. Nothing is sent without the measurement id
% and the API secret below. The request waits at most two seconds for an
% answer, and when it fails (no internet, a network that drops the request) it is
% not tried again in this MATLAB session, so being offline costs one short wait
% and not one at every window and every run. No error is ever raised.
%
% To set it up: in Google Analytics, Admin > Data collection and modification >
% Data streams > (a web stream) gives the measurement id (G-...), and Measurement
% Protocol API secrets > Create on that stream gives the secret. Then check the
% request with
%   messages = trackGoogleAnalytics('CellExplorer',1,'validate',true)
% which sends it to Google's validation server instead (nothing is recorded) and
% returns what that server objects to; empty means the request is well formed.
% To see the parameters app_name, app_version and matlab_release in reports,
% register them as event-scoped custom dimensions in the property.
%
%   'metrics', 'session'          accepted for the callers that pass them; not sent
%   'measurementID', 'apiSecret'  instead of the ones below
%   'validate'                    true to ask the validation server (default false)

measurementID = 'G-24P4FDXT7E';   % the web data stream "CellExplorer - MATLAB" (app.cellexplorer.org)
apiSecret = 'YxNxOvbbQLSlVYBsFHC2Xg';   % Measurement Protocol API secret of that data stream. It can only add events;
                                        % if it is misused, revoke it in the stream's settings and put a new one here
% Where the events are collected. 'https://region1.google-analytics.com' collects them in the EU.
server = 'https://www.google-analytics.com';

persistent unreachable sessionID
messages = [];
validate = false;
try
    p = inputParser;
    addParameter(p,'metrics',[],@isstruct); % cell_metrics struct
    addParameter(p,'session',[],@isstruct); % session metadata struct
    addParameter(p,'measurementID','',@ischar);
    addParameter(p,'apiSecret','',@ischar);
    addParameter(p,'validate',false,@(x) islogical(x) && isscalar(x));
    parse(p,varargin{:})
    validate = p.Results.validate;
    if ~isempty(p.Results.measurementID), measurementID = p.Results.measurementID; end
    if ~isempty(p.Results.apiSecret), apiSecret = p.Results.apiSecret; end
    if ~validate && (isempty(measurementID) || isempty(apiSecret)), return; end   % not set up: nothing is sent
    if ~validate && ~isempty(unreachable) && unreachable, return; end

    % One session per MATLAB session. With it and an engagement time the events
    % count as user activity, in the Realtime report too.
    if isempty(sessionID), sessionID = sprintf('%.0f',posixtime(datetime('now','TimeZone','UTC'))); end
    appName = char(appName);
    event.name = 'page_view';
    event.params = struct('page_title',appName,'page_location',['https://app.cellexplorer.org/',appName], ...
        'app_name',appName,'app_version',num2str(appVersion),'matlab_release',version('-release'), ...
        'session_id',sessionID,'engagement_time_msec',100);
    body = struct('client_id',installationID,'events',{{event}},'device',device);
    % Google Analytics does not work out where a request of this kind comes from.
    % The country is named here, as the computer's time zone tells it.
    country = countryOfTimeZone;
    if ~isempty(country), body.user_location = struct('country_id',country); end

    path = '/mp/collect'; wait = 2;
    if validate
        path = '/debug/mp/collect'; wait = 15;
        body.validation_behavior = 'ENFORCE_RECOMMENDATIONS';
    end
    url = sprintf('%s%s?measurement_id=%s&api_secret=%s',server,path,urlencode(measurementID),urlencode(apiSecret));
    options = weboptions('MediaType','application/json','RequestMethod','post','Timeout',wait);
    answer = webwrite(url,jsonencode(body),options);
    if validate
        messages = struct('fieldPath',{},'description',{},'validationCode',{});
        if isstruct(answer) && isfield(answer,'validationMessages') && ~isempty(answer.validationMessages)
            messages = answer.validationMessages;
        end
    end
catch problem
    % Asked to check the request, a problem is the answer; otherwise it is silent.
    if validate, rethrow(problem); end
    unreachable = true;
end
end

function id = installationID
% A random id for this MATLAB installation, made once and kept in the MATLAB
% preferences (the one the earlier tracking used, where there is one), in the form
% Google Analytics expects of a client id: two numbers with a point between them.
group = 'GoogleAnalytics'; name = 'ClientID';
kept = '';
if ispref(group,name), kept = char(getpref(group,name)); end
if isempty(kept)
    try
        kept = char(java.util.UUID.randomUUID.toString);
    catch
        [~,kept] = fileparts(tempname);       % MATLAB without Java
    end
    setpref(group,name,kept);
end
digits = regexprep(lower(kept),'[^0-9a-f]','');
digits = [digits,repmat('0',1,max(0,16-numel(digits)))];
id = sprintf('%.0f.%.0f',hex2dec(digits(1:8)),hex2dec(digits(9:16)));
end

function country = countryOfTimeZone
% The country of the time zone this computer is set to, as a two-letter code; ''
% when the zone has no country (UTC) or is not known. Read from the table beside
% this file, which comes from the IANA time zone database. A computer set to
% another country's time zone counts for that country; where several countries
% share one zone, and on Windows where one time zone setting covers several
% countries, it is the country the table or the system picks for that zone.
persistent countries
country = '';
zone = '';
try
    moment = datetime('now','TimeZone','local'); zone = char(moment.TimeZone);
catch
end
if isempty(zone)
    try
        zone = char(java.util.TimeZone.getDefault().getID());
    catch
    end
end
if isempty(zone), return; end
if isempty(countries)
    countries = containers.Map('KeyType','char','ValueType','char');
    listed = textscan(fileread(fullfile(fileparts(mfilename('fullpath')),'timeZoneCountries.tsv')),'%s%s', ...
        'Delimiter','\t','CommentStyle','#');
    for index = 1:numel(listed{1}), countries(listed{1}{index}) = listed{2}{index}; end
end
if countries.isKey(zone), country = countries(zone); end
end

function about = device
% The computer as Google Analytics describes a device. MATLAB stands where a web
% page has its browser.
if ismac, system = 'Macintosh'; brand = 'Apple'; elseif ispc, system = 'Windows'; brand = 'PC'; else, system = 'Linux'; brand = 'PC'; end
release = '';
try
    release = char(java.lang.System.getProperty('os.version'));
catch
end
if isempty(release), release = 'unknown'; end
screen = get(0,'ScreenSize');
about = struct('category','desktop','language',lower(strrep(char(get(0,'Language')),'_','-')), ...
    'screen_resolution',sprintf('%.0fx%.0f',screen(3),screen(4)),'operating_system',system, ...
    'operating_system_version',release,'model',computer('arch'),'brand',brand, ...
    'browser','MATLAB','browser_version',version('-release'));
end
