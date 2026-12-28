---
layout: default
title: Menu bar
parent: NeuroScope2
grand_parent: Graphical interfaces
nav_order: 3
---

# NeuroScope2 Menu Bar
{: .no_toc}
Here is a detailed description of each of the menu elements of NeuroScope2. 

## Menu Bar elements
{: .no_toc .text-delta }

1. TOC
{:toc}


### NeuroScope2

| Elements | Description       | 
|:-------------|:------------------|
| About NeuroScope2 | Shows dialog with basic info about NeuroScope2 |
| Benchmark NeuroScope2 | Perform a benchmark of NeuroScope2 testing its performance with a variable number of channels and windows widths |
| Perform test suite of NeuroScope2 | Performs tests of most actions available in the side menu. The test suite can also be executed from the terminal by providing the parameter as an input: `NeuroScope2('performTestSuite',true)`. |
| Quit               | Quit NeuroScope2. This will save automatically save the session metadata. Closing the main window has the same effect. |


### File

| Elements | Description       | 
|:-------------|:------------------|
| Load session from folder              | Opens a file dialog where you can select a folder to load | 
| Load session from file                | Opens a file dialog where you can select a file to load | 
| Recent sessions...                    | Shows a list of recently active sessions. | 
| Export figure data..          		| Exports figure data to .png (image graphics), a .pdf file (vector graphics), or via the export setup dialog | 


### Session

| Elements      | Description       | 
|:--------------|:------------------|
| View metadata | Shows the session GUI (session metadata) | 
| Save metadata | Save the session metadata | 
| Open basepath | Opens the basepath of the current active session in finder/explorer | 


### Cell metrics 

| Elements     | Description       | 
|:-------------|:------------------|
| Open group data dialog | Opens the group data dialog | 
| Save cell_metrics | Save cell metrics | 

### BrainSTEM

Synchronizes session metadata with [BrainSTEM](https://www.brainstem.org). Every change is shown for review before it is applied. See the [BrainSTEM tutorial](https://cellexplorer.org/tutorials/brainstem-tutorial/). In NeuroScope2 the menu changes the open session and saves the session metadata when you apply.

| Elements     | Description       | 
|:-------------|:------------------|
| *Signed in to ...* | Says whether a BrainSTEM login is stored on this computer, and for which server. Not a command | 
| *This session: ...* | Says whether the session is linked to BrainSTEM, when it was last synchronized, and how many fields wait for a review. Not a command | 
| Synchronize with BrainSTEM... | Compares the session with BrainSTEM and proposes, for each field that differs, to send it, get it, merge it or skip it. Creates the session in BrainSTEM if it does not exist, after asking whether the recording is one of the animal's sessions there. Apply writes BrainSTEM and saves the session file | 
| Open session in BrainSTEM | Opens the linked session in your browser. Available when the session is linked | 
| Update BrainSTEM automatically | When checked, sessions that are linked to BrainSTEM are kept the same as BrainSTEM without a review: the session editor sends what was changed in it when it closes with Save and close, NeuroScope2 when it saves the session metadata, and `ProcessCellMetrics` takes what was changed only in BrainSTEM before it starts and sends the recording details and what was changed only in the session when it saves the session file at the end of the run. The number of units is sent only when the run asks for it (`submitToBrainSTEM`). The setting is kept for you on this computer | 
| Sign in to BrainSTEM... | Opens the BrainSTEM login page in your browser. Shown when no login is stored on this computer | 
| Sign out of BrainSTEM | Removes the BrainSTEM login stored on this computer. Shown when you are signed in | 
| Set up BrainSTEM... | Opens the setup instructions. The only entry when the BrainSTEM MATLAB client is not on the MATLAB path | 

### View

| Elements     | Description       | 
|:-------------|:------------------|
| Summary figure | Generates a summary figure containing the full timeline of external data currently active in NeuroScope2, e.g. spikes, events, states, behavior and trials, time series  | 
| RMS noise across channels | Generates a figure with RMS across electrodes | 
| Power spectral density across channels | Generates a power spectral density plot for all active channels | 
| Power spectral density across channels (log bins; slower) | Generates a power spectral density plot, with log bins, for all active channels. Slower but more informative | 
| Band power across channels | Asks for a time window and a frequency band, and plots the power in that band for every channel of the file that is shown: on the channel coordinates and in the order of the electrode groups. Channels tagged Bad are marked and do not set the scales. Click in either plot to identify a channel. From a script: `ce.lfp.bandPower` and `ce.lfp.bandPowerFigure` | 

### Settings

| Elements     | Description       | 
|:-------------|:------------------|
| Show full menu | __boolean__ Hides the NeuroScope2 menu and shows the regular Matlab figure menu bar. Press M to reverse.  | 
| Remove DC from signal | __boolean__ Substracts the mean of each trace (DC-level) | 
| Show channel numbers | __boolean__ Shows channel numbser left of the traces | 
| Show scale bar | __boolean__ Shows a scale bar in the upper left corner of the traces | 
| Narrow ephys padding | __boolean__ Decreases the vertical padding above and below the ephys traces | 
| Dynamic ephys range plot  | __boolean__ Alterns how the "range" plot style acts. In dynamic mode, the range style will only be applied for windows sizes larger 1.2s, otherwise all samples will be plotted. Matlab performs well up to a upper limit of simultaneously plotted samples (~1 second at 20KHz, 128 channels), after which it becomes significantly faster to plot a subset of the points.  | 
| Color ephys traces by channel order | Apply the colormap by channel order instead of by electrode groups. Select the number of color groups (1-50)  | 
| Change colormap of ephys traces | Change the colormap applied to the ephys traces (default to the electrode groups). | 
| Change colormap of spikes | Change the colormap applied to the spike rasters. | 
| Change background color & primary color (ticks, text and rasters) | Changes the color of the trace background (black) and the primary color (white; ticks, text, and rasters) | 
| Show detected events below traces | __boolean__ Shows detected events below traces. | 
| Show detected spikes below traces | __boolean__ Shows detected spike raster below traces. | 
| Debug | Toggle debug mode | 

### Analysis

Please see the [dedicated page](https://cellexplorer.org/interface/neuroscope2-analysis/) about performing custom analysis directly from NeuroScope2.

### Help

| Elements                          | Description        | 
|:----------------------------------|:-------------------|
| Mouse and keyboard shortcuts      | Shows a window with the list of [mouse and keyboard shortcuts](https://cellexplorer.org/interface/neuroscope2-keyboard-shortcuts/) | 
| CellExplorer website              | Open the [CellExplorer website](https://cellexplorer.org/) in your browser | 
| About NeuroScope2                 | Open the [NeuroScope2 page](https://cellexplorer.org/interface/neuroscope2/) from the CellExplorer website in your browser | 
| Tutorial on metadata            | Open the [Session metadata tutorial](https://cellexplorer.org/tutorials/metadata-tutorial/) from the CellExplorer website in your browser | 
| Documentation on session metadata | Open the [session metadata documentation page](https://cellexplorer.org/datastructure/data-structure-and-format/#session-metadata) from the CellExplorer website in your browser | 
| Support | Opens the [CellExplorer website](https://cellexplorer.org/#support) describing support options | 
| Submit feature request | Submit a feature through the [CellExplorer GitHub issue system ](https://github.com/petersenpeter/CellExplorer/issues/new) | 
| Report an issue | Report an issue through the [CellExplorer GitHub issue system](https://github.com/petersenpeter/CellExplorer/issues/new)| 

