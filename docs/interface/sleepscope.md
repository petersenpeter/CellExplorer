---
layout: default
title: SleepScope
parent: Graphical interfaces
nav_order: 5
---
# SleepScope
{: .no_toc}

CellExplorer scores sleep states (wake, NREM and REM) from the LFP of a session with `scoreSleepStates`, and shows them in `SleepScope`, a graphical interface where the scoring is inspected and edited against spectrograms, a motion signal, the LFP and other data of the session.

Both come from the [Buzcode toolbox](https://github.com/buzsakilab/buzcode), where they are `SleepScoreMaster` (Dan Levenstein and Brendon Watson) and `TheStateEditor` (Andres Grosmark, with improvements by Brendon Watson and Dan Levenstein). The method is described in [Watson, Levenstein et al., Neuron 2016](https://doi.org/10.1016/j.neuron.2016.03.036). In CellExplorer they use the [session struct](https://cellexplorer.org/datastructure/data-structure-and-format/#session-metadata) for metadata and do not need Buzcode. Results are the same as those of Buzcode, and files written by Buzcode are read. Like Buzcode, these files are under the GNU General Public License v3; the rest of CellExplorer is under the BSD 3-Clause license.

![SleepScope: states, spectrograms, motion signal, traces and LFP](https://raw.githubusercontent.com/petersenpeter/common_resources/main/images/SleepScope.png)

{: .important }
> If you use the state scoring in your research, please cite the paper that describes the method:
> Watson BO, Levenstein D, Greene JP, Gelinas JN, Buzsáki G. Network homeostasis and state dynamics of neocortical sleep. Neuron. 2016;90(4):839-852. [doi:10.1016/j.neuron.2016.03.036](https://doi.org/10.1016/j.neuron.2016.03.036)

## Table of contents
{: .no_toc .text-delta }

1. TOC
{:toc}

## Scoring sleep states
```m
session = loadSession(basepath);
SleepState = scoreSleepStates(session);
```

The session folder needs the LFP file (`basename.lfp`). States are scored from three signals:

* broadband slow wave power, from the slope of the power spectrum of one LFP channel,
* theta power, from a second LFP channel,
* muscle tone, estimated from the correlation of the high-pass filtered LFP across channels (EMG from LFP).

The two LFP channels are picked automatically as those that separate the states best. Before scoring you should tag noisy channels as `Bad` in the session metadata (`gui_session`); they are left out. Time with electrical noise, such as opto stimulation, can be left out with `'ignoretime'`.

Channels are numbered from 1, as in the session struct. Common options:

| Option | Description |
|:-------|:------------|
| `'overwrite'` | Compute every step again and replace manual scoring as well (default: false) |
| `'ignoreManual'` | Replace manual scoring from SleepScope (default: false) |
| `'scoretime'` | Interval to score, in seconds (default: `[0 Inf]`) |
| `'ignoretime'` | Intervals within `scoretime` to ignore |
| `'SWChannels'`, `'ThetaChannels'` | Channels that may be picked for the two signals (default: all) |
| `'rejectChannels'` | Channels to leave out, in addition to those tagged `Bad` |
| `'stickytrigger'` | Sticky thresholds, which reduce flickering between states (default: true) |

See `help scoreSleepStates` for all options.

### Files

| File | Description |
|:-----|:------------|
| `basename.SleepState.states.mat` | The states: `ints` (intervals of `WAKEstate`, `NREMstate`, `REMstate` in seconds), `idx` (a state for each second), `episodes` (episodes, NREM packets and microarousals joined from the states) and `detectorinfo` (settings, signals and thresholds) |
| `basename.SleepScoreLFP.LFP.mat` | LFP of the two channels picked |
| `basename.EMGFromLFP.LFP.mat` | Muscle tone estimated from the LFP |
| `StateScoreFigures` | Folder with summary figures of the scoring |

`ProcessCellMetrics` calculates its state metrics (firing rate, CV2 and burst index of each cell) for the states and for the episodes of this file, for example `firingRate_NREMstate` and `firingRate_NREMepisode`.

## Opening SleepScope
```m
SleepScope(session)
SleepScope(basepath)
SleepScope                               % the session in the current folder
SleepScope(session,'channels',[82 51])   % with these LFP channels
```

The first time a session is opened, the spectrograms of its channels are computed (about a minute per channel) and kept in `basename.eegstates.mat`, which makes the next start quick. The LFP shown is kept in `basename.RawEEG.eegstates.mat` for the same reason. See `help SleepScope` for the options, which include the motion signal to show (`'motion'`: EMG from the LFP, accelerometer channels, a time series, or none).

Both functions are also in the Analysis menu of NeuroScope2, under states.

## The window
The window opens maximized, and as it was when the session was closed last: the time shown, the traces, the smoothing, the colours and the width of the panel of controls are kept in `basename.eegstates.mat`. `SleepScope(session,'restoreView',false)` starts afresh.

* **Strip above the plots**: what the mouse does now, in the colour of the state that is being added.
* **State bar**: the state of each second (Wake, Drowsy, NREM, MA for microarousal, REM).
* **Spectrograms** of up to six LFP channels. The channel is written in the axis label.
* **Motion signal**, and below it any **traces** chosen in the tables of the panel on the left.
* **LFP** of the same channels around the active time, which is marked by a line in every plot.
* **Bar under the plots**: the active time (type a time to go there), the length of the window, the length of the LFP shown, a scrollbar that moves the view through the recording, what is under the pointer (time, frequency, state) and the last message.
* **Panel on the left**: the controls, in groups. Drag the strip at its right to change its width. In a window that is too low for all groups, the panel scrolls (scroll wheel, or the scrollbar at its right).

### Groups of the panel

| Group | Description |
|:------|:------------|
| Navigation | Move the view by a step or by a whole screen, move the active time by one second, show the whole recording, go to the previous or the next change of state |
| File | Save, load states from another file, help, the thresholds of the automatic scoring, the state space |
| States | Add a state (1-5), erase states (0), undo, redo, cancel |
| Events | Add and delete events (ten kinds, chosen under `Event #`), and step through them |
| Spectrograms | Smoothing, an overlay, the range of frequencies, and the colour map |
| Spectrogram n | For each spectrogram: show or hide it, its channel, and its colour scale |
| LFP | Show or hide the LFP panels |
| Time series | The `*.timeseries.mat` files of the session |
| Events | The `*.events.mat` files of the session |
| Other traces | Theta/delta ratio, the signals of the scoring with their thresholds, population firing rate, behavior, states and manipulations |

The two tables of files are left out for a session that has no such files.

### Choosing channels
![Delta power, theta power and spectrum slope of every channel](https://raw.githubusercontent.com/petersenpeter/common_resources/main/images/SleepScope_channels.png)

Type a channel into the group of a spectrogram, or press `Pick...`. That opens the delta power, the theta power and the slope of the power spectrum of every channel, ordered by electrode group. Move the pointer over the plots to read the values of a channel, and click to show that channel.

### Other data of the session
The three tables at the bottom of the panel list what the session folder has, found as in NeuroScope2.

* **Time series**: `Show` adds a panel with the trace. `Range` sets its limits from the whole trace, from what the window shows, or as typed under `Custom` (for example `0 40`).
* **Events**: `Show` draws the events as lines over the spectrograms. `Active` makes `Next` and `Previous` (N and P) step through them. `Below` adds a panel with the events and their rate.
* **Other traces**: the theta/delta ratio of each spectrogram, the three signals that `scoreSleepStates` scored the states from (slow wave, theta and EMG, each with its threshold as a dashed line), the firing rate of all cells, behavior (speed), and intervals of other states and of manipulations.

## Editing states
Press a state button (or the keys 1-5) and drag over the time that has this state, or click its two bounds. `0` erases states in the same way. With `Clickable State Display` ticked, a click in the state bar selects the epoch under the pointer, and the next state button gives it that state.

### Thresholds
![The thresholds window: two planes and three histograms](https://raw.githubusercontent.com/petersenpeter/common_resources/main/images/SleepScope_thresholds.png)

`scoreSleepStates` tells the states apart with a threshold on each of its three signals. To change them:

* **In the main window**: show the scoring signals as traces (`Other traces`). The dashed red line of each is its threshold: drag it. This shows directly where in the recording a signal crosses its threshold.
* **In the thresholds window** (`Thresholds`, key A): the histogram of each signal, and the two planes in which the states are told apart (slow wave against EMG, theta against EMG), with a point for each second in the colour of its state. Drag a red line, click in a histogram, or type a value.

When a threshold is let go, the states are scored again at once, and the message says how many seconds changed their state. A scoring again is one step of the history: `Undo` (U) brings back the states and the threshold, including what was set by hand before.

`Sticky` makes a threshold a pair of levels (dotted lines): the signal counts as high from where it passes the upper level until it falls under the lower one, which keeps a signal that hovers at the threshold from flickering between states. `Automatic` brings back the threshold that `scoreSleepStates` found, `Saved` the one that the file had when the session was opened.

### State space: polygons and clustering
![The state space: every second as a point, in the colour of its state](https://raw.githubusercontent.com/petersenpeter/common_resources/main/images/SleepScope_statespace.png)

`State space` (key K) shows every second of the recording as a point in the plane of two signals, in the colour of its state. The signals are chosen from two lists: the three signals of the scoring (with their thresholds as dashed lines), the motion signal, delta power and the theta/delta ratio of the first spectrogram, and the first four principal components of that spectrogram. `Show` changes the points to a density (darker where more seconds lie), which shows whether the states form separate clusters and whether a threshold runs through the gap between them.

The same plane as a density, and after clustering by spectrogram components with wake set aside first:

![The state space as a density, with the thresholds](https://raw.githubusercontent.com/petersenpeter/common_resources/main/images/SleepScope_statespace_density.png)

![Clusters in the plane of theta and EMG, with the state suggested for each](https://raw.githubusercontent.com/petersenpeter/common_resources/main/images/SleepScope_statespace_clusters.png)

States are given there in two ways that need no thresholds:

* **Polygon**: press a state, click the corners of a polygon around the points that have it, and close it with a double click or Enter (Esc cancels). The seconds inside get the state.
* **Automatic clustering**: `Find clusters` groups the seconds by the signals chosen under `Of` (the three scoring signals, the spectrogram components with the motion signal, or the two signals shown), as a Gaussian mixture or with k-means. With `Set seconds with high motion aside as wake first` only the other seconds are clustered, which finds a state that takes little of the recording, such as REM, more easily. The clusters have no names: a state is suggested for each in the table, from where the cluster lies, and you correct it there. `Give these states to the recording` then gives each second the state of its cluster.

Both are one step of the history that `Undo` (U) takes back. The clustering is also a function, `ce.sleep.clusterStates`, and `ce.sleep.compareStates` says how well two scorings of a recording agree (accuracy, Cohen's kappa, and precision, recall and F1 of each state).

The clustering by spectrogram components, with wake set aside first and the states named afterwards, follows the approach of [Nyx (Signorelli et al., bioRxiv 2026)](https://doi.org/10.64898/2026.07.24.740558). It is not an implementation of Nyx, whose code was not available when this was written, and it has not been compared with it.

`< State` and `State >` (the keys `,` and `.`) go to the previous and the next change of state, which makes it quick to check every transition.

The title of the window has a star while there are changes that are not saved.

`Save` (S) writes the states to `basename.SleepState.states.mat`. States that were edited are marked as manual scoring, which `scoreSleepStates` keeps on a later run unless `'ignoreManual'` or `'overwrite'` is set.

## Mouse and keyboard shortcuts

The active time changes only when a time is pointed at: a click, a step of one second, the time box, a change of state or an event. Moving or zooming the view leaves it, and the LFP, where they are.

| Mouse | Action |
|:------|:-------|
| Click | Center the view on the click: that time becomes the active time, and the LFP is shown around it |
| Double click | Show the whole recording again |
| Drag | Move the view (the spectrograms or the LFP, whichever is under the pointer). While a state is added: mark its time |
| Scroll wheel | Zoom in or out; the time under the pointer stays where it is. Over the LFP: show more or less time |
| Click in the state bar | Select the epoch under the pointer |

| Key | Action |
|:----|:-------|
| `1` - `5` | Add a state |
| `0` | Erase states |
| `C`, `Esc` | Cancel what was started |
| `U`, `Y` | Undo, redo |
| Left and right arrow | Move the view |
| Shift + left or right arrow | Move the active time (and the LFP) by one second |
| `R` | Show the whole recording |
| `,` and `.` | Go to the previous and the next change of state |
| Up and down arrow | Brighter and darker spectrograms |
| `F` | Frequency range on and off: up and down arrow then show more or fewer frequencies |
| `-`, `=` | Less and more time in the LFP panels |
| `E`, `D` | Add an event, delete an event |
| `N`, `P` | Go to the next and the previous event |
| `S` | Save |
| `L` | Load states from another file |
| `A` | Thresholds of the automatic scoring |
| `K` | State space: polygons and clustering |
| `H` | Help |
