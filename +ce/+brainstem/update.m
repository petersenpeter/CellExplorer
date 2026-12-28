function [session,report] = update(source,varargin)
%UPDATE Send what changed in a session to BrainSTEM, after processing.
%
%   [session,report] = ce.brainstem.update(basepath,Name,Value)
%   [session,report] = ce.brainstem.update(session,Name,Value)
%
% For the end of a processing run; ce.brainstem.loadSession is its counterpart at
% the start, and ProcessCellMetrics calls both itself (without a unit count,
% unless it is run with 'submitToBrainSTEM',true). source is a basepath, a
% *.session.mat file or a session struct.
%
% For a session that is linked to BrainSTEM it sends, without a question:
%   what the data files say: the recording details, the times of the epochs
%   BrainSTEM has, and the number of units
%   every value that was changed only in the session since the last
%   synchronization: notes, date and time, channel tags, epoch names
% A value that BrainSTEM changed as well, a value that differs and was never
% synchronized, and whatever would create a record (a new epoch, a data storage
% link) is not sent. It is named, and waits for a review (BrainSTEM menu,
% Synchronize with BrainSTEM), and is kept in the session's link, where the
% BrainSTEM menu and the session editor show it (ce.brainstem.linkStatus).
% The session editor and NeuroScope2 call this function when they save.
%
% It never stops the processing: no browser, no dialog, no error. A session that
% is not linked, a computer without the BrainSTEM client or without a saved
% BrainSTEM login, and a BrainSTEM that cannot be reached leave everything as it
% is. An update that could not be made is not lost: the next one compares again
% and sends what differs then.
%
%   'nUnits'   number of single units kept after spike sorting and curation.
%              'auto' (default) reads it from the session's cell metrics file,
%              else from its spikes file. [] sends no count.
%   'save'     true (default) to save the session file when source is a path and
%              the link changed. The save keeps a copy of the previous file.
%   'api'      handle from ce.brainstem.connect (default: the saved login for the
%              server the session is linked to)
%   'verbose'  true (default) to print one line when something was sent or is
%              left for a review
%
%   report.status   'off' | 'notLinked' | 'noClient' | 'notSignedIn' | 'inSync' |
%                   'sent' | 'needsReview' | 'failed' | 'paused'
%                   'paused': BrainSTEM could not be reached less than ten minutes
%                   ago and was not tried again
%   report.written  descriptions of the BrainSTEM writes
%   report.saved    the session file, when it was saved here
%   report.message  one or two sentences for the user
%
% session is the session with its updated link, or [] when source names no
% session file. Switched off with ce.brainstem.autoSyncSetting(false).
% See also ce.brainstem.loadSession, ce.brainstem.sync, ce.brainstem.linkStatus.
report = struct('status','off','written',{{}},'saved','','message','');
session = []; verbose = true;
try
    p = inputParser;
    addParameter(p,'nUnits','auto',@(x) isempty(x) || strcmp(x,'auto') || (isnumeric(x) && isscalar(x)));
    addParameter(p,'save',true,@(x) islogical(x) && isscalar(x));
    addParameter(p,'api',[],@(x) isempty(x) || isstruct(x));
    addParameter(p,'verbose',true,@(x) islogical(x) && isscalar(x));
    parse(p,varargin{:});
    verbose = p.Results.verbose;
    file = ''; revision = '';
    if isstruct(source), session = source;
    else, [session,file,revision] = ce.brainstem.readSessionFile(source);
    end
    if ~ce.brainstem.autoSyncSetting, return; end
    link = ce.brainstem.linkStatus(session);
    if ~link.linked
        % Said only to someone who uses BrainSTEM on this computer.
        report.status = 'notLinked';
        if signedIn(p.Results.api)
            report.message = sprintf(['Session "%s" is not linked to BrainSTEM, so nothing was sent. Link it with ', ...
                'Synchronize with BrainSTEM in a BrainSTEM menu.'],name(session));
            if verbose, fprintf('%s\n',report.message); end
        end
        return
    end
    count = p.Results.nUnits;
    if ischar(count), count = storedUnitCount(session); end
    [updated,sync] = ce.brainstem.autoSync(session,'nUnits',count,'api',p.Results.api,'verbose',false);
    report.status = sync.status; report.written = sync.written; report.message = sync.message;
    changed = ~isequaln(updated,session);
    session = updated;
    if p.Results.save && ~isempty(file) && changed
        try
            receipt = ce.brainstem.saveSessionFile(session,file,revision);
            report.saved = receipt.file; report.message = [report.message,' The session file was saved.'];
        catch exception
            % BrainSTEM has the values; only the link's bookkeeping is not on disk. The
            % next update compares again and finds the two the same.
            report.message = sprintf('%s The session file was not saved: %s',report.message,exception.message);
        end
    end
    % A failed update has already been said as a warning.
    if verbose && ~isempty(report.message) && ~strcmp(sync.status,'failed'), fprintf('%s\n',report.message); end
catch exception
    % The end of a processing run never fails because of BrainSTEM.
    report.status = 'failed'; report.saved = '';
    report.message = sprintf('BrainSTEM was not updated: %s',exception.message);
    if verbose, fprintf('%s\n',report.message); end
end
end

function tf = signedIn(api)
tf = ~isempty(api);
if tf || isempty(which('brainstem.load')) || isempty(which('brainstem.save')), return; end
try
    ce.brainstem.connect('interactive',false);
    tf = true;
catch
end
end

function text = name(session)
text = '';
if isfield(session,'general') && isstruct(session.general) && isscalar(session.general), text = textValue(session.general,'name'); end
end
