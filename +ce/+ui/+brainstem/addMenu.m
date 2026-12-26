function menu = addMenu(fig,host,menuLabel,menuSelectedFcn)
%ADDMENU BrainSTEM menu shared by the session editor, NeuroScope2 and CellExplorer.
%   menu = ce.ui.brainstem.addMenu(fig,host,menuLabel,menuSelectedFcn)
% host says how the owning window holds its session:
%   host.session()            current session draft           (draft hosts)
%   host.adopt(session,text)  take an updated draft; saving stays the host's step
%   host.file()               session file of the current selection (file hosts)
%   host.nUnits()             optional: number of units of that session, compared with
%                             the BrainSTEM standard field nUnits of the recording
%   host.log(text,priority)   the host's message log (1 Command Window, 2 message box, 4 warning box)
% The result of a synchronization is logged without a message box: the review
% window has just closed, and another modal window right after it is one more
% chance for MATLAB's Java windows to deadlock with macOS accessibility.
%   host.api                  optional connection handle; default is to sign in when used
% menuLabel/menuSelectedFcn are the host's uimenu property names for its MATLAB release.
menu = uimenu(fig,menuLabel,'BrainSTEM','Tag','ceBrainstemMenu');
% One entry: the review window proposes, row by row, to send, get, merge or skip,
% and every proposal can be changed there. The one-way directions are for scripts
% (ce.brainstem.push, ce.brainstem.pull).
uimenu(menu,menuLabel,'Synchronize with BrainSTEM...',menuSelectedFcn,@(~,~) run('both'));
uimenu(menu,menuLabel,'Open session in BrainSTEM',menuSelectedFcn,@(~,~) openSession,'Separator','on');
checked = {'off','on'};
uimenu(menu,menuLabel,'Update BrainSTEM automatically',menuSelectedFcn,@(source,~) toggleAutomatic(source), ...
    'Separator','on','Checked',checked{1+ce.brainstem.autoSyncSetting},'Tag','ceBrainstemAutoSync');
uimenu(menu,menuLabel,'Sign out of BrainSTEM',menuSelectedFcn,@(~,~) signOut,'Separator','on');

    function run(direction)
        try
            connection = {}; if isfield(host,'api'), connection = {'api',host.api}; end
            if isfield(host,'nUnits'), connection = [connection,{'nUnits',host.nUnits()}]; end
            if isfield(host,'file')
                result = ce.ui.brainstem.synchronizeFile(host.file(),direction,connection{:});
                if ~isempty(result), host.log(result.message,1); end
            else
                [candidate,result] = ce.ui.brainstem.synchronize(host.session(),direction,connection{:});
                if isempty(candidate), return; end
                message = ce.ui.brainstem.outcomeMessage(result);
                if result.changed, host.adopt(candidate,message); else, host.log(message,1); end
            end
        catch exception
            host.log(['BrainSTEM: ',exception.message],4);
        end
    end

    function openSession
        try
            if isfield(host,'file'), session = ce.brainstem.readSessionFile(host.file()); else, session = host.session(); end
            url = ce.brainstem.sessionUrl(session);
            if isempty(url)
                host.log('This session is not linked to BrainSTEM yet. Synchronize it first.',2);
            else
                web(url,'-browser');
            end
        catch exception
            host.log(['BrainSTEM: ',exception.message],4);
        end
    end

    function toggleAutomatic(source)
        % Linked sessions are kept the same as BrainSTEM without a review when
        % ProcessCellMetrics processes them and when the session editor or NeuroScope2
        % saves them (ce.brainstem.autoSyncSetting). The setting is kept for this user
        % on this computer.
        try
            enabled = ce.brainstem.autoSyncSetting(~ce.brainstem.autoSyncSetting);
            set(source,'Checked',checked{1+enabled});
        catch exception
            host.log(['BrainSTEM: ',exception.message],4);
        end
    end

    function signOut
        try
            if isempty(which('brainstem.logout'))
                error('ce:brainstem:ClientMissing','The BrainSTEM MATLAB client is not on the path.');
            end
            brainstem.logout();
            host.log('Signed out of BrainSTEM on this computer.',2);
        catch exception
            host.log(['BrainSTEM: ',exception.message],4);
        end
    end
end
