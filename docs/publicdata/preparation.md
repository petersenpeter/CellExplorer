---
layout: default
title: Setup access
parent: Public data
nav_order: 3
---
# Setup database access
{: .no_toc}
To have full access to the [Buzsaki lab databank](https://buzsakilab.com/wp/database/) with CellExplorer, there are two necessary steps you have to do in Matlab: add your credentials and define the repository paths. Public reference data can still be used without credentials. 

{: .important}
This page is mostly dedicated to lab members. There is no need to setup db access if you do not already have an account. 

### 1. Add your db credentials
Once CellExplorer has been added to your Matlab Set Path, sign in with your buzsakilab.com credentials. In the Matlab Command Window type:
```m
ce.buzlabdb.login
```
You are asked for your user name and password once. They are saved in your MATLAB preferences folder, outside the CellExplorer folder, so they are never part of the repository and survive updates. `ce.buzlabdb.logout` removes them. On a server or cluster, set the environment variables `BUZLABDB_USERNAME` and `BUZLABDB_PASSWORD` instead.

If you used to keep your credentials in `db_credentials.m`, sign in once with `ce.buzlabdb.login`; that file is no longer used.
### 2. Define paths to data repositories
Paths are generated from the [repository](https://buzsakilab.com/wp/repositories/) definition in the database. Here you need to define the root path for each repository in [ce.buzlabdb.localRepositories](https://github.com/petersenpeter/CellExplorer/blob/master/+ce/+buzlabdb/localRepositories.m). To use the NYUshare_Datasets (the NYU share dataset directory), you must define the system path to the repository, e.g.:

```m
repositories.NYUshare_Datasets = '/Volumes/buzsakilab/Buzsakilabspace/Datasets';
```
Likewise to link to data located in NYUshare_Peter, provide the system path to the repository:
```m
repositories.NYUshare_Peter = '/Volumes/buzsakilab/peterp03/IntanData';
```
This system allows you to define paths that are specific to each computer-system and separates system-access from the data storage solution, which could be a local drive hard drive, a centralized network storage, or another storage solutions.

### 3. Test db connection
Now you can test the connection by typing:
```m
sessionTest = 'Peter_MS10_170307_154746_concat';
sessions = ce.buzlabdb.loadSessions('sessionName',sessionTest);
session = sessions{1};
```
If succesfull it will create the session struct in your workspace containing metadata for that session. You can learn more about the data structure and format [here]({{"/datastructure/data-structure-and-format/"|absolute_url}}).

{: .note}
> There are a couple of database example calls in the Matlab script [buzlabdb_example.m](https://github.com/petersenpeter/CellExplorer/blob/master/tutorials/buzlabdb_example.m) located in the tutorials folder.
