---
layout: default
title: Reference data
parent: Public data
nav_order: 1
---
# Download and use our public data in CellExplorer
Any sessions located in the repository **NYUshare_Datasets** is publicly available and can be downloaded and loaded automatically in CellExplorer, without database credentials. Upon request the data will be downloaded from the [Globus collection of the Buzsaki lab's public datasets](https://app.globus.org/file-manager?origin_id=188a6110-96db-11eb-b7a9-f57b2d55370d&origin_path=%2F), over HTTPS and without a Globus login, and saved to the local CellExplorer directory `referenceData/` for future access. Be patient when downloading the data as some sessions are very large (up to hundreds of MB). Once downloaded you can project the reference data onto the current active session. This allows for direct comparison of your data with out public sessions spanning many brain regions, tasks and manipulations.

![Reference data dialog](https://raw.githubusercontent.com/petersenpeter/common_resources/main/images/referenceDataDialog.png)

## Plotting options for reference data
The various plotting options for the reference data. A. A representation of a session without reference data. B. Image data: 2-D colored density map. C. Scatter data: scatter points `x`. D. Histogram data: histogram curves along x and y axes.

![Reference data representations](https://raw.githubusercontent.com/petersenpeter/common_resources/main/images/referenceData_noRef.png)

## Exploring reference data
Once the data is loaded in CellExplorer as reference data, you can directly explore the reference data by selecting _Explore reference data_ from the _Reference data_ menu in CellExplorer. Please see [this tutorial](/tutorials/reference-data-tutorial/) on using reference data in CellExplorer.