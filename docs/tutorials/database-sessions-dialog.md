---
layout: default
title: Use database dialog
parent: Tutorials
nav_order: 10
---
# Tutorial on using the database loading dialog
{: .no_toc}
Sessions described in the Buzsaki lab database can be selected in a dialog and loaded in CellExplorer. The dialog has no menu in CellExplorer any longer; open it from the Command Window. You need [database credentials]({{"/tutorials/database-tutorial/"|absolute_url}}).

1. Open the dialog:
```m
[basenames,basepaths] = ce.buzlabdb.sessionsDialog;
```
![CellExplorer database dialog](https://raw.githubusercontent.com/petersenpeter/common_resources/main/images/Cell-Explorer-database-dialog-1.png){: .mt-4}
2. Select the sessions you want to load. You can apply filters and change the sorting for easier selection. Press OK.
3. Load the cell metrics of the selected sessions and open them in CellExplorer:
```m
cell_metrics = loadCellMetricsBatch('basenames',basenames,'basepaths',basepaths);
cell_metrics = CellExplorer('metrics',cell_metrics);
```

The same dialog is used for the [reference data]({{"/tutorials/reference-data-tutorial/"|absolute_url}}): `Reference data` → `Define reference data` in CellExplorer.

There is a [tutorial for interacting with the database from the command line]({{"/tutorials/database-tutorial/"|absolute_url}}) as well. 
