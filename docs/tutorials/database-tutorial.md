---
layout: default
title: Use database from terminal
parent: Tutorials
nav_order: 18
---
# Database tutorial
{: .no_toc}

{: .important}
> The Buzsaki lab database is kept for existing users and for the reference data. Its functions are in the package `ce.buzlabdb` (before: `db_*` functions in the `db` folder), and it no longer has menus in CellExplorer, NeuroScope2 and the session editor. To exchange session metadata with a lab notebook, use [BrainSTEM](https://cellexplorer.org/tutorials/brainstem-tutorial/).

The public data in the database can be loaded as reference data, and can be accessed without providing credentials, but login credentials are necessary for full functionality of the database. This tutorial will show you the preparatory steps to use the database and various interactions. If you are using the public data, you can skip step 1-2.

1. Sign in with your [buzsakilab.com](https://buzsakilab.com/wp/database/) credentials
```m
ce.buzlabdb.login
```
You are asked for your user name and password once. They are saved in your MATLAB preferences folder, outside the CellExplorer folder, so they are never part of the repository and survive updates. `ce.buzlabdb.logout` removes them. On a server or cluster, set the environment variables `BUZLABDB_USERNAME` and `BUZLABDB_PASSWORD` instead.

If you used to keep your credentials in `db_credentials.m`, sign in once with `ce.buzlabdb.login`; that file is no longer used.
2. Define paths to data repositories
Paths are generated from the repository definition in the database. Here you need to define the root path for each repository in `ce.buzlabdb.localRepositories`. To use the `NYUshare_Datasets` (the NYU share dataset directory), you must define the system path to the repository, e.g.:
```m
repositories.NYUshare_Datasets = '/Volumes/buzsakilab/Buzsakilabspace/Datasets';
```
3. Load session from database
   1. Load single session by filtering by a `sessionName`
```m
sessionName = 'Peter_MS13_171129_105507_concat';
sessions = ce.buzlabdb.loadSessions('sessionName',sessionName);
session = sessions{1};
```
   1. Load and set session parameters
```m
sessionName = 'Peter_MS13_171129_105507_concat';
[session, basename, basepath] = ce.buzlabdb.setSession('sessionName',sessionName);
```
4. Inspect and edit the session metadata if necessary
```m
session = gui_session(session);
```
5. Load spikes via database/metadata
```m
spikes = loadSpikes('session',session);
```
6. Loading via database/metadata
   1. Run the processing pipeline and CellExplorer from `sessionName`
```m
cell_metrics = ProcessCellMetrics('sessionName',sessionName);
cell_metrics = CellExplorer('metrics',cell_metrics);
```
   1. Run CellExplorer directly from `sessionName`
```m
cell_metrics = CellExplorer('sessionName',sessionName);
```
   1. Run CellExplorer from list of `sessionNames`
```m
sessionNames = {'ham11_27-29_amp','ham11_34-36_amp'};
cell_metrics = loadCellMetricsBatch('sessions',sessionNames);
cell_metrics = CellExplorer('metrics',cell_metrics);
```

Please see the tutorial for [how to interact with the database from CellExplorer]({{"/tutorials/database-sessions-dialog/"|absolute_url}}) as well.
