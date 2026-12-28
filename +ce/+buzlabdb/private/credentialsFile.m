function file = credentialsFile
%CREDENTIALSFILE Where the Buzsaki lab database login is saved: the MATLAB preferences folder.
% BUZLABDB_CREDENTIALS_FILE names another file, for a shared computer or for tests.
file = getenv('BUZLABDB_CREDENTIALS_FILE');
if isempty(file), file = fullfile(prefdir,'buzlabdb_authentication.mat'); end
end
