function menu = addMenu(fig,host,menuLabel,menuSelectedFcn)
%ADDMENU BrainSTEM menu shared by the session editor, NeuroScope2 and CellExplorer.
%   menu = ce.ui.brainstem.addMenu(fig,host,menuLabel,menuSelectedFcn)
% host says how the owning window holds its session:
%   host.session()            current session draft           (draft hosts)
%   host.adopt(session,text)  take the session a synchronization returned and save
%                             it, so that Apply has changed both sides when it returns
%   host.file()               session file of the current selection (file hosts)
%   host.nUnits()             optional: number of units of that session, compared with
%                             the BrainSTEM standard field nUnits of the recording
%   host.log(text,priority)   the host's message log (1 Command Window, 2 message box, 4 warning box)
% The result of a synchronization is logged without a message box: the review
% window has just closed, and another modal window right after it is one more
% chance for MATLAB's Java windows to deadlock with macOS accessibility.
%   host.api                  optional connection handle; default is to sign in when used
% menuLabel/menuSelectedFcn are the host's uimenu property names for its MATLAB release.
%
% The menu shows what applies on this computer. Without the BrainSTEM MATLAB
% client it is one entry that opens the setup instructions. With it, the first two
% lines say whether you are signed in and how the session is linked (and how many
% fields wait for a review); they are read again every time the menu opens.
setupPage = 'https://cellexplorer.org/tutorials/brainstem-tutorial/#before-you-start';
checked = {'off','on'}; onOff = {'off','on'};
menu = uimenu(fig,menuLabel,'BrainSTEM','Tag','ceBrainstemMenu');
item.setup = uimenu(menu,menuLabel,'Set up BrainSTEM...',menuSelectedFcn,@(~,~) web(setupPage,'-browser'),'Tag','ceBrainstemSetup');
item.login = uimenu(menu,menuLabel,'','Enable','off','Tag','ceBrainstemLogin');
item.link = uimenu(menu,menuLabel,'','Enable','off','Tag','ceBrainstemLink');
% One entry: the review window proposes, row by row, to send, get, merge or skip,
% and every proposal can be changed there. The one-way directions are for scripts
% (ce.brainstem.push, ce.brainstem.pull).
item.synchronize = uimenu(menu,menuLabel,'Synchronize with BrainSTEM...',menuSelectedFcn,@(~,~) run('both'),'Separator','on');
item.open = uimenu(menu,menuLabel,'Open session in BrainSTEM',menuSelectedFcn,@(~,~) openSession);
item.automatic = uimenu(menu,menuLabel,'Update BrainSTEM automatically',menuSelectedFcn,@(source,~) toggleAutomatic(source), ...
    'Separator','on','Checked',checked{1+ce.brainstem.autoSyncSetting},'Tag','ceBrainstemAutoSync');
item.signIn = uimenu(menu,menuLabel,'Sign in to BrainSTEM...',menuSelectedFcn,@(~,~) signIn,'Separator','on','Tag','ceBrainstemSignIn');
item.signOut = uimenu(menu,menuLabel,'Sign out of BrainSTEM',menuSelectedFcn,@(~,~) signOut,'Separator','on','Tag','ceBrainstemSignOut');
set(menu,menuSelectedFcn,@(~,~) refresh);
refresh;

    function refresh
        % What the menu offers follows this computer's state. Never in the way of
        % the window: a state that cannot be read leaves the entries as they are.
        try
            if isfield(host,'api'), login = ce.brainstem.loginStatus(host.api);
            else, login = ce.brainstem.loginStatus;
            end
            set(item.setup,'Visible',onOff{1+~login.client});
            set([item.login,item.link,item.synchronize,item.open,item.automatic],'Visible',onOff{1+login.client});
            set(item.signIn,'Visible',onOff{1+(login.client && ~login.signedIn)});
            set(item.signOut,'Visible',onOff{1+(login.client && login.signedIn && ~isfield(host,'api'))});
            if ~login.client, return; end
            set(item.login,menuLabel,login.text);
            set(item.automatic,'Checked',checked{1+ce.brainstem.autoSyncSetting});
            link = struct('linked',false,'text','Not linked');
            try
                link = ce.brainstem.linkStatus(currentSession);
            catch
                % No session, or a session file that cannot be read: shown as not linked
            end
            set(item.link,menuLabel,['This session: ',link.text]);
            set(item.open,'Enable',onOff{1+link.linked});
        catch
        end
    end

    function session = currentSession
        if isfield(host,'file'), session = ce.brainstem.readSessionFile(host.file()); else, session = host.session(); end
    end

    function run(direction)
        try
            connection = {}; if isfield(host,'api'), connection = {'api',host.api}; end
            if isfield(host,'nUnits'), connection = [connection,{'nUnits',host.nUnits()}]; end
            if isfield(host,'chooseSession'), connection = [connection,{'chooseSession',host.chooseSession}]; end
            if isfield(host,'file')
                result = ce.ui.brainstem.synchronizeFile(host.file(),direction,connection{:});
                if ~isempty(result), host.log(result.message,1); end
            else
                [candidate,result] = ce.ui.brainstem.synchronize(host.session(),direction,connection{:});
                if isempty(candidate), refresh; return; end
                message = ce.ui.brainstem.outcomeMessage(result);
                if result.changed, host.adopt(candidate,message); else, host.log(message,1); end
            end
        catch exception
            host.log(['BrainSTEM: ',exception.message],4);
        end
        refresh;
    end

    function openSession
        try
            url = getfield(ce.brainstem.linkStatus(currentSession),'url');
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

    function signIn
        % The browser login of the BrainSTEM client. The login is kept on this
        % computer, so this is done once.
        try
            ce.brainstem.connect('interactive',true);
            host.log(getfield(ce.brainstem.loginStatus,'text'),1);
        catch exception
            host.log(['BrainSTEM: ',exception.message],4);
        end
        refresh;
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
        refresh;
    end
end
