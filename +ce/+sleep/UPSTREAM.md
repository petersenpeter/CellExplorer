# Origin of the sleep scoring code

The sleep state scoring pipeline (`scoreSleepStates`) and the state editor (`SleepScope`) come from
[Buzcode](https://github.com/buzsakilab/buzcode), where they are called `SleepScoreMaster` and `TheStateEditor`.

- Source: `buzsakilab/buzcode`, branch `master`
- Commit: `e615663b2b100782d1f378580f6d7aaa35c12937` (1 October 2026)
- Imported: 27 December 2026

## Authors

- **TheStateEditor:** Andres Grosmark (2012), with improvements by Brendon Watson and Dan Levenstein.
  It includes routines by Anton Sirota (multitaper spectrogram, whitening), Adrien Peyrache,
  Michaël Zugaro (binary file loading) and Tapio Schneider and Arnold Neumaier (ARfit).
- **SleepScoreMaster and its stages:** Dan Levenstein and Brendon Watson (2015–2016), described in
  Watson, Levenstein, Greene, Gelinas and Buzsáki, Neuron 2016.
- **Power spectrum slope:** Dan Levenstein (2018), with IRASA code modified from R. Hardstone and W. Muñoz.
- **Hartigan's dip test:** MATLAB translation by F. Mechler (2002) of Hartigan's `DIPTST` routine.
- **Interval and normalisation helpers:** Dan Levenstein.

## Licence

Buzcode is distributed under the GNU General Public License v3. The files listed below are under that
licence, not under CellExplorer's BSD 3-Clause licence, and say so in their header. A copy of the GPL is in
`LICENSE` in this folder. The rest of CellExplorer keeps its BSD 3-Clause licence; the two can be
distributed together, and whoever passes on CellExplorer with these files has to follow the GPL for them.

## Files

Paths are relative to the root of CellExplorer and of Buzcode.

| File in CellExplorer | File in Buzcode |
|---|---|
| `SleepScope.m` | `GUITools/TheStateEditor/TheStateEditor.m` |
| `scoreSleepStates.m` | `detectors/detectStates/SleepScoreMaster/SleepScoreMaster.m` |
| `+ce/+sleep/pickChannels.m` | `detectors/detectStates/SleepScoreMaster/PickSWTHChannel.m` |
| `+ce/+sleep/stateMetrics.m` | `detectors/detectStates/SleepScoreMaster/ClusterStates_GetMetrics.m` |
| `+ce/+sleep/determineStates.m` | `detectors/detectStates/SleepScoreMaster/ClusterStates_DetermineStates.m` |
| `+ce/+sleep/summaryFigures.m` | `detectors/detectStates/SleepScoreMaster/ClusterStates_MakeFigure.m` |
| `+ce/+sleep/episodesFromStates.m` | `detectors/detectStates/SleepScoreMaster/StatesToEpisodes.m` |
| `+ce/+sleep/private/stateEpisode.m` | `detectors/detectStates/SleepScoreMaster/IDStateEpisode.m` |
| `+ce/+sleep/private/logScale.m` | `detectors/detectStates/SleepScoreMaster/private/LogScale_ss.m` |
| `+ce/+sleep/private/mergeSeparatedInts.m` | `detectors/detectStates/SleepScoreMaster/private/MergeSeparatedInts_ss.m` |
| `+ce/+sleep/private/bimodalThreshold.m` | `utilities/bz_BimodalThresh.m` |
| `+ce/+sleep/private/hartigansDipTest.m` | `utilities/bz_hartigansdiptest.m` |
| `+ce/+sleep/private/modifiedZscore.m` | `utilities/NormToInt.m` |
| `+ce/+sleep/private/intsNextToInts.m` | `utilities/FindIntsNextToInts.m` |
| `+ce/+sleep/idxToInts.m` | `utilities/bz_IDXtoINT.m` |
| `+ce/+sleep/intsToIdx.m` | `utilities/bz_INTtoIDX.m` |
| `+ce/+sleep/normToRange.m` | `visualization/bz_NormToRange.m` |
| `+ce/+lfp/powerSpectrumSlope.m` | `analysis/lfp_general/bz_PowerSpectrumSlope.m` |
| `+ce/+lfp/multitaperSpectrogram.m` | `mtchglong` and `mtparam`, included in `TheStateEditor.m` |
| `+ce/+lfp/whiten.m` | `WhitenSignal` and ARfit, included in `TheStateEditor.m` |
| `+ce/+sleep/weights/*` | `detectors/detectStates/SleepScoreMaster/ScoringParameters/*` |
| `+ce/+sleep/LICENSE` | `LICENSE` |

`+ce/+lfp/load.m` is written for CellExplorer and takes the place of `io/bz_GetLFP.m`. The muscle tone signal
comes from `calc_CellMetrics/ce_EMGFromLFP.m`, CellExplorer's earlier port of `detectors/bz_EMGFromLFP.m`.

## History of the import

The first commit of these files (`f338021`) holds them exactly as they are in Buzcode, under their Buzcode
names, so that every later change shows in the history. Two things differ from Buzcode in that commit:

- The two entry points have their new file names. Their contents are unchanged.
- `SleepScope.m` leaves out lines 5720–6681 of `TheStateEditor.m`: a copy of `findpeaks` and
  `chkinputdatatype` from the MathWorks Signal Processing Toolbox, which the editor does not call.

## What was changed for CellExplorer

The scoring pipeline (`scoreSleepStates` and `ce.sleep`):

- Metadata comes from the CellExplorer session struct, not from `sessionInfo` or the `.xml` file. Bad
  channels are those tagged `Bad` in the session.
- Channels are numbered from 1 in arguments and in the new fields `SWchannel` and `THchannel`. The fields
  `SWchanID` and `THchanID` are still written, numbered from 0, so that Buzcode can read the files.
- Files are named after `session.general.name`, which need not be the name of the folder.
- No Buzcode function is needed. `findpeaks` is the one of the Signal Processing Toolbox.
- The Curve Fitting Toolbox is not needed: `smooth` is replaced by `private/movingAverage.m` and
  `private/smoothSignal.m`, which give the same values. The second reproduces what `smooth(y,span)` does
  for a signal with NaN values: it changes from a moving average to a local linear fit (LOWESS) and fills
  the gaps, which is how the slow wave and theta signals have been smoothed all along.
- Episodes, packets and microarousals are kept in the states file (`SleepState.episodes`). The separate
  `SleepStateEpisodes.states.mat` is written only for a session that already has one. `ProcessCellMetrics`
  takes its state metrics from `SleepState.episodes` under the same names as from that file
  (`firingRate_NREMepisode`, `cv2_MA`, ...), and uses the states file when a session has both.
- Removed: the `'savedir'` option (only one of the files followed it), the accelerometer motion source (its
  function is not in Buzcode), tagging the picked channels in the metadata, the bootstrapped dip test of
  `bz_BimodalThresh`, and the wavelet, saving and figure options of `bz_PowerSpectrumSlope`.
- Fixed: figures are closed after saving, `'savebool',false` saves nothing, and a `SleepScoreLFP` file
  sampled at any whole multiple of 250 Hz is accepted.
- The muscle tone signal (`ce_EMGFromLFP`) is computed about ten times faster: the correlations of all
  pairs of channels are taken for a batch of windows at once, and the band-pass filter runs through
  `sosfilt`. The signal differs from the earlier one by rounding only (5e-13 on the test recording), and
  the states scored from it are the same.
- The time windows of the spectrum slope no longer depend on memory contents: Buzcode hands single
  timestamps to a compiled search that reads doubles (`InIntervals`), which reads past the end of the
  array. `ce_InIntervals` now converts its input.

The editor (`SleepScope`):

- It is opened with a session struct or a session folder, from any working directory, and needs no `.xml`
  file. The LFP is read with `ce.lfp.load`.
- Channels are shown and asked for numbered from 1. `eegstates.mat` keeps `Chs` (numbered from 0) next to
  the new `channels`, so that Buzcode can read the file and files written by Buzcode open here.
- A scoring written before June 2021, with fields named after the EMG, is given today's field names when
  it is read (`ce.sleep.updateFormat`).
- Motion signal: the muscle tone from the LFP (computed when it has no file), LFP channels with an
  accelerometer, a struct or file with timestamps and data, or none. Removed: `.whl` files, MEG channels
  and `AccelerometerMotion.mat`.
- Removed: the included copies of `LoadBinary`, `LoadPar` and `findpeaks`, the 2016 `_SleepScore.mat`
  format, and global variables for the answers of its dialogs.
- Each window finds its own data, so that two editors can be open.
- The controls are in a panel on the left, as in NeuroScope2, in titled groups from the top, with a
  button for every action that otherwise needs its key. They are standard controls, readable in MATLAB
  R2025a and later as well; the plots take the rest of the window. The strip between the two is dragged
  to change the width of the panel.
- Each spectrogram has a group of its own there: its channel, which can be changed while the window is
  open, whether it is shown, and its colour scale. 'Pick...' shows delta power, theta power and the slope
  of the power spectrum of every channel (`ce.lfp.channelSpectra`); a click there shows that channel.
  The channel is written in the axis labels of its spectrogram and its LFP panel.
- Traces: other data of the session can be shown in panels under the motion signal, chosen in three
  tables as in NeuroScope2. Time series (Show, Range, Custom limits), events (Show as lines over the
  spectrograms, Active for Next and Previous, Below for a panel with their rate), and others: the
  theta/delta ratio, the population firing rate, behaviour, and intervals of states and manipulations.
  They are found and loaded as NeuroScope2 does (`detectCellExplorerFiles`, `loadStruct`).
- The active time is marked in every panel. A bar under the plots, as in NeuroScope2, has the time, the
  lengths of the two views, a scrollbar that shows and moves the view, and the current action with the
  last message. The LFP is shown from the start; without its box its panels are hidden and the other
  plots take their room.
- A click acts when the button is released, without the wait that told a click from a drag. While a
  state is added, a drag marks its time; two clicks still set its bounds.
- The LFP shown is kept in `basename.RawEEG.eegstates.mat` without being asked for, which makes the next
  start quick; the 'Export Raw EEG' button is gone.
- Saving writes the states only. The summary figures of the scoring are made when the window is closed.
- What the mouse does now is written in a strip above the plots, in the colour of the state that is being
  added. The bar under the plots also says what is under the pointer: the time, the frequency and the state.
- The signals that the states were scored from (slow wave, theta, EMG) can be shown as traces, each with its
  threshold, which follows the thresholds window.
- Thresholds: the dashed line of a scoring trace is dragged in the main window. The thresholds window has
  histograms of 50 bins computed from the signals (not the 12 stored bins), lines that are dragged in the
  histograms and in the two planes, the two levels of a sticky threshold (`ce.sleep.stickyLevels`), a box
  that shows each threshold, and buttons for the automatic and the saved threshold. A change scores the
  states again at once (there is no Re-Score button), says how many seconds changed, and is one step of
  the history that Undo takes back with its threshold. The thresholds of the automatic scoring are kept
  in the file (`histsandthreshs_orig`) when moved ones are saved.
- State space (key K): the seconds as points in the plane of two signals, as states, as a density or as
  clusters. States are given by a polygon drawn around points, or by clustering (`ce.sleep.clusterStates`:
  Gaussian mixture or k-means, of the scoring signals or of principal components of the spectrogram, with
  the seconds of high motion set aside as wake first), after which each cluster is given a state. The
  thresholds window can show its two planes as densities too. `ce.sleep.compareStates` compares two
  scorings. These are new in CellExplorer, not from Buzcode.
- The active time, and the LFP around it, change only when a time is pointed at (a click, a step of a
  second with Shift and an arrow, the time box, a change of state, an event). Arrows, paging, the wheel, a
  drag of the view, the scrollbar and the window length move the view and leave it. In TheStateEditor the
  LFP followed the middle of the view.
- The scroll wheel zooms as in CellExplorer and NeuroScope2: the time under the pointer stays under it
  (before, the view was centred on the pointer at each step).
- The keys `,` and `.` (and two buttons) go to the previous and the next change of state. The zoom mode of
  the key Z is gone: the scroll wheel zooms.
- The window opens maximized and as it was closed last (`StateView` in `basename.eegstates.mat`); the panel
  of controls scrolls in a window that is too low for it; tables without rows are left out; the state bar
  names its rows; the title has a star while changes are not saved; the colour map can be chosen.
- Keys, clicks, the scroll wheel and the navigation boxes go through a few shared functions (`setView`,
  `changeStates`, `showStates`), in place of many copies of the same code.
- Events marked in the editor are saved with the states (`SleepState.events`: number and time).
- States 2 and 4 are named `DROWSY` and `MA` (microarousal) when they are used; the editor no longer asks
  for names when saving.
- Messages are written in the bar under the plots and do not have to be answered.

Faults of TheStateEditor that are fixed here:

- Undo and redo changed the colours of the state bar but not the states that were saved.
- A save without a change left the last second of the recording without a state.
- After saving, closing still asked whether to save. Events were never saved.
- A click in the state bar selected the epoch one second earlier, and gave an error in the first second.
- Arrow keys and the paging buttons made the view narrower at either end of the recording.
- The left arrow, the 'Export Raw EEG' button, deleting an event in the LFP panel, choosing an event number
  before any event existed, and the zoom tool of the figure toolbar gave errors.
- The up and down arrows changed the colour scale of whichever axes was current.
- A click in the LFP panel narrowed the spectrograms to the width of the LFP view; the scroll wheel there
  did not keep the new width.
- With four to six channels only the first spectrogram followed the view, and only a thin strip of each
  LFP panel answered to the mouse.
- The 'Sticky' box of the motion threshold had no effect; in the threshold window a click on a bar did
  nothing and an empty threshold box broke scoring again.
- Scoring again from the thresholds window cleared the history and could not be undone.
- A states file chosen in the load dialog was not the one loaded.
- The spectrograms were drawn half a second early relative to the LFP: a row that covers second k-1 to k
  was centred on k-1. Rows are now drawn at the middle of their second, as are the traces that are means
  of a second. The state bar is where it was: the state at timestamp k is scored from the two seconds
  around k and is drawn centred on k, so its edges fall on half seconds.
