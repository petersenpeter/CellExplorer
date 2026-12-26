function tests = testBuzlabdbCredentials
%TESTBUZLABDBCREDENTIALS The Buzsaki lab database login is kept outside the repository.
% No network. The saved login is redirected to a temporary file, so the login on
% this computer is never read or changed, and the environment is put back.
tests = functiontests(localfunctions);
end

function setup(t)
t.TestData.names = {'BUZLABDB_USERNAME','BUZLABDB_PASSWORD','BUZLABDB_CREDENTIALS_FILE'};
t.TestData.values = cellfun(@getenv,t.TestData.names,'UniformOutput',false);
t.TestData.folder = tempname; mkdir(t.TestData.folder);
setenv('BUZLABDB_USERNAME',''); setenv('BUZLABDB_PASSWORD','');
setenv('BUZLABDB_CREDENTIALS_FILE',fullfile(t.TestData.folder,'login.mat'));
end

function teardown(t)
cellfun(@setenv,t.TestData.names,t.TestData.values);
if isfolder(t.TestData.folder), rmdir(t.TestData.folder,'s'); end
end

function testWithoutALoginTheDatabaseIsInactive(t)
verifyEqual(t,ce.buzlabdb.credentials,struct('username','user','password','password'));
verifyFalse(t,ce.buzlabdb.isActive);
settings = ce.buzlabdb.loadSettings;
verifyEqual(t,settings.credentials.username,'user');
end

function testLoginIsSavedOutsideTheRepositoryAndRemovedByLogout(t)
file = getenv('BUZLABDB_CREDENTIALS_FILE');
evalc('ce.buzlabdb.login('' peter '',''s3cret pass'')');
verifyTrue(t,isfile(file));
verifyEqual(t,ce.buzlabdb.credentials,struct('username','peter','password','s3cret pass'));
verifyTrue(t,ce.buzlabdb.isActive);
settings = ce.buzlabdb.loadSettings;
verifyEqual(t,settings.credentials.password,'s3cret pass');
if ~ispc
    [~,attributes] = fileattrib(file);
    verifyEqual(t,double([attributes.UserRead,attributes.UserWrite,attributes.GroupRead,attributes.OtherRead]),[1 1 0 0]);
end
% Nothing is written into the package, and the tracked file holds no login.
package = fileparts(which('ce.buzlabdb.credentials'));
verifyFalse(t,startsWith(file,package));
verifyEmpty(t,strfind(fileread(fullfile(package,'credentials.m')),'s3cret'));

text = evalc('ce.buzlabdb.logout');
verifySubstring(t,text,'removed');
verifyFalse(t,isfile(file)); verifyFalse(t,ce.buzlabdb.isActive);
verifySubstring(t,evalc('ce.buzlabdb.logout'),'No saved login');
end

function testEnvironmentTakesPrecedenceAndNeedsBothValues(t)
evalc('ce.buzlabdb.login(''saved'',''one'')');
setenv('BUZLABDB_USERNAME','cluster');
verifyEqual(t,getfield(ce.buzlabdb.credentials,'username'),'saved');   % one variable alone is not a login
setenv('BUZLABDB_PASSWORD','two');
verifyEqual(t,ce.buzlabdb.credentials,struct('username','cluster','password','two'));
evalc('ce.buzlabdb.logout');
verifyTrue(t,ce.buzlabdb.isActive);                                       % the environment still signs in
end

function testBadInputAndUnreadableFilesNeverSignIn(t)
verifyError(t,@() ce.buzlabdb.login('peter',''),'ce:buzlabdb:InvalidArguments');
verifyError(t,@() ce.buzlabdb.login('peter'),'ce:buzlabdb:InvalidArguments');
verifyFalse(t,isfile(getenv('BUZLABDB_CREDENTIALS_FILE')));
fid = fopen(getenv('BUZLABDB_CREDENTIALS_FILE'),'w'); fprintf(fid,'not a MAT file'); fclose(fid);
verifyEqual(t,getfield(ce.buzlabdb.credentials,'username'),'user');
authentication = struct('username',7,'password','x');
save(getenv('BUZLABDB_CREDENTIALS_FILE'),'authentication');
verifyFalse(t,ce.buzlabdb.isActive);
end
