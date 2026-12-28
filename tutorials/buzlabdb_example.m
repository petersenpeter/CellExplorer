%% % % % % % % % % % % % % % % % % % % % % % % % % % % % %
% Load meta data for single session
% % % % % % % % % % % % % % % % % % % % % % % % % % % % %
% Please sign in once and define relevant local paths before running these examples:
ce.buzlabdb.login % asks for your user name and password once; saved outside the CellExplorer folder
edit ce.buzlabdb.localRepositories

%% Load session from db

sessionName = 'ham34_153-155_amp';
sessions = ce.buzlabdb.loadSessions('sessionName',sessionName);
session = sessions{1};

%% % % % % % % % % % % % % % % % % % % % % % % % % % % % %
% Load and set session parameters

[session, basename, basepath] = ce.buzlabdb.setSession('sessionName',sessionName);

%% % % % % % % % % % % % % % % % % % % % % % % % % % % % %
% Inspecting and editing local session metadata

session = gui_session(session);

%% % % % % % % % % % % % % % % % % % % % % % % % % % % % %
% Load all aninals in database with related meta data

animals = ce.buzlabdb.loadTable('animals');

%% % % % % % % % % % % % % % % % % % % % % % % % % % % % %
% Load all silicon probes

siliconprobes = ce.buzlabdb.loadTable('species'); % Examples: siliconprobes, projects

%% % % % % % % % % % % % % % % % % % % % % % % % % % % % %
% Save session metadata from data to database

session = ce.buzlabdb.uploadSession(session);

%% % % % % % % % % % % % % % % % % % % % % % % % % % % % %
% Example as to loading spikes via database/metadata

spikes = loadSpikes('session',session);

%% % % % % % % % % % % % % % % % % % % % % % % % % % % % %
% Running the CellExplorer pipeline via the db

cell_metrics = ProcessCellMetrics('sessionName',sessionName);
cell_metrics = CellExplorer('metrics',cell_metrics);

%% % % % % % % % % % % % % % % % % % % % % % % % % % % % %
% Running the CellExplorer directly via the db

cell_metrics = CellExplorer('sessionName',sessionName);

%% Crete session in database
session.general.name
session = ce.buzlabdb.createSession(session);
success = ce.buzlabdb.uploadSession(session);

%% % Scanning a directory for new sessions
Investigator_directory = 'FernandezRuiz_Oliva'; % BerenyiT
[bz_datasets,bz_datasets_excluded] = db_scan_repository_and_submit_collection(Dataset_directory,NYU_share_path);

basepath = fullfile(basepaths,sessionName);
session = sessionTemplate(basepath);
session = gui_session(session);
session = ce.buzlabdb.createSession(session);
success = ce.buzlabdb.uploadSession(session);
