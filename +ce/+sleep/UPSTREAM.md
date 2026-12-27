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
licence, not under CellExplorer's BSD 3-Clause licence. A copy of the GPL is in `LICENSE` in this folder.

## Files

| File in CellExplorer | File in Buzcode |
|---|---|
| `SleepScope.m` (repository root) | `GUITools/TheStateEditor/TheStateEditor.m` |
| `scoreSleepStates.m` (repository root) | `detectors/detectStates/SleepScoreMaster/SleepScoreMaster.m` |
| `ClusterStates_DetermineStates.m` | `detectors/detectStates/SleepScoreMaster/ClusterStates_DetermineStates.m` |
| `ClusterStates_GetMetrics.m` | `detectors/detectStates/SleepScoreMaster/ClusterStates_GetMetrics.m` |
| `ClusterStates_MakeFigure.m` | `detectors/detectStates/SleepScoreMaster/ClusterStates_MakeFigure.m` |
| `PickSWTHChannel.m` | `detectors/detectStates/SleepScoreMaster/PickSWTHChannel.m` |
| `StatesToEpisodes.m` | `detectors/detectStates/SleepScoreMaster/StatesToEpisodes.m` |
| `IDStateEpisode.m` | `detectors/detectStates/SleepScoreMaster/IDStateEpisode.m` |
| `LogScale_ss.m` | `detectors/detectStates/SleepScoreMaster/private/LogScale_ss.m` |
| `MergeSeparatedInts_ss.m` | `detectors/detectStates/SleepScoreMaster/private/MergeSeparatedInts_ss.m` |
| `bz_PowerSpectrumSlope.m` | `analysis/lfp_general/bz_PowerSpectrumSlope.m` |
| `bz_BimodalThresh.m` | `utilities/bz_BimodalThresh.m` |
| `bz_hartigansdiptest.m` | `utilities/bz_hartigansdiptest.m` |
| `bz_IDXtoINT.m` | `utilities/bz_IDXtoINT.m` |
| `bz_INTtoIDX.m` | `utilities/bz_INTtoIDX.m` |
| `bz_NormToRange.m` | `visualization/bz_NormToRange.m` |
| `NormToInt.m` | `utilities/NormToInt.m` |
| `FindIntsNextToInts.m` | `utilities/FindIntsNextToInts.m` |
| `weights/*` | `detectors/detectStates/SleepScoreMaster/ScoringParameters/*` |
| `LICENSE` | `LICENSE` |

## State of the import

The first commit holds these files exactly as they are in Buzcode, so that every later change shows in the
history. Two things differ from Buzcode in that commit:

- The two entry points have their new file names. Their contents are unchanged.
- `SleepScope.m` leaves out lines 5720–6681 of `TheStateEditor.m`: a copy of `findpeaks` and
  `chkinputdatatype` from the MathWorks Signal Processing Toolbox, which the editor does not call.

In that first commit the code still depends on Buzcode and on the `sessionInfo` metadata, and does not run
from CellExplorer alone.
