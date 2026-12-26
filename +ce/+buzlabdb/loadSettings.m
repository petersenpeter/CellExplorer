function db_settings = loadSettings
% function for loading local settings used for connecting to the Buzsakilab metadata-database
%
% By Peter Petersen
% petersen.peter@gmail.com
% Last edited: 18-08-2019

% Server path
db_settings.address = 'https://buzsakilab.com/wp/wp-json/frm/v2/';

% Authentication info
db_settings.credentials = ce.buzlabdb.credentials;

% Local repositories
db_settings.repositories = ce.buzlabdb.localRepositories;
