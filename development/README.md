# Developing CellExplorer 2.0

This directory holds internal development plans and contributor guidance.
The `docs/` directory contains the public documentation website.

See the [modernization plan](cellexplorer-2.0-plan.md) and
[migration inventory](migration-inventory.csv) for scope, ownership and progress.

The [16 December review and continuation plan](2.0-review-and-next-steps.md) lists
what to do next and in which order. [BrainSTEM integration](brainstem-integration.md)
describes the metadata synchronization, its contracts and what is still unverified.

The [waveform extraction refactor record](waveform-extraction-refactor-plan.md) describes
the independent numerical reference, component boundaries and failure guarantees.

The current [ten-step implementation record](ten-step-implementation.md) links
individual changes and checks. See [release readiness and migration notes](2.0-release-readiness.md)
for preferences, recovery, identity contracts, extensions and platform limits.

## Running tests

From a shell with MATLAB on the path:

```sh
sh tests/run_background.sh
# Or select the installed MATLAB explicitly:
MATLAB_BIN=/Applications/MATLAB_R2024b.app/bin/matlab sh tests/run_background.sh
```

The launcher starts a separate process with `-noFigureWindows -batch`. MATLAB's
`-batch` flag alone still allows windows; `DefaultFigureVisible='off'` alone can
be overridden by a GUI's startup code. Keep the native window suppression flag
for all routine plotting, callback and layout checks. This does not change the
user's MATLAB session or the applications' normal interactive startup behavior.

To run a specific integration check, pass a single MATLAB expression:

```sh
sh tests/run_background.sh "addpath(genpath(pwd)); runUIRobustnessSmoke('/path/to/copied/fixture',[25 26])"
```

Native screenshots and actual mouse/focus/Retina checks require a separate,
explicitly requested visible run. The screenshot helpers now default to no
capture: `benchmarkSessionPreview` and `benchmarkChannelQuality` take an optional
third `captureScreenshot` argument, `benchmarkPopulationNavigation` a fifth, and
`runUIRobustnessSmoke` a fourth. Passing an output path alone does not enable
capture. Do not use `getframe` as a hidden-rendering check; do not interpret hidden
render timings as native on-screen paint performance. Pure plot exports can use
offscreen export where supported. Never run the integration harnesses in an
active work session: they manage figures, paths and temporary dialog stubs.

The runner adds the root and legacy compatibility directory temporarily, restores
the MATLAB path and default figure visibility afterward, and fails if a test fails.
The MATLAB entry point remains `run('tests/run_tests.m')`; use the shell launcher
locally to also suppress windows explicitly shown by legacy GUI code.
Tests use temporary synthetic
data; no database, personal recordings, GUI interaction or MatNWB installation is
required. CI runs the same command on R2024b. This is the tested development
baseline, not a new minimum MATLAB version for the entire application.

## Current component APIs

- `ce.io.saveCellMetrics(metrics, file)` supports MAT, JSON and the existing NWB
  adapter. Unsupported formats throw errors instead of appearing successful.
- `ce.io.saveStruct(data, datatype, 'dataName', name, ...)` uses an explicit data
  name. The legacy `saveStruct` preserves caller-variable inference, including
  `saveStruct(session)` and interval-specific metric filenames.
- `ce.io.writeMat(file, variables)` stages named MAT variables, verifies their
  directory metadata and replaces the destination. `ce.io.writeJson` writes
  literal UTF-8 JSON and verifies decoding. Temporary files share the destination
  directory and are cleaned up on failure.
- `ce.curation.applyAnnotations(target, source, indices)` matches session-local
  UIDs, checks cluster IDs when available, and remaps annotations and group indices
  into the on-disk order. It leaves computed metrics untouched.
- `ce.curation.saveSessionAnnotations(file, source, indices)` validates, backs up
  the complete previous MAT file in that session, and saves. Failed backups abort
  the write; sorting-revision mismatches fail before backup creation.
- `ce.curation.remainingChanges` clears dirty cells only for confirmed saves.
- `ce.data.validateCellMetricsStruct` owns the existing validator. An empty nested
  plot-data struct now passes without an indexing error; metric formulas are unchanged.
- `ce.metrics` owns the migrated Gini, spatial splitter, log ISI and waveform
  calculations. Their implementations are unchanged, including plotting defaults.

Legacy functions remain in `compatibility` and forward to these APIs. Keep the
repository root on the MATLAB path so package functions resolve. Existing
`addpath(genpath(...))` installations continue to work. Most migrated data/I/O
components need only the repository root. Phy import also uses the bundled
`toolboxes/npy-matlb` reader and MATLAB `tdfread` for optional cluster metadata;
NWB export keeps its legacy MatNWB installation requirements.

## NeuroScope2 viewer functions in their own files

`ce.ui.neuroscope.createViewer` is being taken apart function by function. The
variables its nested functions used to share (`UI`, `data`, `ephys` and 15 others)
are properties of one handle object, `app`, a `ce.ui.neuroscope.ViewerState`.

- A viewer function in its own file takes `app` as its first argument:
  `ce.ui.neuroscope.diagnostics.benchmarkDuration(app,showStats)`. Callback
  arguments follow it: `performTestSuite(app,~,~)`.
- It calls a function that is still nested in `createViewer` as
  `app.fn.plotData()`. `app.fn` is the generated table near the top of
  `createViewer`; it lists only the nested functions that outside files call.
- Group files by what they do, in a subpackage (`+diagnostics` is the first).
- Move functions with `development/tools/viewer-decomposition/extract.py`, run
  from the repository root. It adds the `app` argument, rewrites the calls in both
  directions, regenerates `app.fn` and stops when a case needs a decision.
- A move changes no behaviour. Check it with the component suite and, in separate
  hidden processes, `runNeuroscopeSelfTest` and `runUIRobustnessSmoke(source,1:43)`
  from `tests/integration`.

Anonymous functions that read `app` see the current state when they are called,
not a copy from when they were made. `context.getSession()` and `getTime()` of
sidebar extensions, and the session given to the BrainSTEM menu, rely on this.

## Limits of this milestone

Verified replacement is not a multi-file transaction, a concurrent-edit lock or a
guarantee against power loss. Filesystem rename semantics vary on network shares.
MAT verification checks names/classes/sizes, not a second full read of the payload.
NWB verification checks the HDF5 container; full MatNWB compatibility still needs
format-specific integration tests.

UID/cluster checks detect changed counts, reordered units and changed identifiers.
They cannot detect a new sorting that reuses both identifiers. Pipeline saving now
checks metric/session file revisions; this is not a general curation lock. Managed
imports now add sorting revision checks (see below); unversioned legacy data do
not acquire them automatically. Recovery journaling now covers annotations and pending connection reviews (see
below). Multi-file crash recovery, cache invalidation for remaining pipeline
stages and further UI performance changes are still open.

## Session validation and headless processing

Validate metadata without displaying a window or writing files:

```matlab
report = ce.data.validateSession(session);
report = ce.data.validateSession(session, 'checkFiles', false); % Metadata only
```

`report.valid`, `report.errors`, `report.warnings` and `report.checks` are usable
from scripts. Checks contain `code`, `path`, `severity` and `message`. Required
metadata, channel/group indices and counts, epochs and paths are checked without
changing the session. Missing raw data and sorting directories are warnings here,
because cached analyses may not need them. The legacy `validateSessionStruct`
still displays a window; `ce.ui.showValidationReport` renders the structured report.

Run a read-only pipeline preflight with the same name/value options used by
`ProcessCellMetrics`:

```matlab
report = ce.pipeline.preflight('basepath', basepath, ...
    'metrics', {'waveform_metrics'}, 'getWaveformsFromDat', false, ...
    'excludeManipulationIntervals', false);
disp(report.errors)
```

Preflight defaults to headless mode. It reads local metadata and cached/supplied
spikes (or prepares an explicitly requested managed import in memory), checks selected-stage prerequisites and dependencies, validates intervals,
and rejects mismatched cell identities/order in a reused metric cache. It returns
resolved options in `report.parameters`; it does not call processing or preference
callbacks. Missing inputs produce actionable checks rather than dialogs.

To process after reviewing preflight, pass `'headless', true` to
`ProcessCellMetrics`; it repeats preflight before computing. Headless mode overrides
all figure/GUI flags, debug plotting, manual monosynaptic adjustment and automatic
file transfers to false, and avoids database setup. Ordinary interactive defaults
are preserved. A headless run is **not read-only**: it can save metrics and ancillary
stage outputs. `saveMat=false` alone does not disable every legacy stage's writes.
Use a separate working copy when testing a recording.

The initial headless boundary has explicit limits:

- Supply `spikes`, an existing `basename.spikes.cellinfo.mat`, or explicit
  `spikeImport` options for managed Neurosuite/Klustakwik or Phy import (see below).
  `forceReloadSpikes` is supported only with managed import in headless mode.
- MAT is the pipeline cache format; export JSON/NWB separately afterward.
- Custom calculation/preference callbacks and database submission are rejected
  until their noninteractive behavior has a defined contract.
- Deep/superficial import uses an existing channel-classification file. Ripple
  detection and classification preparation are separate operations.
- Dependency checks are conservative for requested stages, including cached stages.
  Complete stage extraction and cache freshness outside the stages below remain
  future work; matching UIDs/cluster IDs does not prove unchanged input data.

An opt-in integration check copies only metadata, spikes and metrics to a temporary
directory, forces waveform-metric recalculation, checks firing rates and cell IDs,
verifies saved output, checks for figures/cwd changes, and deletes the copy:

```matlab
addpath('tests/integration')
summary = runTutorialSessionSmoke('/path/to/tutorial/session');
acgSummary = runTutorialAcgSmoke('/path/to/tutorial/session');
monoSummary = runTutorialMonoSynSmoke('/path/to/tutorial/session');
intervalSummary = runTutorialIntervalSmoke('/path/to/tutorial/session');
importSummary = runTutorialImportSmoke('/path/to/tutorial/session');
thetaSummary = runTutorialThetaSmoke('/path/to/tutorial/session');
deepSummary = runTutorialDeepSuperficialSmoke('/path/to/tutorial/session');
coreSummary = runTutorialCoreSmoke('/path/to/tutorial/session');
classSummary = runTutorialCellClassSmoke('/path/to/tutorial/session');
loaderSummary = runTutorialLoaderSmoke('/path/to/tutorial/session');
viewerSummary = runTutorialViewerLoadSmoke('/path/to/tutorial/session');
displaySummary = runTutorialDisplaySmoke('/path/to/tutorial/session', 10);
profileSummary = profileTutorialViewer('/path/to/tutorial/session', 10);
```

This integration check needs the recording and the relevant MATLAB toolboxes. It
is not part of CI and does not exercise raw waveform extraction or every metric
stage. Keep the current checkout's root and `compatibility` ahead of older
CellExplorer installations on the MATLAB path when running interactive checks.

## Stage execution and cache provenance

`ProcessCellMetrics` now uses `ce.pipeline.runStage` for opt-in `spike_import`, `waveform_extraction`,
`waveform_shape`, `waveform_localization`, `acg_metrics` (wide/narrow and log
ACGs, fits, log ISIs and optional population modulation), `monosynaptic_detection`
`monosynaptic_metrics`, `event_metrics`, `manipulation_metrics`, `state_metrics`,
`spatial_metrics`, `psth_metrics`, `theta_signal`, `theta_metrics` and
`deepSuperficial`, `other_metrics` and `cell_class_import`. Definitions declare
owned/required outputs and implementation dependencies. Legacy public metric
functions remain available; their scientific formulas are unchanged.

Reuse requires matching SHA-256 fingerprints of consumed input arrays and cell
identities, effective intervals/preferences/seed, implementation files (including
the resolved CCG MEX), MATLAB/platform/toolbox versions, and current stage outputs.
Missing provenance triggers one recalculation. Edited or missing outputs also
invalidate the cache. Hashing uses the JVM and reads the actual in-memory inputs;
it does not prove that an upstream spike-sorting cache matches the recording.
When raw waveform extraction is selected, its additional recording hash establishes
the content identity used to generate those waveforms.

Inspect results and generation provenance separately:

```matlab
runInfo = cell_metrics.general.processinginfo.latestRun;
disp({runInfo.stages.name; runInfo.stages.status; runInfo.stages.reason})
acgOrigin = cell_metrics.general.processinginfo.stages.acg_metrics;
```

Each result is `completed`, `reused`, `skipped` or `failed`. A reused or skipped
stage keeps its original generation date, settings, input/output hashes and code
revision. Legacy top-level `processinginfo.params` and `date` describe the latest
invocation, not every cached field. A stage operation returns a patch; failure
leaves the input metrics unchanged, and the pipeline throws before saving its
metrics file. Optional outputs owned by a rerun stage are removed when it no
longer produces them. This is not a transaction over every legacy stage's files.

`randomSeed` defaults to `0`. Migrated stages and waveform sampling isolate and
restore the caller's RNG. Headless ACG fitting/log-ACG calculation use serial
execution and do not start a parallel pool. Interactive calls keep their existing
parallel default. The serial fitter now honors its plotting flag.

Other metric stages and sorting formats remain legacy steps. Filtering that
removes cells rejects an incompatible existing metrics cache before importing
fields; use a separate `saveAs` or a complete recomputation with curation preserved
separately.

The waveform integration check verifies reuse and seed invalidation on all cells.
The ACG check uses two actual units over the first 120 seconds, verifies results
against standalone calculations, changes the interval to 60 seconds, checks reuse
and skipped provenance, and injects a failure to verify saved metrics survive.

## Raw waveform and localization stages

`ce.pipeline.extractWaveforms` and `ce.pipeline.detectBadChannels` coordinate the
raw waveform workflow. Binary windows belong to `ce.io.binary`, pure numerical
kernels to `ce.processing.waveforms`, and preview figures to `ce.ui.waveforms`.
Original public names and the initial processing-package aliases still forward
to these coordinators. Direct extraction defers its optional noise MAT write
until all selected units succeed; `saveMat` does not save the returned spikes.
Invalid requests fail before opening a preview. Failed or cancelled extraction
preserves the existing noise file and closes its unfinished preview.

When `waveform_metrics` and `getWaveformsFromDat=true` are selected, extraction
uses a separate `basename.<saveAs>.waveformExtraction.cache.mat` sidecar. It stores
the named `waveformCache` variable, extracted waveform fields, and generation
provenance. The cache key includes raw-file SHA-256, selected spike times/sample
indices and identities, acquisition metadata, channel groups/tags, sampling seed,
window settings and implementation dependencies. A restricted analysis cannot
replace the canonical `basename.spikes.cellinfo.mat`.

**Raw verification reads the entire `.dat` file on each invocation**, in bounded
chunks. This favors exact content identity over timestamp-only reuse, but can be
expensive for large recordings and network storage. Size/modification-time guards
reject ordinary changes during hashing or extraction; there is no filesystem lock
or guarantee against concurrent edits that preserve both attributes. Full-size raw
recording performance has not yet been benchmarked. The managed extractor currently
accepts `int16` only because the legacy algorithm assumes two bytes per sample.

Cache persistence uses verified replacement after the requested calculations and
validation succeed. The sidecar and metrics are separate writes, not a multi-file
transaction. A valid sidecar may remain if the subsequent metrics write fails.
`saveMat=false` writes neither sidecar nor metrics through these stages. Managed
extraction suppresses noise/figure-file exports and propagates bad-channel detector
failures; direct legacy calls retain their existing defaults. With raw extraction
disabled, supplied/cached waveforms remain the authoritative input.

Localization owns trilaterated positions, waveform length constants, effective
channel coordinates and optional CCF positions. It fingerprints these dependencies
independently, so coordinate-only changes do not invalidate waveform shape or ACGs.
Removing a CCF file removes its old stage-owned outputs. Coordinate precedence is:
explicit session x/y, `basename.chanCoords.channelInfo.mat`, `chanMap.mat`, a tagged
`analysisTags.chanMapFile`, then generated coordinates. File-derived coordinates
are stored in metrics, not silently promoted to authoritative session coordinates
that would hide later file edits. Existing explicit session coordinates still win.

Synthetic tests exercise actual binary extraction, legacy numerical agreement,
same-size raw-file edits, restricted inputs, deterministic reuse, failure paths,
and complete pipeline sidecar persistence. CI requires Statistics, Curve Fitting
and Signal Processing toolboxes; theta tests also require Image Processing.
Tutorial checks additionally compare 151-cell
localization to a captured pre-extraction baseline and test a coordinate shift
on two units; no full tutorial raw extraction has been run.

## Monosynaptic detection and review

Automatic detection and metrics derived from accepted connections have separate
stage records. The existing `basename.mono_res<suffix>.cellinfo.mat` filename and
`mono_res` variable remain compatible with `gui_MonoSyn`. The scientific detector,
convolution and transmission-probability formulas are unchanged.

`mono_res.processinginfo.detection` records spike times, UID/cluster/shank identity,
intervals, detection settings (including inhibitory detection), code/native
dependencies, environment and output fingerprints. The optional probability table
is fingerprinted at the path actually used by the legacy detector. The bundled
file is named `ProbSynMat.mat`, while that detector looks for `ce_ProbSynMat.mat`;
this existing optional-resource behavior has not been changed by the migration.

The automatic output hash excludes editable pair selections. Changes made by the
legacy GUI therefore preserve detection reuse and only invalidate the derived
connection metrics. Reviewed pairs must be a unique subset of the detected
candidates, and `sig_con` must agree with `sig_con_excitatory`. Matching provenance
preserves reviews even during an otherwise identical forced recomputation.

When provenance differs or is absent, prior selections are not applied to the new
detection. The pipeline reports that decision, and every changed on-disk file is
archived byte-for-byte under `revisions_mono_res/` before replacement. Archive
names include the original file hash. Failed backups or an intervening file edit
abort the save. `processinginfo.review` records whether selections are automatic,
preserved external edits, or returned from interactive review; `review_returned`
does not assert that a user approved every pair. The latest review status is also
available in `cell_metrics.general.processinginfo.monosynapticReview`.

Manual review stays in `ce.ui.reviewMonoSyn` and is never invoked headlessly.
Detection and review do not write files; successful pipeline finalization handles
the verified save. `saveMat=false` also suppresses monosynaptic-file/backup writes.
File revision checks are not a lock, and saving connections and cell metrics is
not a multi-file transaction. Direct calls to the legacy GUI with a filename still
use its legacy save behavior.

Two projection bugs are explicitly fixed: inhibitory-only detections now reach
the metrics, and an empty selection resets stale synaptic-effect labels to
`Unknown`. In/out connection counts retain their established excitatory-only
meaning. Units with no spikes after exclusion are rejected with an actionable
error rather than passed into the legacy detector's positional indexing.

The opt-in native smoke test compares two tutorial units with the legacy detector,
tests interval/option invalidation and no-write execution, then uses coupled
synthetic spike trains to verify manual rejection survives reruns and force reload.
These native tests are separate from hosted CI. Interactive GUI review and
full-population detection have not yet been validated in this milestone.

## Event, manipulation and state inputs

The three interval stages read only the named struct from each matching MAT file,
hash the complete file, and record consumed data, effective preferences, selected
spikes and output ownership. Changes to one input family invalidate that stage
independently. Preflight validates the named structs, finite Nx2 intervals and
output-name collisions without calling preference callbacks. Manipulation files
used for spike exclusion are checked even when manipulation metrics are skipped.
State processing requires `ints`; event/manipulation processing requires
`timestamps`. Peak-aligned PSTHs additionally require one finite peak per event.

Stages declare dynamic scalar fields alongside `events`, `manipulations` and their
`general` metadata. Removing, renaming or ignoring inputs clears their old fields
after successful calculation. Empty event files/empty state intervals do not
produce undefined metrics. A skipped stage retains its outputs and provenance.
Duplicate state names or event/manipulation names that would overwrite the same
scalar metrics fail with an explicit collision error.

Output ownership is stored in each stage's provenance. Existing legacy plot/state
metadata also identifies fields to retire on the first managed run. Flat orphaned
fields with neither ownership nor supporting metadata cannot be attributed safely
and are not guessed from their suffix alone. Known retired fields are cleared only
after the new calculation succeeds; unrelated fields remain outside stage cleanup.

PSTH settings preserve existing behavior: events may have per-name preferences,
while manipulations use the common settings and the legacy default `intervals`.
Sampling rate comes from session metadata. This extraction preserves the legacy
PSTH and state formulas, including state-mask/ISI indexing, denominator conventions
and PSTH center alignment. Those numerical conventions need a separate scientific
audit; agreement with the old implementation does not establish their correctness.

The native interval smoke test uses two tutorial spike trains and synthetic event,
manipulation and state files in a temporary directory. An optional function handle
can compare results with a pre-extraction pipeline snapshot. Tests cover reuse,
file changes, ignored/renamed/deleted inputs, malformed files and preservation of
saved metrics on failure. Ripple detection and channel-classification generation
remain separate legacy preparation operations.

## Spatial maps and imported PSTHs

`spatial_metrics` reads `basename.<name>.firingRateMap.mat` and its named struct;
`psth_metrics` reads `basename.<name>.psth.mat` and its named struct. Source files
are never rewritten. Each file needs a finite `x_bins` vector and either `UID` or
`cluID` describing its cell-column order. Identities must be unique and match the
selected spike population exactly. The importer reorders columns to that
population; when both identity fields are supplied, their mappings must agree.
Files without identity fail preflight, even when their cell counts match. Add
identity metadata using the producer's verified mapping, never by assuming that
the current spikes happen to have the same ordering. Existing filenames remain
unchanged; this is a deliberate tightening of the legacy input contract.

Maps use the established 1-by-cell-count `map` cell array, with a bins-by-states
matrix in each cell. Every cell's dimensions are checked. The special `ratemap`
input requires one state per cell and at least two bins for its scalar spatial
metrics. Other names can hold multiple states. Its legacy `firingRateMap` alias
is retained; a second input named `firingRateMap` would collide and is rejected.
Place-field, coherence, coverage and Gini formulas remain unchanged, with explicit
dependencies on the legacy spatial helpers pending their relocation.

PSTHs use a bins-by-cell-count numeric `unit` matrix. They are imported as one
column per cell under `cell_metrics.psth.<name>`, with metadata under
`general.psth.<name>`, matching the existing viewer. This fixes the old importer's
full-filename variable lookup, single-cell storage and incorrect `x_label` copy.
The validator accepts this container; batch loading pads missing-session curves
and retains each session's axis metadata. Interactive viewer behavior has not
been smoke-tested in this milestone. NWB export of PSTHs remains unsupported by
the legacy NWB adapter; use MAT for these outputs.

Both stages fingerprint complete source files, aligned data, target identities,
implementation and outputs. Removed/renamed files retire stage-owned outputs;
spatial scalar metrics disappear when `ratemap` is removed. Imported PSTH cleanup
preserves unrelated custom PSTHs. Skipped stages preserve their outputs and
provenance. Unknown legacy fields named after full filenames are not guessed or
deleted automatically.

These are imports of precomputed curves. Restricting spike times cannot regenerate
the source curves, and the import provenance does not claim to do so. Regenerate
the source files upstream if maps or PSTHs should represent a different time
selection. `saveMat=false` suppresses pipeline metric persistence for these stages.

The tutorial import smoke test uses every tutorial cell and synthetic map/PSTH
files in a temporary copy. An optional pre-extraction function handle compares
all spatial outputs exactly. It also checks identity alignment, independent cache
invalidation, removed files, no-write mode and preservation of saved metrics after
an invalid input. This validates import behavior, not upstream map estimation.

## Theta signal preparation and metrics

Theta has separate `theta_signal` and `theta_metrics` stages. Signal preparation
requires an existing `basename.lfp`, interpreted as interleaved, native-endian
int16 samples. It fingerprints the complete file, selected one-based Theta
channel, LFP sampling rate, channel count and calibration. A channel reader loads
only the selected channel into memory. Preflight checks complete frames, at least
one second of data and sampling-rate compatibility with the legacy spectrogram
window. The full LFP is hashed on each preparation call; performance and memory
use for full recordings have not been benchmarked.

The conventional `basename.InstantaneousTheta.lfp.mat` and `InstantaneousTheta`
variable are retained. `processinginfo.thetaSignal` stores generation provenance.
Legacy caches without provenance are recomputed once; edited cached signal outputs
also invalidate reuse. Managed computation produces only the selected channel,
so old values for other channels are not carried forward as if they were verified.
Signal preparation writes nothing and never generates an LFP. Create/resample
LFP data separately before calling the pipeline.

Theta metrics fingerprint the prepared phase, signal provenance, selected spike
times/sample indices/identities, behavior-file contents and effective intervals
and preferences. Changing behavior, spike intervals or histogram preferences can
reuse the LFP-derived signal. Behavior is loaded only from the named `animal`
struct and requires strictly increasing finite `time` plus matching `speed`
samples; NaN speeds retain the legacy exclusion behavior. Spike `times` are
seconds and `ts` are acquisition sample indices, aligned within one sample.
Invalid zero/out-of-range phase indices fail with guidance rather than silently
shifting timestamps. Spikes beyond the LFP duration remain excluded as before.

When theta is requested but its behavior file or channel tag is absent, old theta
metrics/curves are retired after a successful empty-stage update. The signal file
is retained and the latest signal stage is marked skipped. An explicitly excluded
theta stage retains all results and provenance. Malformed present inputs fail;
they do not silently become empty results.

Pipeline finalization saves the theta cache only after computation and metric
validation succeed, and only when `saveMat=true`. Replacement uses verified MAT
writing, rejects intervening cache edits and avoids rewriting unchanged data.
This is revision checking, not a lock or a transaction across theta, metrics and
other pipeline files. Other legacy operations can still write ancillary files;
`saveMat=false` is not a global read-only guarantee for the whole pipeline.

The public `calcInstantaneousTheta2` entry point now forwards to `ce.processing`.
Its direct-call cache/LFP-creation defaults remain available. It uses scoped
MAT loading so saved workspace variables cannot override its options. Numerical
work is shared with `ce.processing.instantaneousTheta`; optional diagnostic plots
live in `ce.ui.plotThetaMetrics` and are never invoked headlessly.

Scientific conventions are preserved for separate review: the eligibility gate
uses speed > 10, while histogram selection uses `speed_threshold`; spike samples
map through `ceil(ts*srLfp/sr)`; smoothing, bin centers and peak/trough ratios are
unchanged. Component tests compare all signal outputs to a frozen legacy helper.
The tutorial smoke test compares theta metrics on two real spike trains with
synthetic LFP/behavior, checks independent reuse and verifies no-write/failure
preservation. Actual tutorial LFP/behavior, interactive plots and hosted CI have
not been validated by this milestone.

## Reviewed deep/superficial classifications

The `deepSuperficial` stage reads only `deepSuperficialfromRipple` from the
conventional `basename.deepSuperficialfromRipple.channelinfo.mat`. This is an
import of reviewed channel assignments, not a rerun of the classifier. An existing
classification does not require the LFP or ripple-event file. The pipeline never
generates or overwrites those source files, including on `forceReload`.

Channel identity must be explicit: `channel` lists every recording channel once
using one-based IDs. `channelClass` and `channelDistance` must align with it.
The importer normalizes these three fields to recording-channel order; distances
remain in micrometers and NaN distances/empty labels are supported. If the source
includes `ripple_channels`, each electrode group's channel order must match the
session. Cells are mapped through the selected spikes' `maxWaveformCh1` values,
with UID/cluster identity retained in the projection. Equal channel counts alone
are not evidence of correspondence.

Complete source contents, cell identities and peak channels determine cache reuse.
The automatic projection is recorded under
`general.processinginfo.deepSuperficialProjection`, separately from editable
`deepSuperficial` and `deepSuperficialDistance` fields. The source metadata remains
in `general.SWR` and `general.processinginfo.deepSuperficialfromRipple`.
`general.processinginfo.deepSuperficialReview` records override masks, preserved
values and the number of affected cells. Console output reports preservation.

Cell edits are inferred from differences against a previous projection whose
stored output hash still verifies. Known overrides survive reuse, source/peak
channel changes, and later source removal/restoration, including empty labels and
NaN distances. Existing annotations without a trustworthy baseline are retained
conservatively and reported as `legacy_annotations_preserved`; the pipeline does
not silently relabel them as newly computed results. For a forced pipeline rebuild,
the previous MAT cache supplies this annotation context, subject to matching cell
identities/order. This recovery applies to deep/superficial fields, not to every
other legacy field discarded by `forceReload`.

If no classification file, ripple file or Ripple tag exists, the requested stage
retires its automatic assignment and source metadata. Curated cells retain their
values; other cells become empty/NaN, or the fields disappear when no overrides
remain. If ripples or a Ripple tag are present but classification is missing,
preflight requires preparation instead of starting detection. Excluded stages
retain their outputs and do not inspect the source. Malformed classification data
fails before headless computation. `saveMat=false` leaves metric persistence to
the existing pipeline controls and never writes the reviewed channel source.

This import does not establish that a classification is current with respect to
raw LFP, ripple detection, geometry or channel tags. Reconcile/regenerate the source
separately when those upstream inputs change. The existing classifier and review
GUI remain available with their legacy file/figure behavior; classifier numerical
generation and GUI modernization are still outstanding.

The tutorial check uses all 151 cells and the actual reviewed 128-channel file in
a temporary copy. It compares fresh projections exactly with the old pipeline,
preserves existing legacy annotations, checks source edits/manual cell overrides,
and verifies no-write/failure behavior. All five original inputs remain unchanged.

## Core metrics, finalization and saving

`ce.pipeline.runCoreMetrics` manages the `other_metrics` stage. It owns spike counts,
rates, rate variability and instability, CV2, the Mizuseki burst index, refractory
violations and firing-rate response curves. As in the original pipeline, these
metrics are mandatory on every invocation, regardless of `metrics`/`excludeMetrics`.
Matching spike times, identities, totals, interval settings, bin-size preference,
code and output hashes allow reuse. Preflight rejects stale cached spike totals.

The numerical conventions are unchanged: first-to-last-spike duration, subtraction
of exclusion intervals even when using the full spike subset, adaptive histogram
bins with an omitted trailing partial bin, the CV2 cutoff, the burst-index loop and
per-mille refractory violations. These require a separate scientific audit before
changing formulas. An entirely zero-duration population, or an empty unit with
duration exclusions, now fails explicitly instead of failing during indexing/binning.

`updateMetadata`, `cleanMetrics` and `recordRun` separate session metadata, legacy
output normalization and invocation provenance from numerical calculation.
Metadata updates do not invalidate core calculations. Missing optional owned
metadata is removed; database IDs accept finite numeric scalars instead of MATLAB
expressions. Generated deep/superficial Unknown/NaN defaults are distinguished from
manual annotations when a reviewed classification becomes available later.

`beginPersistence` captures destination revisions before calculation.
`saveOutputs` validates outputs and checks both metric/session revisions before
writing. With `saveBackup=true`, it archives the exact previous metrics file,
including extra MAT variables, under `revisions_cell_metrics` using the existing
`cell_metrics_*` convention plus a content hash. Backup failure aborts saving.
Backups occur after successful calculation/validation; `saveMat=false` creates
neither managed outputs nor metric backups. Session files now use verified MAT
replacement and report failures instead of silently swallowing them.

Saving is still a sequence of individual replacements, not a multi-file transaction
or a lock. A later failure can leave earlier sidecars/metrics saved; waveform
sidecars do not yet have concurrent-revision checks. Legacy preparation, callbacks,
database submission and summary figures retain their own side effects, so this
does not make every `saveMat=false` pipeline configuration globally read-only.

`tests/integration/runTutorialCoreSmoke` uses temporary copies of the tutorial
session, spikes and metrics. An optional pre-extraction function handle enables
exact numerical comparison. It checks all 151 cells, reuse, metadata-only updates,
legacy exclusion denominators, exact backups, no-save execution and rejection of
stale totals without changing the original files.

## CellClass imports and custom calculation callbacks

`cell_class_import` reads only the `CellClass` variable from the conventional
`basename.CellClass.cellinfo.mat`. As before, an existing file is imported on every
pipeline invocation, including partial metric runs; it is not controlled by metric
selection or `keepCellClassification`. It writes only the derived
`CellClassBuzcode` field, leaving `putativeCellType` and manual labels untouched.

The source must declare unique finite `UID` or `cluID` values in label order.
When both are supplied, both must agree on the mapping. Reordered sources are
aligned by identity; a source can cover more cells than the selected spike subset.
Every label must be a character row or empty, with empty labels becoming `Unknown`.
Row and column cell arrays are normalized to the output row convention.
`ce.data.cellIdentityOrder` also owns identity matching for spatial/PSTH imports,
which retain their stricter requirement to cover exactly the selected cells.

Compatibility change: count-only CellClass files now fail with an actionable error
in both execution modes; headless preflight catches this before calculation.
Have the producer attach identities using its verified source mapping. Copying the
current spike IDs into an old file solely because the counts match is not a valid
migration. The importer never writes or repairs the source file itself.

The stage fingerprints the whole source file, aligned labels, target identities,
implementation and outputs. Reuse retains generation provenance. Changes to spike
intervals alone do not relabel the precomputed source as newly calculated.
Editing `CellClassBuzcode` invalidates the derived cache and restores source labels
on the next import; use the independent curation fields for manual classifications.
Removing the source retires previously managed imported labels. Without managed
provenance, existing legacy values are retained when no source exists. A forced
rebuild retains the broader pipeline's legacy handling of unrelated old fields.

`ce.pipeline.customCalculationNames` and `runCustomCalculations` separate extension
discovery and dispatch from orchestration. They preserve the `+customCalculations`
package, first-package discovery order, selection/exclusion behavior and callback
signature `(cell_metrics, session, spikes, parameters)`, including both spike
subsets. Callbacks remain uncached. Their output must preserve the metrics struct,
cell count and any existing UID/cluster identity; returned identities must match
the input spike order. Errors propagate before managed saving. This checks the
declared identity, not whether a callback silently reordered unidentified arrays.

Undeclared callbacks remain disallowed in headless runs. Interactive callbacks may
perform their own file/GUI/network operations; dispatch cannot roll those effects
back. The putative-cell-type classification callback and its formulas are unchanged.
Plugin manifests, dependency declarations and callback cache ownership remain
future work.

The tutorial import check uses synthetic pE/pI/empty labels on all 151 real cell
identities in a temporary copy. It checks legacy-compatible assignment, reversed
source order, reuse, source edits, source removal and no-write/failure preservation.
It does not validate biological classification accuracy or an upstream producer.

## Local metric loading and batch assembly

The public `loadCellMetrics` and `loadCellMetricsBatch` entry points remain in the
repository root. Local MAT loading needs only that root on the MATLAB path; it
does not look up database credentials, rewrite session files or change directory.

```matlab
metrics = ce.io.readCellMetrics('/path/session.cell_metrics.cellinfo.mat');
batch = loadCellMetricsBatch('basepaths', {'/path/one','/path/two'}, ...
    'basenames', {'one','two'}, 'headless', true);
[metrics, indices] = loadCellMetrics('cell_metrics', metrics, ...
    'brainRegion', {'CA1','CA3'}, 'putativeCellType', {'Pyramidal'});
```

`ce.io.readCellMetrics` loads only the named `cell_metrics` variable and validates
cell count and identity. `ce.io.loadMetricBatch` loads local MAT files and accepts
an optional `(fraction, message)` progress callback. `ce.data.assembleMetricBatch`
combines already loaded structs without I/O or UI. It preserves requested session
order, duplicates and local UID/cellID/cluster values. `batchIDs` supplies the
session scope; UID values may repeat across sessions but must be unique within one.
Local source paths are made absolute. Source metadata is retained in
`general.batch`, alongside `general.basepaths`, `basenames` and `saveAs` mappings.

Numeric metrics missing from any session receive NaN padding at every position,
including gaps before the first occurrence. Missing nested cell-valued data receive
empty cells; missing top-level labels receive empty strings. Complete numeric
arrays retain their class; padding promotes values to double and rejects large
integers that cannot be represented exactly. Per-cell logical fields now survive
assembly. Nested numeric matrices must have compatible row counts and one column
per cell. Incompatible shapes/types and unsupported metadata outside `general`
fail explicitly instead of silently dropping data. No resampling or numerical
metric calculation occurs in the loader.

Group indices and connection pairs are validated as local one-based positions
before adding session offsets. Legacy per-cell tag/group lists are normalized by
`ce.data.metricGroups`. Session and animal metadata still produce repeated
`session_*`/`animal_*` fields. Nested batches are rejected; load their individual
sessions instead. Single-session files saved by the viewer may contain all-one
`batchIDs`; those remain valid single-session inputs. `truePositive` and
`falsePositive` remain excluded from assembly,
and the existing excitatory/inhibitory connection representation is retained.

Progress windows belong to `ce.ui.metricLoadProgress`. `headless=true` or
`showProgress=false` suppresses this UI. On failure, windows created by the loader
close; caller-supplied progress handles remain the caller's responsibility.
Closing a progress window raises `ce:io:LoadCancelled`, with no partial batch
returned. Cancellation is checked between loads and around assembly, not during
a MAT read or a large concatenation. Batch loading is still eager and holds all
session data in memory; streaming and resource limits remain future work.

Database requests go through `ce.integrations.resolveMetricSessions` only when
explicit session names/IDs are supplied. It preserves request order/duplicates
and calls the existing resolver with `changeDir=false` and `saveMat=false`.
The database integration can still perform its legacy configuration UI/network
operations; only the local loading path has been verified without those effects.
Database behavior is covered with stubs, not a live service.

`loadCellMetrics` now filters supplied metrics directly and returns batch results
without attempting a second unrelated file load. Filtering is OR within a filter
and AND across filters. Brain-region/animal/label matching remains exact; cell
type/synaptic-effect/deep-superficial matching remains substring-based. Ground-truth
filters read the correct container, and absent fields/tags produce no matches.
Filters return indices without modifying or subsetting the source data.

Compatibility changes: missing/malformed files and incompatible batch dimensions
now raise errors instead of returning empty/partial results or silently skipping
data. Batch loading supports MAT only; non-MAT batch requests are rejected.
Single-session JSON/NWB loading still uses the legacy adapters and was not
validated in the loader milestone. Viewer replacement checks are described below.

The tutorial check assembles 302 cells from two temporary copies of the complete
151-cell metrics file. All fields match the frozen legacy batch loader exactly,
excluding benchmark timings. It also checks single-session filtering, no progress
figures in headless mode, unchanged cwd and unchanged source/copy file hashes.

## Guarded viewer reload and session switching

CellExplorer's reload, file-picker and database-session selection callbacks now
use `ce.ui.tryMetricLoad`. Loading and identity validation happen before replacing
the active metrics. A failed read or closed progress window retains the current
dataset, selected cell, edits and undo history. Successful file reads use only the
named `cell_metrics` variable and do not change the working directory.

After loading, the viewer asks before discarding unsaved changes, defaulting to
Cancel. The prompt does not save or discard anything itself. A clean reload also
asks for confirmation. The state snapshot is taken after loading/confirmation,
so edits made while a progress callback yields are included. Reentrant load
requests are ignored while a replacement is in progress. Success and cancellation
are logged without another modal confirmation; errors report the actual cause.

If legacy session initialization fails after starting to update state, the viewer
restores metrics, dirty-cell tracking, undo history, cell-type assignments, selected
cell, preferences, plotting data, reference/ground-truth state and source paths.
It also restores the captured random state and working directory. Surviving
control properties, the Save indicator and figure title are restored; dynamic tag
buttons are rebuilt. Destructive tag-button rebuilding is deferred until the end
of initialization. If graphics restoration itself fails, the model remains
restored and the error explicitly advises saving before reopening the viewer.

`ce.ui.readMetricSelection` records the selected filename and handles basenames
containing dots. `ce.ui.reloadMetricSelection` honors that filename or the single
session's `saveAs`; batches honor each session's own `saveAs`, including mixed
names. Reload no longer silently selects the default `cell_metrics` file when
the user opened another metrics file.

The same boundary also covers explicit reinitialization, cached and selected
reference/ground-truth loads, and exploring those comparisons as primary data.
Initial command-line loading and other legacy entry points still need review. It does not provide disk rollback or undo external work
performed by custom plotting/spike callbacks. Keeping current and candidate
datasets available during replacement increases peak memory use. Rendering after
a successful commit remains in the existing main loop.

`runTutorialViewerLoadSmoke` exercises the actual viewer and menu callbacks with
temporary copies of the 151-cell tutorial metrics, then a 302-cell batch. Dialogs,
database selection, analytics and preference persistence are stubbed; PCA is used
for test visualization. Checks cover missing files, a deliberately late
initialization error, cancelled discard, successful reload/file/batch switches,
and a real progress window closed by the test immediately after construction.
They verify retained metrics/history/selection and the Save indicator, unchanged
cwd and an unchanged original metrics file. This is a focused GUI smoke check,
not coverage of every plot or a live database service.

## Viewer display preparation and profiling

`ce.ui.prepareDisplayData(metrics, logIntervals)` prepares interpolated waveform
arrays, waveform z-scores, normalized ACG/ISI arrays and theta display curves
without graphics, file access, cwd changes or random sampling. The viewer calls it
before updating controls and edit history. It preallocates waveform matrices and
validates waveform/time dimensions and finite increasing time axes.

The formulas retain the legacy common time grid, per-cell spline calls, zero
columns for missing/NaN waveforms, NaN theta handling and division by range without
minimum subtraction. Matrix-valued spline interpolation was evaluated but rejected
because it introduced floating-point differences. The frozen legacy implementation
is kept as a test fixture. A partially present waveform display cache is now
repaired; previously the vector-valued cache check could skip it.

The existing `general.initialized` display-cache convention remains in use. It
does not establish freshness when inputs change. This component does not migrate
embedding calculations or reference-data preparation, and rendering after a
successful replacement remains in the legacy main loop.

`profileTutorialViewer` builds a scaling fixture from repeated tutorial metrics,
opens the actual viewer and profiles the first display plus three cell advances.
`runTutorialDisplaySmoke` checks every prepared field against the frozen code and
alternates five warmed preparation measurements. Both keep source files read-only;
the GUI profiler disables database/analytics and preference writes and explicitly
uses PCA. These checks need a MATLAB graphics environment and are separate from CI.

The [recorded measurements](benchmarks/viewer-2026-10-26.json) use 10 copies of 151
cells, not 10 independent recordings. Profiled first-ready observations were about
9–10 seconds, with UI/table construction a larger cost than file reading or display
preparation. Timer polling, profiling overhead and graphics startup affect these
observations; they do not establish a startup speedup. In the paired warmed run,
median preparation time was 53.9 ms for the old block and 44.5 ms for the extracted
component. All resulting fields matched exactly. Larger/different recordings,
default t-SNE/UMAP configurations and memory ceilings remain to be profiled.


## Tables created and populated on demand

`ce.ui.metricTableData(metrics, fields, cellIndex)` formats only the selected
cell, preserving the legacy numeric/text conversion and older MATLAB NaN rule.
The viewer no longer stores a string table for every cell in the batch. Visible
metrics are read from current values rather than a session-initialization cache.
The filtered/sorted cell list retains its existing behavior and preserves custom
column headings when switching table modes.

The Tags table is created on first opening its tab, then reused. Its checkboxes
are populated from the active highlight/include/exclude state, including after
failed-load restoration. Preference tags absent from the current recording no
longer cause highlight rendering to access missing fields. When the Table data
preference is None, the main table is also deferred until the user selects a
visible table mode; an empty panel preserves the layout slot.

`runTutorialViewerLoadSmoke(source, tableMode)` accepts initial table modes 1, 2
and 3. It verifies initial widget counts, opening/reusing tables, custom columns,
sorted row identity, cell selection, tag-filtered list rows, navigation, and
restoring visible table values and tag state after a failed reload. A test-only
tag is added to the temporary fixture; original tutorial files remain untouched.
The harness explicitly cleans up dialog stubs so all three modes can run in one
MATLAB process. These checks use PCA and do not cover every custom plot.

The [table measurements](benchmarks/viewer-tables-2026-10-26.json) compare four
runs per version in balanced order after warming both versions, using 1,510 cells.
Median session initialization decreased from 357 ms to 281 ms; first-ready
medians were 2.705 s and 2.567 s, with overlapping ranges. Navigation observations
were about 264 ms for both versions, limited by the 250 ms timer polling interval.
These results support reduced initialization work, not a broad navigation or
startup-speed claim. The first opening of each deferred table still incurs its
widget cost, and the filtered cell list is not virtualized.


## Reinitialization and comparison loading

Explicit reinitialization uses the current in-memory annotations and embedding.
It refreshes prepared data while retaining dirty-cell tracking, undo history,
selected cell, class selection, text/tag filters and comparison selections. It
requires no discard prompt because it preserves curation. Preparation failures
restore the previous metrics, view and RNG state; a successful reinitialization
still allows undoing earlier edits. Initialization also no longer blanks unrelated
text fields when a cell lacks animal metadata.

Reference and ground-truth loading uses the same guarded operation boundary.
`ce.io.readCellMetrics(file, variableName)` reads only `cell_metrics`,
`reference_cell_metrics` or `groundTruth_cell_metrics`, validating cell identity.
`ce.ui.prepareComparisonData` takes explicit preferences, axis bounds, log
intervals and a smoothing kernel, and returns prepared metrics, display data and
comparison limits without mutating the viewer. Its legacy histogram, smoothing,
waveform and ACG formulas are preserved and compared to a frozen reference.

A candidate is prepared before replacing an active comparison. Existing tabs and
listboxes are reused. Rollback restores comparison data, axis bounds, list values,
menu checks and selected tabs, and removes tabs created by an unsuccessful load.
A failed or cancelled first load does not enable an empty overlay. Comparison
loading does not discard primary-session annotations. Exploring a comparison as
primary data uses the ordinary unsaved-change confirmation and rollback path.

Selected comparison batches are cached through verified `ce.io.writeMat` only
after preparation and control updates succeed. Cache-write failures restore the
previous active comparison; existing files are protected by staged replacement.
The established cache filenames, named variables and raw-cache representation
remain unchanged. Reference selection can use the local paths returned by the
selector; missing inputs retain the repository/download fallback. Downloads and
copies are staged and validated before entering the per-session cache.

The viewer smoke test runs an exact temporary copy of `CellExplorer.m`, keeping
all comparison caches and catalogue files outside the repository. It exercises
successful and failed reinitialization, undo, cancelled comparison selection,
wrong-variable caches, malformed comparison preparation, cache-write failure,
ground-truth selection controls, progress cancellation and declined/accepted
exploration. It yields back to the main loop to render both comparison overlays.
The ground-truth dialog's controls are real; its wait/selection is automated.

Limits: rendering after commit remains in the legacy loop. Arbitrary custom
callback side effects are outside rollback. The ground-truth catalogue retains
its existing session-based selection and best-effort list-cache behavior.
Successful per-session downloads may remain cached after later cancellation;
this is not a multi-file transaction. Live database/network services, other MATLAB
releases and every custom plot were not exercised.

Validation on MATLAB R2024b Update 9: 186 component tests passed, and all three
initial table modes passed the live smoke. Comparison preparation matched the
frozen code exactly on 151 and 1,510 tutorial-derived cells. The ground-truth
comparison fixture assigns a synthetic class to all cells; it tests preparation
compatibility, not biological classification accuracy. Original session, spikes
and metrics file hashes were unchanged.


## Neurosuite spike import

`ce.io.importNeurosuiteSpikes(session, ...)` imports Neurosuite/Klustakwik sorting
without dialogs, database access, cwd/RNG changes or file writes. It reads named
`.clu`/`.res` files and optionally `.spk` waveforms. Supply existing local metadata;
the function does not call metadata loaders, infer a session interactively, read a
spikes cache, or extract waveforms from raw `.dat` data.

```matlab
spikes = ce.io.importNeurosuiteSpikes(session, ...
    'clusteringpath', 'sorting', ...
    'getWaveformsFromSource', true);

% Review the intended pipeline stages using the imported in-memory spikes.
report = ce.pipeline.preflight('session', session, 'spikes', spikes, ...
    'metrics', {'waveform_metrics','acg_metrics','other_metrics'}, ...
    'excludeManipulationIntervals', false);
```

The default clustering path comes from `session.spikeSorting{1}.relativePath`;
an explicit empty path uses `session.general.basePath` directly. `basename`
defaults to `session.general.name`. `electrodeGroups` defaults to scalar NaN for
numeric discovery/order, or accepts a distinct positive integer vector whose
order is preserved. `raw_clusters=true` reads and discovers files in OriginalClus.
Source waveforms with OriginalClus are rejected because their alignment is not
declared. The previous implementation failed later on an undefined waveform
variable for that combination.

Sample timestamps become seconds using `session.extracellular.sr`. Cluster IDs
0 and 1 remain excluded, and UIDs remain sequential in group/cluster order;
cluster IDs may repeat across groups. The legacy 0.5 ms `uniquetol` operation is
unchanged. Waveform means/stds still use every source spike assigned to a cluster,
including spikes whose timestamps are collapsed by `uniquetol`. Peak channels
retain zero-based `maxWaveformCh` and one-based `maxWaveformCh1`.

Source waveforms require `nChannels`, one-based `electrodeGroups.channels`, and a
positive `leastSignificantBit` or explicit `LSB` in microvolts/bit. The component
uses session scaling by default; the public loader passes its resolved LSB to
preserve legacy behavior. Source waveform import retains the existing fields and
does not invent waveform time axes. Pipeline stages requiring additional waveform
fields must prepare them from raw data or receive an appropriate existing cache.

The importer checks required file pairs, integer columns, timestamp/assignment
lengths, group/channel metadata and complete int16 waveform frames. It reports
errors rather than returning partial units, and closes binary file handles even
on failure. Non-numeric backup suffixes are ignored during discovery. A dataset
containing only excluded noise clusters reports `ce:io:NoSortedUnits`.

`loadSpikes` retains its public options and routes the Neurosuite/Klustakwik and
Phy branches through components. Its metadata/private-helper lookup and other format
implementations remain in place. Cache reads load only the named `spikes`
variable; final cache writes use `ce.io.writeMat`. Save failures now propagate as
errors instead of warning and appearing successful. Saving still precedes output
filtering, so an output UID filter does not trim the saved spike cache. These are
per-file safeguards, not a transaction across all legacy importer/preparation
side effects.

Regression tests compare every imported field against frozen legacy calculations,
including group order, duplicate timestamps, source waveforms, single-spike units,
channel indexing and scaling. They also cover malformed inputs, OriginalClus,
handle cleanup, cache failure/preservation, filtering, and passing imported spikes
to a headless core-metrics run. `runTutorialSpikeLoadSmoke(source)` checks every
cached spike field on a temporary tutorial copy; the tutorial does not include the
original `.clu/.res/.spk` inputs, so this is not a raw-import validation on that
recording.

Managed Neurosuite import is available through the explicit `spikeImport` option
described below. Other sorting formats, source-waveform streaming and independent
original sorting datasets remain future work.

Validation for this extraction: 199 component tests passed on MATLAB R2024b
Update 9, with no parse diagnostics in 146 checked files. Every field in the
151-cell tutorial spike cache was unchanged through legacy loading, and original
session/spikes/metrics hashes were unchanged. Raw-format comparisons use temporary
controlled fixtures because the tutorial lacks the original sorting files.

## Managed sorting import and revision identity

Headless processing can import Neurosuite/Klustakwik or Phy sources directly, with
content-verified reuse. The default remains supplied/cached spikes. Opt in with a
scalar `spikeImport` struct; do not also supply `spikes`:

```matlab
options = {'session', session, 'headless', true, ...
    'spikeImport', struct('format','neurosuite'), ...
    'metrics', {'waveform_metrics','acg_metrics','other_metrics'}, ...
    'excludeManipulationIntervals', false};
report = ce.pipeline.preflight(options{:}); % May compute an import; never writes.
disp(report.errors)
cell_metrics = ProcessCellMetrics(options{:});
```

This example extracts waveforms from the recording's `.dat` file. The import
options are `format`, `clusteringpath`, `electrodeGroups`, `raw_clusters`,
`getWaveformsFromSource` and `LSB`. Format defaults to
`session.spikeSorting{1}.format`; supported formats are Neurosuite/Klustakwik and Phy.
Other options retain the component defaults above. Timestamp-only imports need
raw waveform extraction to supply peak channels for processing. Importing `.spk`
waveforms supplies peak channels but does not create the additional waveform
fields required by waveform-metric calculation. Unsupported formats and
conflicting inputs fail preflight without falling back to interactive loading.

`ce.pipeline.prepareSpikeImport(session, options)` returns versioned spikes, a
stage result, an in-memory cache and a pending persistence description. Import
provenance lives in `spikes.processinginfo.importProvenance`, and pipeline runs
also record it under `cell_metrics.general.processinginfo.stages.spike_import`.
The separate `basename.spikeImport.cache.mat` contains `spikeImportCache`;
managed import does not replace `basename.spikes.cellinfo.mat`. Only successful
pipeline persistence writes this cache. `saveMat=false` leaves it untouched;
`forceReloadSpikes=true` explicitly recomputes the import.

Reuse checks hashes of every consumed `.clu/.res/.spk` file, sample rate, selected
groups, effective waveform scaling/channel metadata, importer code, environment
and cached outputs. It retains the original generation provenance. Full file
hashing adds I/O cost, including on reuse. Source files and group discovery are
checked again after preparation and before persistence; concurrent cache changes
also abort saving. This is optimistic revision checking with verified individual
file replacement, not locking or a transaction across every pipeline output.

Managed spikes carry `processinginfo.sortingRevision` and a binding to their
original UID/cluID/sample-rate/timestamp arrays and shankID when supplied by the
source. Processing validates that
binding before filtering and carries the original revision to
`cell_metrics.general.sortingRevision`. Source assignment/timestamp contents,
group selection/order and sample rate determine the revision; waveform bytes,
scaling and file locations do not. Byte-level edits to assignment/timestamp files
conservatively change it even when their parsed values are equivalent. This is
source revision identity, not evidence of biological cell identity.

Metrics from a different revision cannot be reused, even with matching UIDs and
cluster IDs. An unversioned legacy metric cache cannot silently adopt a managed
revision: use a new `saveAs` or `forceReload=true` with every required metric stage,
preserving and reconciling old curation separately. Annotation application/save
requires matching revisions whenever either side declares one; batch checks use
the selected session's `general.batch` metadata. Annotation backups retain the
revision. Two unversioned legacy datasets still use their existing UID/cluster
checks. Direct legacy import/load paths do not acquire managed revisions, and
these checks do not cover every viewer whole-file save path.

Tests cover cache reuse, content changes with restored mtimes, waveform-only
invalidation, modified cached outputs/code provenance, new group discovery,
concurrent cache edits, rejected metric/annotation reuse, batch revisions and
file preservation. A fresh synthetic recording runs import, raw waveform
extraction, waveform/ACG/core metrics and subsequent cache reuse end to end.

Validation: 215 component tests passed on MATLAB R2024b Update 9; no parse
diagnostics in 155 checked files. The 151-cell tutorial cached-spike check matched
every field, with the original session/spikes/metrics hashes unchanged. Original
sorting files are absent from that tutorial, so managed raw import was verified
on synthetic recordings.

## Phy spike import

`ce.io.importPhySpikes(session, ...)` reads Phy spike assignments/timestamps and
optional amplitudes/plugin/cluster metadata without UI, file writes, metadata
callbacks or cwd/RNG changes. The legacy `loadSpikes` Phy branch delegates to it.
Use the normal CellExplorer path setup, including `toolboxes/npy-matlb`.
Options are `basename`, `clusteringpath`, `labelsToRead`, `raw_clusters` and
`getWaveformsFromSource`; the last two currently require false. Managed Phy
import accepts these options except `basename`, which comes from the session.

```matlab
spikes = ce.io.importPhySpikes(session, 'labelsToRead', {'good','mua'});
cell_metrics = ProcessCellMetrics('session', session, 'headless', true, ...
    'spikeImport', struct('format','phy','labelsToRead',{{'good'}}), ...
    'metrics', {'waveform_metrics','acg_metrics','other_metrics'}, ...
    'excludeManipulationIntervals', false);
```

The managed example extracts waveforms from `.dat` and supports timestamp-only
Phy sources without inventing peak channels or shanks. Preflight permits missing
channels/shanks only when managed raw waveform extraction will compute them.
Standalone output preserves whichever fields the source/legacy importer supplies.

Required files are `spike_clusters.npy`, `spike_times.npy` and a label table.
Label precedence remains: nonempty `cluster_group.tsv`; otherwise, if that file
exists but is empty, `cluster_KSLabel.tsv`; otherwise `cluster_groups.csv`, then
`cluster_KSLabel.tsv`. Table order determines sequential UIDs; `labelsToRead`
defaults to `{'good'}` and matches case-insensitively. Clusters absent from the
spike arrays are skipped. The unchanged 0.5 ms `uniquetol` selection determines
timestamps, original spike-row `ids` and optional per-spike amplitudes.

Optional plugin metadata requires `cluster_ids.npy`, `shanks.npy` and
`peak_channel.npy` together. Peak channels convert from zero to one based, and
`rez.connected`, when present, remaps them to recording channels. Only the named
`rez` variable is loaded. As in the legacy code, electrode-group membership
determines `shankID`; the plugin's `shanks.npy` values are read but not assigned.
Optional `cluster_info.tsv` supports `id` or `cluster_id` and overrides peak
channels without recomputing that plugin shank assignment. It still stores
`phy_amp = amp + 1`. These legacy conventions are intentionally preserved and
need a separate scientific review.

Managed reuse hashes all consumed arrays/tables, relevant channel metadata,
options and reader implementations. Rediscovery catches optional metadata
appearing/disappearing and changes in label-file precedence. Membership identity
includes assignment/timestamp/label files and label selection; amplitude-only
changes invalidate the cache without changing the sorting revision. Source shank
changes also alter the bound identity when that field is present.

Compatibility tightening: malformed/truncated arrays, duplicate table IDs,
incomplete plugin sets, missing selected-cluster metadata and out-of-range or
ambiguous channel mappings fail explicitly. The bundled reader's numeric NPY
v1.0 format is supported, with shape and complete-payload checks; other NPY
versions/object arrays are rejected. `raw_clusters=true` is rejected because the
old Phy path used an undefined tolerance. `getWaveformsFromSource=true` is also
rejected: the old template path used Python IDs directly as MATLAB indices, and
template indexing/scaling has not been validated. Use raw waveform extraction;
this refactor does not silently correct those scientific behaviors.

Frozen legacy comparisons cover label ordering/fallback, timestamp and amplitude
selection, both cluster-info ID headers, plugin mapping and field precedence.
Synthetic tests also cover malformed inputs, handle cleanup, cache/revision
changes, public-loader save/filter behavior and failure preservation. A fresh Phy
recording completes import, raw waveform extraction, waveform/ACG/core metrics
and subsequent reuse. Independent real Phy exports and source templates remain
outside this validation.

Validation: 228 component tests passed in MATLAB R2024b Update 9, including
one-dimensional/big-endian NPY files and cluster ID zero. No parse diagnostics
were found in 160 checked files. The tutorial check matched every cached field
for 151 cells; original session/spikes/metrics hashes remained unchanged.

## Guarded viewer saves and backup restoration

The viewer's ordinary **Save**, **Save As**, batch annotation saves and **Restore
from backup** now share curation identity checks. `ce.curation.annotationOrder`
maps session-local UIDs, verifies cluster IDs when both datasets supply them and
requires matching sorting revisions whenever either dataset declares one. Two
unversioned legacy datasets retain their UID/cluster checks.

`ce.curation.saveMetricSnapshot(metrics, file)` writes new MAT/JSON/NWB exports
and guards replacement of existing MAT files. An existing file must contain
compatible metrics; batch snapshots also require matching session names, paths
and order before comparing each session's local identity/revision. Every
replacement first archives an exact, hash-verified copy under
`revisions_cell_metrics`, including extra MAT variables. This increases backup
disk usage compared with annotation-only snapshots. Backup failures abort the
replacement. Existing JSON/NWB exports cannot be checked by this boundary, so
choose a new filename for those exports.

Destination contents are checked before reading and again after staging,
immediately before replacement. The viewer supplies its editing-session revision
and offers the reconciliation flow described below when it changes. Scripted
calls that omit an expected hash retain only the compatible read-to-write check.
These are optimistic checks, not filesystem locks. The low-level
`ce.io.saveCellMetrics` remains an explicit format writer without curation policy.

Single-session Save follows the loaded `general.filename` when present and clears
dirty state only after success. Saved metadata then contains an empty dirty-cell
list. Save As remains an independent export and leaves edits marked unsaved for
their source session. Batch failures/cancellation retain the affected cells as
dirty while successful sessions are cleared.

`ce.curation.captureAnnotations` and `writeAnnotationBackup` capture one complete
session with UIDs, optional cluster IDs and sorting revision. `restoreAnnotations`
prepares a candidate without changing the original metrics. It remaps annotations
by identity and group members through actual selected batch indices, including
noncontiguous selections. Scientific fields are not restored. Count-only legacy
backups without UIDs are rejected; they require explicit reconciliation rather
than assuming equal cell counts prove identity.

Restore validates the candidate before backing up current annotations, then uses
the viewer's existing snapshot/rollback boundary to apply it. Rejected restores
leave edits/history intact. The backup picker honors alternate `saveAs` names.
Multi-cell undo now records each cell's label, region and deep/superficial value
instead of repeating the first cell's value across a restored selection.

`runTutorialViewerSaveSmoke(source)` exercises real viewer callbacks on temporary
151-cell and 302-cell tutorial copies: rejected Save/Save As, new export, backup
failure, exact successful backup, restore rejection/success/undo and partial batch
save failure. The original tutorial is never a save destination. Ground-truth
subset exports and manual monosynaptic saves have their own guarded boundaries
described below, followed by durable recovery journaling.

Validation: 240 component tests passed in MATLAB R2024b Update 9; no parse
diagnostics in 169 checked files. The new live save/restore check and existing
viewer load/reinitialize/comparison rollback check (table mode 1) passed using
temporary 151-cell and 302-cell datasets. The tutorial's original session,
spikes and metrics file hashes remained unchanged.

## Ground-truth catalog and manual connection saves

`ce.curation.groundTruthSubset(metrics, indices)` prepares a single-session export
without changing the source. Overlapping tags export each selected cell once,
preserving first-selection order. Per-cell arrays and nested curves are subsetted
without recalculation; group members map to the exported order. Batch exports use
the selected session's metadata/revision and omit batch IDs. UI-derived numeric
labels, z-scored plot fields, connections and the source dirty-cell list are not
exported. Numeric/logical storage types are preserved.

`ce.curation.saveGroundTruth(metrics, indices, file)` permits the selected catalog
subset to grow or shrink. Before replacing an existing catalog file, it verifies
that every old cell belongs to the complete source session, checks cluster and
sorting revisions, and compares source name/path metadata when available. It
then archives the exact previous MAT file and verifies its destination revision
after staging. A source mismatch fails without replacing the catalog. The viewer
reports per-session failures, preserves source edits, and honors cancellation
without exporting the previously selected tags.

`ce.curation.beginMonoSynReview` reads named metric/detection variables and captures
both file hashes before opening the review GUI. It validates positional detector
indices against the session's cluster/shank identities and maps them to viewer
cells by UID. New pipeline detections include `processinginfo.cellIdentity` with
UIDs, cluster/shank IDs and sorting revision. Versioned metrics require this
matching detection identity; rerun detection to upgrade an older file. Legacy
unversioned pairs retain explicit index/cluster/shank checks, which cannot prove
that reused identifiers still represent the same sorting. The GUI receives a
local position, including when UIDs are nonsequential.

`saveMonoSynReview` accepts only selections from unchanged automatic detection
data. It preserves legacy effect rules (inhibitory assignment takes precedence)
and excitatory-only in/out counts, including the viewer's histogram truncation.
Existing transmission probabilities are remapped when their old pairs still
identify every selected pair; otherwise the corresponding probability field is
removed for later pipeline recomputation. No transmission formula is changed.
`applyMonoSynReview` maps this same projection into single/batch viewer data,
clearing removed inhibitory pairs and preserving unrelated unsaved annotations.

Both replacement MAT files are staged/verified and both originals archived before
either is replaced. If the second replacement throws, the first is restored from
its exact backup only while it still matches this operation's staged content.
A concurrent edit prevents rollback and produces `ce:curation:PartialMonoSynSave`
with both backup paths. This handles caught failures; it is not a two-file atomic
transaction, crash journal, lock, or guarantee against process/power loss.

The viewer retains an unsuccessful review in `UI.monoSyn.pendingReview` and
updates its connection model only after both saves succeed. Retrying against
unchanged files reuses that draft. Changed inputs or another session require an
explicit choice to discard the draft before opening a new review; stale choices
are never silently applied to new inputs. Pending reviews are also checkpointed by the recovery journal described below.
A post-save view-refresh failure is reported as a committed save requiring reload.

`runTutorialSpecialSaveSmoke(source)` tests real viewer export/save callbacks on a
temporary 151-cell copy with synthetic connection candidates and deterministic
review/dialog responses. It covers overlapping tags, cancellation, catalog
revision conflict, nonsequential UIDs, concurrent metric edits, retained review,
backup failure/retry, cleared inhibition and untouched annotation edits. The
manual CCG-review GUI itself and live scientific classification choices are not
automated by this smoke check.

Validation: 253 component tests passed in MATLAB R2024b Update 9; no parse
diagnostics in 178 checked files. Specialized viewer callbacks passed, and the
separate two-unit tutorial monosynaptic pipeline check matched legacy numerics,
retained manual selections, invalidated changed inputs/options and verified
archives. The cached-spike check matched every field for 151 cells, and all
original tutorial session/spikes/metrics hashes remained unchanged.

## Recovery journals for unsaved curation

The viewer captures an annotation baseline when opening each source session and
writes compact drafts under `<basepath>/.cellexplorer/recovery/`. Each MAT file
contains a named `recovery` variable with schema version 1, the canonical source
path/hash, baseline and edited annotations, dirty UIDs, and any pending connection
selection with its source/detection hashes. Scientific arrays and CCGs are not
copied into the journal. Each viewer has its own UUID filename for each source.

Checkpoints run after completed callbacks return to the main viewer loop, before
saving or replacing the selection, immediately after a connection review returns,
and on normal viewer exit. Unchanged drafts are not rewritten. This supplements
the existing workspace autosave, whose hook runs before an edit is applied.
A crash before the next checkpoint can still lose the newest edit. A callback
that fails before returning to the loop is not guaranteed to have checkpointed.
Read-only or full disks report checkpoint failures and preserve in-memory edits;
they cannot provide disk recovery. Journaling requires a resolvable session path.

On opening a session, choose **Recover**, **Later**, or **Discard draft**. The
**File > Recover unsaved changes...** action offers the same operation later.
Multiple drafts require selecting one; they are never silently merged. Recovery
checks the exact current source bytes, UID/cluster identity, sorting revision
when present, and the loaded baseline annotations before applying a draft. A
pending review also requires unchanged detection bytes and automatic results.
Malformed or incompatible drafts remain on disk with an error message. Legacy
unversioned sessions retain UID/cluster and exact-file checks; this does not
create biological sorting identity that was absent from the source.

Recovery changes only the viewer's annotation state, with undo and its existing
rollback boundary, and restores pending reviews for the normal review/save flow.
It does not overwrite metric/detection files or recalculate scientific results.
Ordinary successful saves retire the matching owned and accepted drafts; failed
sessions in a batch retain theirs. Save As leaves source drafts intact. Explicit
session replacement with **Discard changes** retires the discarded state only
after the new selection loads successfully. **Later** leaves a draft untouched.
Deleting/replacing a journal checks its expected hash first, so changed drafts
are preserved. Discarding a pending review never accepts changed source bytes.

A pending review also survives saving annotations first. Successful source saves
return the exact replaced and staged-file hashes. `ce.curation.refreshMonoSynReview`
advances its context only when the save replaced the reviewed revision and the
detection file/results remain unchanged. A save involving external changes cannot
silently rebase the review. Once the remaining draft is checkpointed against the
confirmed save, superseded accepted drafts can be retired; checkpoint failure
preserves them.

Journal staging and hash checks are optimistic protections, not filesystem locks,
conflict merging, a multi-file crash transaction, or a power-loss guarantee.
Exact-file checks deliberately refuse replay after source files change; they do
not guess how to merge annotations or review choices. Live same-sorting annotation reconciliation is described below; merging a stale
recovery journal after its source has changed remains separate work.

`runTutorialRecoverySmoke(source)` uses temporary 151-cell tutorial copies and
synthetic connection candidates. It exercises annotation-only checkpointing,
immediate review checkpointing, close/reopen, Later, recovery, undo, review retry,
saving annotations before a pending review, another recovery, draft retirement
and a clean subsequent reopen. Review/dialog choices are
stubbed; this is not an interactive assessment of the CCG review GUI or a
process-kill/power-loss test. The original research session is never written.

Validation: 267 component tests passed in MATLAB R2024b Update 9, with no parse
diagnostics in 188 package/test/entry-point files. Recovery tests include changed
sources/baselines/sorting, reordered UIDs, separate owners, malformed/tampered
journals, blocked checkpoint replacement, partial batches and pending-review
save order. Live recovery, ordinary save/restore and specialized-save checks
passed on temporary tutorial copies. Cached spike fields and the original
session/spikes/metrics hashes were unchanged. No process-kill, power-loss or
network-filesystem failure injection was performed.

## Concurrent annotation edits and reconciliation

Ordinary single/batch viewer saves now supply the source revision captured when
opening the editing session. A same-sorting file change, including a change to an
unrelated scientific field, blocks replacement and preserves dirty state and
recovery drafts. Save As uses that same guard when its destination is a currently
loaded source; exports to other destinations retain the existing identity/backup
checks. Starting a new connection review also checks the viewer's source revision.
Successful saves advance the baseline using their exact staged-file receipt; a
subsequent external write cannot become the viewer's expected revision by accident.

Use **File > Reconcile changes from disk...** to prepare a combined in-memory
result. The viewer compares the original on-disk annotation baseline, current
local annotations and current disk annotations, matching session-local UIDs and
checking cluster/sorting identity. Unversioned legacy sources retain structural
UID/cluster checks only; reused identifiers cannot prove biological identity.
Independent per-cell/field edits combine;
identical edits agree. Group membership additions/removals combine per cell.
Divergent scalar values, incompatible field representation changes and group
removal versus editing require **Keep mine**, **Use disk**, or **Cancel**. Whole
field/group conflicts display group members as cell positions within the source.
Batch group names remain shared; removing one session's members can leave an empty
shared group name. Missing fields may regain the viewer's normal display defaults.

Reconciliation reloads current scientific data for every selected source before
applying the combined annotations. This keeps later saves from restoring stale
scientific values. Preparation, choices and application verify source hashes;
a further disk change aborts the operation. Cancellation and failed application
preserve the old viewer model, edit history and baseline. A successful reload
starts a new history with undo for the reconciled annotation changes. It may reset
selection/filter state as an ordinary session initialization does. No source is
written until the user saves; prior drafts remain until that save succeeds.
Sessions with reconciled edits are conservatively marked dirty in full.

A pending connection review must be saved or explicitly discarded first. The
**MonoSyn > Discard pending connection review** action retains
annotation edits and never rebases a source hash. Changed inputs do not silently
advance a review. Stale disk journals are still preserved and rejected by recovery;
this reconciliation flow currently operates on live viewer edits, not a stale
journal whose source has since changed.

The pure APIs are `ce.curation.mergeAnnotations` (three-way comparison/choices),
`prepareAnnotationReconciliation` (consistent source reads),
`resolveAnnotationReconciliation` (fresh data plus resolved annotation snapshots),
and `verifyReconciliation` (revision checks). Baselines are captured at viewer
initialization; arbitrary supplied structs do not carry a verifiable prior editing
history. Direct scripted `saveSessionAnnotations` calls can pass an expected hash
as a fourth argument. Omitting it retains the compatible read-to-write guard, not
protection for an earlier editing session. Hash checks are optimistic and do not
eliminate the final check/rename race or provide network-filesystem locks.

`runTutorialConflictSmoke(source)` and `runTutorialConflictSmoke(source,true)`
exercise the real viewer callbacks on temporary 151-cell/302-cell copies. They
cover stale Save/Save As, conflict cancellation, disk changes during choices,
independent and conflicting annotations, current scientific data, undo, final
save, and journal retirement. Dialog choices are deterministic stubs; physical
multi-process races and interactive usability are not simulated.

Validation: 277 component tests passed in MATLAB R2024b Update 9; no parse
errors were found in 194 package/test/entry-point files. Live single/batch conflict
checks, five-launch recovery, ordinary save/restore/partial-batch checks and
specialized-save checks passed. All cached tutorial spike fields matched and the
original session/spikes/metrics file hashes remained unchanged.

## UI review and next priorities

The [UI-focused review](cellexplorer-2.0-plan.md#ui-focused-review-cellexplorer-neuroscope2-and-session-editor-2026-10-26)
now prioritizes CellExplorer, NeuroScope2 and `gui_session`. It covers reproduced
correctness/resource issues, cross-UI persistence gaps, performance measurement,
workflow improvements and scientific plot/illustration design. Current screenshots
and isolated observations are in
[`benchmarks/ui-review-2026-10-26`](benchmarks/ui-review-2026-10-26/observations.json).
This was a review; production UI code was not changed. The first implementation
slice should address NeuroScope2 typed reads/resource ownership and validated,
guarded session editing before broader rendering changes.

## UI correctness increment (2026-10-26)

NeuroScope2 now uses precision-aware sample windows and owns its file readers.
Raw/LFP navigation, EOF handling and short/empty recording behavior have synthetic
coverage. LFP precision is `extracellular.precisionLfp`, defaulting to `int16`.
The existing reference, scaling and filtering formulas are preserved.

The session editor validates Apply/Save, parses numeric inputs without evaluation,
retains edits after failures, and guards disk saves against external revisions.
Previous files are preserved byte-for-byte in `revisions_session/`. **Apply & Close**
returns edits to the caller; **Save** writes them; **Cancel** restores the inputs
without undoing files already saved. See the [implementation status](cellexplorer-2.0-plan.md#ui-implementation-binary-readers-and-validated-metadata-edits-2026-10-26)
for remaining UI work and validation limits.

Component suite: 289 passing tests, with 204 files passing parse checks. Run the
opt-in GUI correctness checks in separate MATLAB processes (substitute the tutorial
path for `source`); they only write temporary recordings and copied metadata:

```matlab
addpath('tests/integration');
runUIRobustnessSmoke(source, 1:3); % Invalid/apply/save/conflict/cancel session edits
runUIRobustnessSmoke(source, 4:6); % int16/int32 raw and independent int16 LFP reads
runUIRobustnessSmoke(source, 7); % Short recording
runUIRobustnessSmoke(source, 8); % Empty recording
```

All eight scenarios passed across isolated runs. Repeated GUI launches showed
Java code-cache warnings and intermittent stalls; use fresh MATLAB processes for
the groups above. These smoke checks are not performance benchmarks. NeuroScope2's remaining
metadata/event/metric save paths and failed-session-reload behavior are the next
correctness work, ahead of graphics reuse and the planned visual improvements.

## NeuroScope2 layout research (2026-10-26)

The [layout and feature proposal](cellexplorer-2.0-plan.md#neuroscope2-layout-and-feature-research-2026-10-26)
recommends section/row builders over the existing `uix` containers, with section
heights and scroll extents derived centrally from content. It compares a future
`uifigure`/grid migration, records a local MATLAB compatibility probe, and separates
new plot/workflow opportunities from existing analysis tools. The first proposed
implementation is the General tab's Extracellular/filter section; this research
pass does not change production UI behavior.

## Adding NeuroScope2 trace controls (2026-10-26)

The General tab's **Extracellular traces** section is now built in
[`buildTraceSection`](../+ce/+ui/+neuroscope/buildTraceSection.m). Add fields there;
the section and General tab scrolling extent follow the rows automatically. The
existing `UI.panel.general` control names and callbacks are retained.

For example, this adds a contributor's optional field without coordinates or
changes to the parent panel's dimensions:

```matlab
controls.example = section.addField('example', 'Example value', 'edit', ...
    'String', '5', 'Callback', @(source,~) disp(source.String));
```

Use a unique, stable row ID. `addField` creates a label/value pair; `addRow` accepts
two standard `uicontrol` property lists for checkbox/value or checkbox/checkbox
pairs. Controls return as ordinary MATLAB handles. A new scientific setting still
needs appropriate validation, state handling and a real callback; the example
only demonstrates layout extension.

```matlab
section.setRowVisible('example', false); % Retains the control and typed value
section.setRowVisible('example', true);
section.removeRow('example');            % Deletes that optional row's controls
section.setCollapsed(true);              % Also available from the section header
section.setCollapsed(false);
section.setFontSize(12);                 % Re-measures rows and title
```

`ce.ui.layout.RowSection` uses the existing classic controls and `uix` containers.
Rows switch to label-above-field when they cannot fit side by side; text labels
wrap at word boundaries. Use concise checkbox labels and tooltips for details.
`bindSection` tracks preferred height, and `fitScrollingStack` derives the scroll
minimum from fixed/flexible section sizes, spacing and padding. Parent updates
are coalesced with a short one-shot timer to avoid re-entering a parent resize
while it is positioning children. The binding cleans up its timer/listeners when
the section is destroyed; its `flush()` method settles pending layout before an
explicit geometry check or capture. Layout changes never invoke analysis callbacks.

All ordinary sidebar controls now use measured sections. Collapse state is saved
through the sidebar registry described below. Existing built-in controls must
remain available to their legacy callbacks; hide rows rather than deleting
required controls.

The component suite includes `testRowLayout`. Live synthetic verification is
available with `runUIRobustnessSmoke(source,9,captureFile)` (the capture path is
optional). It checks adding/hiding/removing a field, collapse/expand, sidebar
resizing, parent geometry, unchanged recording/settings during layout changes,
and the existing filter/LFP callbacks.

Pilot verification: 296 component tests passed; 210 files passed parse checks.
The live synthetic layout/filter/LFP smoke passed, and the
[settled layout preview](benchmarks/neuroscope-row-layout-2026-10-26/neuroscope.png)
was visually inspected on MATLAB R2024b Update 9/macOS. Windows and HiDPI-specific
review remain pending.

## NeuroScope2 navigation, event and spectral rows (2026-10-26)

Navigation, Event controls and Spectrogram have builders beside
`buildTraceSection` in `+ce/+ui/+neuroscope`. Events and Spectrogram use
`RowSection` and `bindSection` to determine the required height. Navigation
retains the original compact arrangement and 65-pixel height, following user
feedback: playback/back on the left, stacked amplitude arrows in the center,
and forward/end playback on the right. All four sidebar
tabs derive their scrolling minima from their child sections. Remaining legacy
sections still declare their individual heights.

For a full-width control or a row of equally sized buttons:

```matlab
controls.show = section.addControl('show', 'checkbox', ...
    'String', 'Show overlay', 'Callback', callbacks.showOverlay);
buttons = section.addButtons('browse', {
    {'String', 'Previous', 'Callback', callbacks.previous}, ...
    {'String', 'Next', 'Callback', callbacks.next}});
```

Button groups stack vertically when their labels no longer fit. Handles, keyboard
callbacks and typed values survive resizing. Keep scientific computation and
state changes in callbacks; section builders only create controls. The new event
buttons call the existing event-editing and saving routines.

Live smoke scenario 10 exercises time/amplitude navigation, event loading,
selection/next/previous/flagging, and spectrogram enable/edit/render/disable. It
also checks collapse/reflow without changing data or analysis settings. All
recordings/events and writes are temporary; the tutorial metadata is only read.
`runUIRobustnessSmoke(source,10,captureFile)` writes `-general`, `-events` and
`-spectrogram` captures beside the supplied capture filename.

Verification for this increment: 299 component tests passed; 213 files passed
parse checks. Live scenario 10 passed and all three captures were visually
inspected on MATLAB R2024b Update 9/macOS. See the
[implementation record and previews](cellexplorer-2.0-plan.md#neuroscope2-measured-sections-expanded-2026-10-26).

## NeuroScope2 Analysis sections (2026-10-26)

All five Analysis sections now use measured rows: Spectrogram, CSD, RMS noise,
instantaneous metrics and audio. Their builders live in `+ce/+ui/+neuroscope`;
`UI.analysisSections` determines their order and each section has a height binding.
Adding a field inside a builder requires no parent-height changes. Navigation
keeps the original compact arrangement requested by the user.

Use `section.addControls(id, propertyLists)` for an equal-width group of ordinary
controls, such as the Power/Phase/Signal checkboxes. Each property list includes
its `Style`. Groups stack vertically when they no longer fit; `addButtons` remains
the convenience API for pushbuttons. Returned handles are retained across
collapse, resize and font changes.

Live smoke scenario 11 uses synthetic recordings to verify CSD surfaces, custom
RMS filtering/inset rendering, instantaneous plots, audio gain/channel edits with
playback off, and disabling the overlays again. It also checks section geometry,
optional fields and unchanged data/settings through collapse and resize.
`runUIRobustnessSmoke(source,11,captureFile)` writes `-csd` and `-analysis` previews.
Audio hardware playback and Windows/HiDPI rendering remain manual checks.

Verification: 300 component tests and 217 parse checks passed; live scenario 11
passed and both previews were visually inspected. See the
[Analysis migration record](cellexplorer-2.0-plan.md#neuroscope2-analysis-tab-migration-2026-10-26).

## NeuroScope2 spike sidebar controls (2026-10-26)

Spikes, Cell metrics, Cell selection, Population dynamics and Other spike sorting
formats now have builders in `+ce/+ui/+neuroscope`. They use the same measured row
API as Analysis. `UI.spikeSections` holds the measured sections and their bindings
update the sidebar extent; the cell-type list and cell table retain flexible
allocations. Their existing callbacks, enabled states and control handles remain
available to the viewer. Navigation retains its original arrangement.

Population controls still expose handles through `UI.panel.spikes`, even though
their builder owns a separate section. Cell selection buttons preserve their
`All`, `None` and `Metrics` strings because the callback dispatches on those names.
Keep these contracts when extending the builders.

Opt-in live smoke scenario 12 uses temporary synthetic recording/spike/metric
files. It exercises raster loading and placement, metric grouping/sorting,
reverse ordering, numeric text filtering, cell-type filtering, All/None selection,
population-rate settings and disabling the displays. Its captures use `-spikes`
and `-population` suffixes. Vendor-format import dialogs and waveform/PCA/matrix
plots are not part of this scenario; their callback wiring is checked separately
by the component suite.

Verification: 301 component tests and 222 parse checks passed; live scenario 12
passed and its captures were visually inspected. See the
[spike sidebar migration record](cellexplorer-2.0-plan.md#neuroscope2-spike-sidebar-migration-2026-10-26).

## NeuroScope2 states, behavior and status strip (2026-10-26)

States and Behavior now use `buildStatesSection` and `buildBehaviorSection` with
measured rows. Their existing data selectors, visibility toggles, navigation,
trial controls and keyboard callbacks retain their handles. Other-tab scrolling
also incorporates their measured sizes when a session is loaded or refreshed.

`ce.ui.neuroscope.StatusStrip` owns the lower time/window/scaling controls,
processing text and recording slider. It packs label/edit pairs together and
wraps groups onto additional rows as the plot area narrows. The slider fills the
remaining space on its row. Dynamic time/scaling labels are remeasured; the full
processing message is also available as a tooltip. Layout changes do not invoke
navigation or scientific callbacks, and controls retain typed values.

`bindSection(section, stack)` now supports a measured section without a scroller;
the optional third argument continues to update scrolling containers. Both paths
use the same deferred parent update and destruction checks.

Live smoke scenario 13 uses temporary states, behavior, trial and recording files
to exercise their callbacks plus time, window, scale and slider controls. It
captures the full-size and resized viewer with `-wide` and `-narrow` suffixes.

Verification: 303 component tests and 225 parse checks passed. Scenario 13 passed;
wide and narrow previews were visually inspected on MATLAB R2024b Update 9/macOS.
See the [implementation record](cellexplorer-2.0-plan.md#neuroscope2-states-behavior-and-responsive-status-strip-2026-10-26).

## NeuroScope2 General actions and time-series controls (2026-10-26)

Channel selection, channel-tag actions, session notes, raw time-series actions
and the full time-series plot button now have builders in `+ce/+ui/+neuroscope`.
All ordinary sidebar control sections use measured rows; Navigation keeps the
original compact arrangement. Tables, lists and axes retain flexible allocations.
The raw time-series table and action controls are separate stack children, so
adding controls no longer changes the table's old 80/20 percentage split.

Use `section.addTextArea(id, minimumLines, ...)` for multiline edits. Its minimum
height follows the section font size; longer content scrolls within the control.
Notes keep their existing callback and multiline behavior. Collapse/reflow retains
typed text. `UI.generalActionBindings` owns the new General bindings; Other-tab
scrolling includes the measured full-time-series action section.

Opt-in live scenario 14 exercises group/channel All/None, tag add/remove with
scripted dialog answers, multiline notes, both real metadata editors with Cancel,
raw analog display, time-series loading and the separate full-trace figure. All
data and writes are temporary. It also tests the repaired `E`/`T` shortcuts:
these toggle the current event/time-series row through its ordinary table callback
and do nothing if there are no datasets. Captures use `-general` and `-timeseries`.

Verification: 304 component tests and 230 parse checks passed. Live scenario 14
passed and its captures were visually inspected. See the
[migration record and previews](cellexplorer-2.0-plan.md#neuroscope2-general-actions-and-time-series-migration-2026-10-26).


## Event browser height and macOS Retina rendering (2026-10-26)

The Other-tab event browser keeps a 180-pixel minimum allocation and grows with
its detected event-file count (`max(180, count*18+50)`). The initial and refresh
layouts share that minimum. Counting events must not depend on session time-series
metadata; the old condition accidentally checked `timeSeries` rather than `events`.
Opt-in smoke scenario 15 checks nine event files without time-series metadata,
narrow sidebar widths, and an empty list after metadata refresh. Scenario 14
also checks the minimum with one event file. Section bindings now resize the
scroll extent before updating child allocations, avoiding stale child positions
when the stack shrinks. The resize regression checks that the table header stays
inside the viewport. A [Java 11 preview](benchmarks/neuroscope-events-2026-10-26/neuroscope-events-java11.png)
shows the restored event browser on synthetic data.

For blurry classic MATLAB controls on Apple Silicon/macOS 26, first check
`version -java`. MathWorks Support links this symptom to Java 8 and recommends
Java 11 or newer in its
[macOS Tahoe rendering answer](https://www.mathworks.com/matlabcentral/answers/2180229-after-updating-to-macos-tahoe-my-matlab-2024b-text-in-gui-becomes-super-blurry).
The local R2024b Update 9 installation used Corretto 8 even though ARM Corretto 11
was already installed. To select that installed runtime for future MATLAB
sessions, run:

```matlab
jenv("/Library/Java/JavaVirtualMachines/amazon-corretto-11.jdk/Contents/Home")
```

Save work, restart MATLAB, and verify `version -java` reports Java 11. This is a
machine-specific setup instruction, not application startup code; use the actual
installed runtime path on other machines. See the
[jenv documentation](https://www.mathworks.com/help/matlab/ref/jenv.html).
For isolated testing, the MATLAB launcher also accepts a process-local
`MATLAB_JAVA` environment variable. No persistent Java selection was changed by
this repository fix.


## User-sized NeuroScope2 tables (2026-10-26)

Drag the gray dotted strip below a table/list to choose its height. Right-click
that strip and choose **Use automatic height** to restore the data-derived default.
The channel tabs, channel tags, raw time-series table, cell-type list, cell list,
event table and processed time-series table each have independent sizes. Control
sections keep measured heights and their collapse behavior; Navigation is unchanged.

`ce.ui.layout.ResizablePanel` owns the content panel and resize strip, exposes a
`PreferredHeight`/`HeightChanged` contract for `bindSection`, and keeps graphics
handles intact. Figure mouse listeners exist only during a drag and do not replace
viewer mouse callbacks. Values are bounded to 80–2000 logical pixels. The preference
callback runs on release, not on every mouse motion; layout events do not reload
recordings or run scientific callbacks. Data refresh updates automatic defaults
without overriding a user's chosen height.

Personal sizes are saved under `fullfile(prefdir,'CellExplorer','NeuroScope2-layout.mat')`,
independently of session metadata and the Save metadata setting. Writes merge the
changed key with the latest file contents and use `ce.io.writeMat` for staged
replacement. This does not lock concurrent writers; simultaneous drags in separate
viewers can still race. Invalid heights are ignored, and unsupported/corrupt files
produce a warning rather than being silently overwritten. A failed save leaves
the current viewer height usable.

An optional `layoutPreferencesFile` name/value argument redirects storage; relative
paths resolve before the viewer changes directory. Tests always supply a temporary
file. `tests/testResizablePanels.m` covers drag callbacks, persistence/reset,
limits, preserved control values, preference validation and deletion during a drag.
Opt-in smoke scenario 16 checks the real viewer, metadata refresh and reopening;
run it as `[16 16]` to exercise restoration within the same temporary fixture.

Verification: 309 component tests passed, plus live scenarios 14, 15 and a repeated
16 with temporary preferences and an unchanged source-session fingerprint. The
[resized table preview](benchmarks/neuroscope-table-resize-2026-10-26/neuroscope-resized-events.png)
was inspected. Synthetic drags temporarily hide the figure to prevent native mouse
events from competing with the simulated coordinates; normal interaction remains
visible. Physical mouse/trackpad gestures and other platforms remain manual checks.


## Saved collapse states and sidebar extensions (2026-10-26)

The blue title/triangle remembers a section's collapsed or expanded state across
viewer launches. Collapse states and table heights share the personal layout file
introduced above; saving either preserves the other. Old v1 table-only files remain
readable. Restore happens before collapse listeners are attached, so opening or
resizing a viewer does not rewrite preferences. Save failures warn while retaining
the visible state and existing file. Simultaneous writers remain unlocked.

`ce.ui.neuroscope.SidebarRegistry` registers built-in and contributed sections by
stable ID, owns their layout bindings/listeners, restores collapse states, and
cleans up on section/figure destruction. Session refresh now updates table defaults
and flushes the registry instead of replacing fixed-length sidebar height vectors.
Existing construction arrays remain for the original built-in order; extensions
append afterward and require no changes to those arrays.

To add a section, put a builder on your MATLAB path and pass its registration:

```matlab
extension=struct('id','lab_notes','tab','other','build',@labNotesSection);
NeuroScope2('basepath',basepath,'sidebarExtensions',{extension});
```

In `labNotesSection.m`:

```matlab
function section=labNotesSection(parent,context)
section=ce.ui.layout.RowSection(parent,'Lab notes',context.fontSize);
section.addTextArea('notes',3,'String','');
section.addControl('inspect','pushbutton','String','Show session name', ...
    'Callback',@inspect);
    function inspect(~,~)
        session=context.getSession();
        disp(session.general.name);
    end
end
```

Tabs are `general`, `spikes`, `other`, and `analysis`. IDs must be unique MATLAB
identifiers and remain stable across launches to restore collapse state. Use a
lab-specific prefix to avoid built-in IDs. The builder receives the destination
stack and returns exactly one new `RowSection` or `ResizablePanel` in that stack.
It runs after initial session/trace loading. `context.getSession()` and
`context.getTime()` return the current metadata and viewing time, including after
session changes; they do not expose mutable viewer internals. The example's notes
are temporary control contents, not saved session notes. Scientific actions and
any additional persistence remain the extension author's responsibility.

Duplicate IDs and unknown tabs are rejected before construction. If a builder
throws or returns an invalid section, newly added direct children are removed and
NeuroScope2 warns and continues. Builders should keep side effects within their
section and release any resources they own when it is destroyed; the registry
cannot undo arbitrary external side effects. Built-in sections retain their legacy
control handles and callbacks. Navigation and the status strip are unchanged.

`testSidebarRegistry` covers preference compatibility/merging, restoration without
writes, failed saves, extension sizing, duplicate/failure cleanup and figure
teardown. Live smoke scenario `[17 17]` supplies a real extension, modifies a draft,
refreshes metadata, and reopens with saved collapse states and table height. All
preference and recording writes in these tests are temporary.

Verification: 313 component tests passed, scenario 14 passed, and scenarios 16 and
17 each passed twice with source-session fingerprints unchanged. The
[saved-collapse preview](benchmarks/neuroscope-sidebar-registry-2026-10-26/neuroscope-saved-collapse.png)
was inspected. These checks cover callbacks on MATLAB R2024b/Java 11/macOS;
physical mouse gestures and other platforms remain manual checks.


## Recording overview and session bookmarks (updated 2026-10-27)

The existing General-tab epoch strip now highlights the visible time window in
orange, labels recording time in seconds, and shows session bookmarks as purple
triangles. Click a triangle to select that bookmark and navigate to its position.
Existing epoch-strip navigation and active-event markers remain supported. Window
and cursor graphics are reused during navigation; this overview does not scan the
raw recording or compute a new signal summary.

The Bookmarks section directly below the strip supports **Add here**, **Rename**,
**Remove**, **Go to**, **Previous**, **Next**, and **Reload bookmarks**. Enter a
nonempty unique name (up to 120 characters) to save the current window start.
Previous/Next select the closest earlier/later bookmark without wrapping. Positions
are in seconds; navigation near the recording end clamps the window start so the
window fits. When that window corresponds to the selected bookmark, Previous/Next
use its saved position, allowing navigation between bookmarks that share a clamped
window at the recording end. After moving elsewhere, they use the viewing time.
Markers are limited to the current recording duration; saved positions
beyond that duration remain listed as outside the recording and cannot be selected
for navigation. Typing a name uses normal edit behavior, not viewer shortcuts.

Bookmarks are stored in `session.bookmarks` inside `<basename>.session.mat`:

```matlab
session.bookmarks = struct('name', {'Theta example', 'Spiking burst'}, ...
                          'time', {12.5, 48.2}); % seconds from recording start
```

Add, rename and remove save immediately, independently of the save-metadata-on-exit
setting. The session struct is the authoritative metadata source; moving or sharing
its MAT file also carries the bookmarks. An empty `struct('name',{},'time',{})`
records an intentionally cleared list. Names are unique without regard to case.

Existing personal files under `NeuroScope2-bookmarks` beside the layout-preferences
file are offered through **Import personal bookmarks** when the session has no
bookmark field. Import is explicit, writes the session field, and leaves the old
file intact. Opening a recording does not migrate or write bookmarks. Once the
session field exists, even if empty, the personal file is no longer used. The
`layoutPreferencesFile` override still controls where legacy files are looked up.

`ce.curation.SessionBookmarkStore` rereads the latest session before each edit and
updates only its bookmark field, preserving unrelated metadata and companion MAT
variables. It refuses an edit if another writer changed the bookmarks. A staged
write is verified before replacement, with exact prior bytes archived under
`revisions_session/`. Failed writes retain the saved file and local entries.
Errors appear in the status tooltip and MATLAB warning. **Reload bookmarks** loads
the saved list while retaining unrelated in-memory metadata and the typed name.

NeuroScope2's explicit and closing metadata saves now also check the loaded file
revision. A stale full-session save warns and leaves the external file intact;
reload the recording before retrying, preserving any unsaved metadata separately.
Bookmark-only edits can still merge over unrelated external metadata changes.
These are optimistic checks, not a cross-process filesystem lock; a simultaneous
write can still race between the final check and replacement.

The session metadata GUI also has a **Bookmarks** section (or open with
`gui_session(session, [], 'bookmarks')`). Edit names/times directly in the table,
use **Add bookmark**, or check rows and use **Remove checked**. **Apply & Close**
returns the edited session without saving; **Save** persists through the existing
revision checks; **Cancel** discards the editor draft while retaining any file
already saved. Invalid names, duplicates and negative/nonfinite times block
Apply/Save and keep the table available for correction. NeuroScope2 refreshes its
bookmark list after either Apply or Save from the metadata editor.

`testSessionBookmarks` covers session persistence, relocation, legacy import,
unrelated-field and companion-variable preservation, exact backups, conflicts,
deleted files, invalid input and failed writes. Smoke scenario **26** checks explicit
import, metadata drafts, manual saves and closing a viewer after external edits.

`testBookmarks` checks round trips, session identity, validation, stale-writer and
write-failure preservation, overview bounds and reused graphic handles. Live smoke
scenario `[18 18]` checks editing, navigation, marker selection, metadata refresh,
and restoration across two viewer launches. The cached multiresolution activity
summary and dedicated event/state lanes remain follow-up work.

Verification: 317 component tests passed, existing live scenarios 13/14 passed,
and scenario 18 passed twice with source-session fingerprints unchanged. The
[overview/bookmark preview](benchmarks/neuroscope-bookmarks-2026-10-26/neuroscope-overview-bookmarks.png)
was inspected. Tests exercise callbacks and marker navigation methods; physical
mouse gestures, other platforms and large-recording benchmarks remain separate.


## NeuroScope2 stabilization checks (2026-10-26)

Table resize grips ignore pointer jitter below three pixels, retaining automatic
height until a drag starts. Removing the last section through the registry clears
its scroll extent. Overview window and cursor graphics recover independently if
either is deleted. Bookmark entry schemas are checked before editing; unsupported
fields do not trigger a rewrite of the file.

Live smoke scenario `19` checks navigation between bookmarks near the recording
end, preserving a selected name when two bookmarks share a timestamp, and a stale
UI writer. A rejected rename keeps both the external file and the typed draft;
reload followed by retry saves the draft against the current file revision.
Run scenario 19 separately so it starts with a fresh temporary bookmark store:

```matlab
runUIRobustnessSmoke(source,19);
```

The focused regressions are in `testResizablePanels`, `testSidebarRegistry` and
`testBookmarks`. These checks use temporary files and callback-driven GUI actions.

Verification: 322 component tests passed; live scenarios 16, 17 and 19 passed,
and scenario 18 passed twice. Tutorial source-session fingerprints were unchanged.
Code Analyzer checked 37 modified/new MATLAB files with no parse errors. Physical
gestures, other platforms and large-recording performance remain manual/separate
checks; this checkpoint does not claim a full scientific pipeline validation.


## Event and state overview lanes (2026-10-27)

The General-tab recording overview now includes annotation lanes below the epoch
strip. Enable an event dataset or **Show states** in the Other tab to populate
them. Each visible event dataset gets an `Events:` row; nonempty manual additions
and flags get separate `Added:` and `Flags:` rows. State categories get individual
`State:` rows, leaving gaps empty and matching the trace view's selected colormap.
Hiding a dataset removes its lanes. Metadata
refresh clears them along with the viewer's existing visibility reset.

Click a bar to navigate to its event time (or interval onset when no valid event
time is available); state bars navigate to their onset. The visible-window outline
spans all rows. Panel height follows the row count through the measured layout
binding, without altering the compact Navigation controls or table heights.

The overview uses already-loaded annotations and does not scan raw recording
bytes. Nonfinite/reversed rows and wholly out-of-range intervals are omitted from
this display; crossing intervals are clipped without modifying the source data.
State durations require explicit interval pairs (`ints`, or top-level category
fields); no durations are inferred from `idx` timestamps alone.

Sparse intervals keep their boundaries, with a visible stroke for timestamp-only
events. Above 1,024 intervals per lane, the display uses 1,024 occupied time bins;
`~` marks these rows. This bounds geometry to at most 4,096 vertices per lane.
Gaps smaller than a bin may disappear in a dense overview. Navigation still uses
original times. Geometry is prepared on annotation/duration changes and reused
while panning; the scientific trace/event data is unchanged.

`testOverviewLanes` covers annotation extraction, edited events, invalid rows,
clipping, state gaps, dense geometry, exact navigation and graphic recovery/reuse.
Live smoke scenario `20` covers event/state selection, navigation, flag/unflag,
wide/narrow layout, hiding datasets and metadata refresh with temporary data.
The cached raw-signal summary and richer hover details remain follow-up work.

Visual review also caught stale neighboring-section geometry after narrowing the
sidebar. The layout binding now verifies geometry on a deferred pass and reapplies
the existing layout order when necessary, preserving wrapped bookmark controls.

Verification: **329 component tests passed**. Live scenarios 14, 16, 17 and 20
passed; scenario 18 passed twice. Source-session fingerprints remained unchanged.
Code Analyzer checked eight modified/new MATLAB files with no parse errors.
The [wide](benchmarks/neuroscope-overview-lanes-2026-10-27/neuroscope-overview-lanes-330.png)
and [narrow](benchmarks/neuroscope-overview-lanes-2026-10-27/neuroscope-overview-lanes-240.png)
previews were inspected on MATLAB R2024b/Java 11/macOS. Physical gestures, other
platforms, large-recording throughput and full scientific validation remain separate.


## Cached recording signal/activity summary (2026-10-27)

In **General → Signal / activity summary**, choose **LFP** or **Raw**, then press
**Build / rebuild**. LFP is selected initially when its file exists. Building scans
the selected signal once in bounded chunks, with progress and **Cancel**. A matching
completed cache loads automatically when the recording is opened or metadata is
refreshed. **Show summary** hides/shows the rows without recomputing them. Click a
summary curve to navigate to that time.

The blue signal curve shows RMS across all channels and samples in each bin; the
gray curve shows maximum absolute amplitude. These are unfiltered values scaled by
the session's least-significant bit, including DC offsets. The row label gives its
full-scale amplitude in microvolts. Zero-valued bins remain zero; wholly nonfinite
bins appear as gaps, with excluded-value counts in the status tooltip. These are
visual summaries, not artifact/dropout classifications or replacements for metrics.

Loading spikes through **Spikes → Show spikes** adds total spikes/second across all
loaded units. Its row label gives the full-scale rate. This summary is retained in
memory and is independent of cell/channel display filters; toggling the raster does
not change its population. Spike data is not loaded automatically just to make the
overview. Signal summaries are persisted; spike summaries are recomputed when the
loaded spike data needs a new summary.

`RecordingSummaryBuilder` owns its binary reader and processes at most 1,048,576
scalar values per step (or one frame for an exceptionally large channel count).
`SummaryJob` schedules those steps on a MATLAB timer, yielding between chunks.
This is cooperative work on MATLAB's thread, not a background worker; an individual
slow disk read can still delay the UI. Closing the viewer, changing sources or
refreshing metadata cancels its job and closes only its owned reader. Cancellation
and failures publish no partial cache. If saving a completed result fails, the
viewer can still display it and reports the save failure.

Signal caches live in `NeuroScope2-summaries` beside the personal layout file, outside
the recording directory. Their identity includes canonical source path, size,
modification time, channel count, precision, sample rate, gain, byte order and schema
version. Source identity is checked during building and again on cache load/save;
the cache payload has a checksum and uses staged replacement. This avoids hashing
the entire recording just to open the viewer. A rewrite that preserves both size
and modification time is not detectable by this identity: use **Build / rebuild**
to force a scan. These caches target completed recordings, not live acquisition.

The builder stores up to 4,096 base bins plus count-weighted coarser levels down to
128 bins. Peak aggregation retains brief extremes. The sidebar selects a level of
at most 512 bins; ordinary navigation reuses graphics and performs no summary scan.
Tests cover exact numerical references, weighted aggregation, nonfinite data,
precision and scaling, read bounds, source changes, cache corruption, cancellation,
reader ownership and combined summary/annotation graphics. Live scenario `21`
exercises both sources, real timer completion, cancellation, cached metadata refresh,
spike loading, display toggles, navigation and wide/narrow layouts.

Validation: **338 component tests passed**. The nine summary tests and live scenario
21 passed again after the final cache and timer changes. Existing live scenarios
14 and 20 passed; scenario 18 passed twice. Code Analyzer checked 11 changed/new
MATLAB files with no parse errors. The [wide preview](benchmarks/neuroscope-signal-summary-2026-10-27/neuroscope-signal-summary-330.png)
and [narrow preview](benchmarks/neuroscope-signal-summary-2026-10-27/neuroscope-signal-summary-240.png)
were inspected on MATLAB R2024b/Java 11/macOS.

The read-only tutorial benchmark used its 3,888,011,520-byte LFP file: 128 channels,
1,250 Hz, 12,150.036 seconds. Direct computation took **7.83 s**, timer-scheduled
computation **16.53 s**, and median cache loading **16.75 ms** over five reads.
The cache was 140,461 bytes. Each read contained at most 1,048,576 scalar values;
median and maximum direct step times were 4.04 and 16.82 ms. The scheduler batches
steps for roughly 25 ms before yielding, rather than paying a timer delay per read.
The first bin matched an independent direct calculation. Source size/mtime and the
session-file fingerprint remained unchanged. [Benchmark data](benchmarks/neuroscope-signal-summary-2026-10-27/benchmark.json)
records the measurements. These are local repeated-read timings; the scheduled
benchmark uses the actual job/timer with a hidden owner figure, without full-viewer
rendering. Physical gestures, other platforms and full scientific pipeline
validation remain separate checks.

## Current-window channel quality

In NeuroScope2, open **Analysis > Channel quality > Inspect current window**.
The separate resizable window contains a channel table and a probe map. Choose
ascending/descending sorting by channel, RMS, peak-to-peak range or missing
percentage; independently choose the map measurement. Clicking a table row or
probe site highlights that physical channel in orange in the recording view.
Hidden channels remain hidden and the status explains how to enable them. The
Visible column is informational. The selection follows navigation until the
quality window closes or session metadata is refreshed.

Measurements use all channels in the already-loaded window, scaled to microvolts,
before NeuroScope2's DC removal, filters, median subtraction and display scaling.
RMS includes DC. NaN and Inf count as missing and are excluded from RMS and range.
“Constant” means at least two finite values with exactly zero range; one or no
finite sample gets a separate label. These are window measurements, not automatic
bad-channel classifications. An LFP source may already have been filtered during
its creation. Channels and coordinate entries use 1-based physical file indices.
Missing/invalid coordinates are omitted from the map, with placed/total counts;
the table still contains every channel. Gray sites have no finite measurement.

`ce.processing.channelQuality` computes statistics with scratch space bounded to
one channel. `ce.ui.neuroscope.ChannelQualityView` owns the UI and reuses graphics.
It computes only while open and only when the loaded source/window interpretation
changes or a forced reload occurs; sort, map and visibility changes reuse the
statistics. No additional recording reads or persistent quality files are created.
The window closes with its NeuroScope2 owner. At narrow widths the map moves below
the table; the minimum window size is 540 by 440 logical pixels.

The opt-in GUI smoke scenario `22` checks table/map selection, numerical references,
navigation, LFP/raw switching, downsampled traces in multiple columns, No traces,
metadata refresh and close/reopen cleanup. `benchmarkChannelQuality(source,output)`
in `tests/integration` checks 1- and 10-second tutorial LFP windows against direct
references and measures computation and cached UI refresh. Its output directory
must be outside the source recording. See the
[wide preview](benchmarks/neuroscope-channel-quality-2026-10-27/preview-channel-quality-1040.png)
and [narrow preview](benchmarks/neuroscope-channel-quality-2026-10-27/preview-channel-quality-640.png).

The map uses independently scaled x/y axes (labeled on the plot) so broad, shallow
probe layouts remain readable. Picking uses screen distance with those scales.
An unchanged source/window, description, coordinate set and channel visibility
skip table/map redraw entirely.

Validation: **344 component tests passed**, with the five quality tests and live
scenario 22 repeated after the final cleanup, scaling and redraw changes. Existing
live scenarios 11 and 21 also passed. Code Analyzer checked 10 modified/new files
for parse errors; the final viewer check reported only alignment/style and legacy
`caxis` recommendations. Wide, narrow and
[tutorial previews](benchmarks/neuroscope-channel-quality-2026-10-27/tutorial-channel-quality.png)
were inspected on MATLAB R2024b Update 9/Java 11/macOS.

For the supplied 128-channel LFP, median calculation time was **2.04 ms** for one
second and **17.52 ms** for ten seconds. Unchanged-window UI refresh took a median
**0.17–0.22 ms**; first/new-window UI refresh, including computation and `drawnow`,
took **391/160 ms** respectively. These timings use already-loaded samples and a
standalone hidden quality window, not end-to-end NeuroScope2 navigation or disk
reads. Direct RMS/range references, source size/mtime checks and the session-file
fingerprint passed. [Benchmark JSON](benchmarks/neuroscope-channel-quality-2026-10-27/benchmark.json)
records the measurements. Physical pointer gestures and other platforms remain
manual verification items.

## CellExplorer population rendering

Ordinary cell navigation now retains the backgrounds of the custom 2-D population
plot (including its density curves), the cell-type separation plot, and the
dimensionality-reduction plot. The selected-cell cross moves in place. Synaptic
connection lines are rebuilt in a separate graphics layer, preserving their
existing drawing order and selected/upstream/downstream behavior. Single-cell
plots continue through their existing renderers.

`ce.ui.PopulationViewCache` retains graphics and display inputs, not scientific
calculations. Its keys compare actual metric values, UID/batch identity, visible
indices, grouping/color data, preferences, annotations and axis settings. Curation,
filter, metric, palette and representation changes rebuild the background.
Session initialization resets the caches. Deleted/replaced axes or background
objects also force a rebuild. Temporary hover/selection graphics are discarded
on navigation and original plot limits are restored, retaining the existing
navigation/zoom behavior.

The custom 3-D and raincloud modes keep their existing rendering path. Reference
and ground-truth comparisons also retain the existing renderer for the first two
panels; the embedding panel can still reuse its population background. Cache
storage is bounded to the current background per panel. This is the first
CellExplorer renderer improvement, not a complete conversion of custom plots.

`tests/integration/benchmarkPopulationNavigation` exercises actual viewer
callbacks at the `uiwait` boundary, including `drawnow`, without timer-polling
latency. It uses temporary copies of tutorial metrics, disables preference writes,
and redirects curation/recovery to the fixture. Optional `viewerFile` selects an
earlier viewer implementation for paired comparisons. The snapshots compare plot
coordinates, colors, marker/line properties, density curves, labels, axis limits,
selected cell and classification state across navigation, log-scale changes,
reclassification, filtering, metric changes and missing-graphics recovery.

Validation: **348 component tests passed**. All 12 rendered snapshots matched the
previous viewer (`8781c01`) for both 151 cells and a repeated-session 1,510-cell
batch. The existing tutorial viewer-load smoke passed tables, selection, filters,
reinitialization, comparisons, reload, replacement and rollback. Four modified/new
MATLAB files passed the parse-error check; `git diff --check` passed. The
[preview](benchmarks/cellexplorer-population-cache-2026-10-27/preview.png) was inspected.

| Fixture | Previous median navigation | Cached median navigation |
| --- | ---: | ---: |
| 151 cells | 348 ms | 215 ms |
| 1,510 cells | 317 ms | 251 ms |

These are medians over five advances, including drawing, on MATLAB R2024b Update 9
with Java 11/macOS. The displayed processing times were 239 to 106 ms and 208 to
133 ms respectively. The smaller fixture ran previous/current; the larger ran
current/previous. Startup is excluded from navigation timings. The batch repeats
the tutorial ten times with distinct temporary save/recovery destinations; it is a
scaling fixture, not independent scientific recordings. Synthetic connection pairs
exercise selected-cell overlays. Source metric-file fingerprints were unchanged.
The [benchmark JSON](benchmarks/cellexplorer-population-cache-2026-10-27/benchmark.json)
contains individual timings and cache counts. These local results do not establish
performance for every custom layout, platform or physical pointer interaction.

## Session editor previews and checks

Open **Preview & checks** in `gui_session`, or use its existing validation menu.
The page is created on first use and reads the current draft whenever opened or
when **Refresh draft** is clicked. It shows acquisition metadata, the exact Save
target, a probe map, an epoch timeline and a clickable issue table. Previewing
preserves typed edits, custom fields and the editor's working metadata. Save,
Apply and Cancel retain their existing behavior; previewing never saves.

The probe map switches between electrode and spike groups. It retains physical
1-based channel IDs when coordinates are missing and omits unknown locations.
Click a site to select its group row, or open coordinates for an unassigned site.
Independent x/y scales are explicitly labeled. Epoch bars retain their original
table row numbers; clicking a bar selects that row. Overlapping intervals appear
orange, gaps remain visible, and a dashed line marks a valid declared duration.
Issue selection opens the relevant editor and focuses the field where available.

`ce.data.sessionPreview` combines existing metadata validation with advisory
checks for file availability, incomplete sample frames, sample-count/duration
disagreement, missing coordinates, epoch ordering, overlap and duration bounds.
File checks use file size only: no recording samples are read. A difference of up
to one sample between duration and sample count is tolerated. Added contextual
warnings do not block saving. Invalid numeric draft text produces a field-specific
error and clears the previous preview rather than leaving stale plots visible.

Validation: **352 component tests passed**. Live smoke scenarios **23, 1, 2 and 3**
passed preview navigation, unsaved/custom-field preservation and existing
Save/Apply/Cancel/concurrent-edit behavior. After final refinements, the 11 preview
and metadata-editor tests and scenario 23 passed again. Six MATLAB files passed
the parse-error check. The [default-size preview](benchmarks/session-preview-2026-10-27/preview-session-preview-780.png),
[wide preview](benchmarks/session-preview-2026-10-27/preview-session-preview-980.png)
and [tutorial preview](benchmarks/session-preview-2026-10-27/tutorial-preview.png)
were visually inspected.

`tests/integration/benchmarkSessionPreview(source,destination)` exercises the
model and standalone view without writing to the source session. On the supplied
128-channel tutorial, all 128 coordinates and three epochs were displayed. The
median of five model evaluations was **14.7 ms**; initial hidden-window rendering
including `drawnow` took **392 ms**. This excludes editor startup and sample reads.
The raw file contains **243,000,720** frames; metadata declares **243,001,000**.
Direct validation also identifies `general.duration` stored as the text `'12150'`;
the editor's existing draft readback converts that text to a number. The standalone
benchmark deliberately validates the stored value, so its one error does not mean
the editor cannot parse the field. No source values were corrected automatically.
Metadata fingerprints and raw-file size/mtime remained unchanged. See the
[benchmark JSON](benchmarks/session-preview-2026-10-27/benchmark.json).

These measurements use MATLAB R2024b Update 9/Java 11/macOS. Physical gestures,
other platforms and full scientific pipeline validation remain separate checks.
Import/template diffs and richer inline editing remain follow-up work. Region
and bad-channel overlays are described below.

### Region and channel-tag overlays

The preview selector now includes each brain region and channel tag alongside
electrode/spike groups. Selecting an annotation highlights its channels in blue;
other placed sites remain gray. Membership is the union of explicit `channels`
and channels in referenced `electrodeGroups`. Regions can overlap without one
assignment hiding another: each remains independently selectable. Counts include
assigned channels without coordinates; the plot heading reports placed/assigned
counts. Invalid indices stay in the validation report and cannot index the map.

**Bad: red rings** overlays `channelTags.Bad` on every coloring mode, including
group-derived assignments. It reflects stored draft tags, not an automatic quality
classification. Its tooltip reports how many tagged channels lack coordinates.
Clicking a ring selects the Bad row in the Tags editor. Clicking a highlighted
region/tag site selects its corresponding editor row; other sites open channel
coordinates. Refresh preserves the selected annotation by name/path, even if
other entries are added or reordered. Removing that annotation falls back to
electrode groups. The Bad overlay toggle survives ordinary refresh.

See the [default-size overlay preview](benchmarks/session-preview-2026-10-27/overlay-780.png)
and [enlarged preview](benchmarks/session-preview-2026-10-27/overlay-980.png).
Import/template change review remains the next editor slice.

Validation: **355 component tests passed**, including annotation union, overlap,
missing-coordinate, malformed-index and refresh-identity cases. Live scenarios
**23, 1, 2 and 3** passed, including map-to-region/tag navigation, overlay toggling,
unsaved/custom-field preservation and existing Save/Apply/Cancel behavior. The
two captured layouts were visually inspected. Five modified MATLAB files passed
the parse check and `git diff --check` passed. Tests used temporary fixtures and
the tutorial metadata fingerprint remained unchanged. These checks used MATLAB
R2024b Update 9/Java 11/macOS; physical pointer gestures, other platforms and full
scientific pipeline validation remain separate.

## UI bug review and staged session imports

The [27 October UI bug review](ui-bug-review-2026-10-27.md) records confirmed fixes,
remaining issues by priority, test coverage and limitations across CellExplorer,
NeuroScope2 and the session editor. The next priority is NeuroScope2 persistence
and transactional session switching; these remain open despite the completed
layout and preview work.

Session metadata imports now show a **Review session changes** dialog for the
covered routes: MAT/script templates, XML electrode layout, sorter metadata,
Open Ephys and Intan metadata, channel coordinates and epoch-file durations.
The comparison uses current unsaved controls. **Apply to draft** updates the
editor; Save remains explicit. Cancel/window close leaves the draft untouched.
Validation/import errors restore working metadata, controls and directory.
MAT templates recursively overlay supplied fields while preserving omitted
custom fields and protected recording identity/provenance. Explicit empty values
can clear fields. Arrays and cells supplied by a template replace those values.
The review compares every value but summarizes large arrays in its display.
See the [review screenshot](benchmarks/session-preview-2026-10-27/import-review.png).

The viewers share literal text/index/metric filtering with invalid-expression
rollback. Contiguous OR terms are combined before AND, retaining the existing
grouping convention. Navigation indices and selected numeric settings now reject
fractional indices, invalid numbers and partial multi-field edits. Epoch-file
durations use declared sample precision and require complete nonempty frames.
The review document lists remaining import paths and analysis controls that have
not yet adopted these contracts.

## Live channel activity inset

In NeuroScope2, open **Analysis → Channel quality → Live channel-map inset**.
The upper-right overlay measures the loaded time window across every physical
file channel. It uses an 80%-opaque black background over the traces, with only the
plot, colorbar, metric title and selected-channel message. The source/timing text,
coordinate ticks/labels, placement counts and calculation notes are omitted from
the overlay; details remain in the sidebar tooltip. The original RMS inset and
the channel-quality window use the same orange selection ring and concise channel
message. The RMS selection message includes its current plotted value in µV
(for example, `Ch 2: 123.4 µV | highlighted`), using the active RMS filter mode.
RMS selection survives navigation. The default is **Spike crossings (Hz)**;
the selector also offers
theta power (4–12 Hz), spike-band RMS (300–3000 Hz), unfiltered RMS, peak-to-peak
and missing-sample percentage. Only the selected measure is computed. Window,
source, sample rate, gain, threshold and metric changes invalidate the cache;
selection and layout changes reuse its values. No recording-wide scan is needed.

The activity map uses the brighter middle 15–85% of MATLAB's `turbo` palette
(blue–cyan–green–yellow–orange–red) and slightly larger points with a thin light
outline. Trimming the dark ends keeps sites visible over dense traces. Color
limits remain linear and the scale-lock behavior is unchanged.
The RMS inset retains its group colors and 60%-opaque background.

Click a probe site to highlight the corresponding trace. The inset, channel
quality window and original RMS inset share physical 1-based channel selection.
Click the selected dot again in the activity map, RMS inset or channel-quality
map to clear the shared selection, trace highlight and selected-channel messages.
The theta/spectrogram handoff buttons then disable. Ordinary redraws and table
row selection still select/retain the channel; they do not toggle it off.
Hidden channels remain hidden, with their status shown in the map. **Use for
theta** configures the existing instantaneous view for that channel and 4–12 Hz;
**Use for spectrogram** selects it in the spectrogram controls. **Lock color
scale** holds the current finite range across windows, resetting when the metric
changes or the lock is released. The two inset types are mutually exclusive.

**Analysis → Channel quality → Palette** offers Turbo (bright), Blue-yellow
(bright), Parula, Hot (bright) and Grayscale (bright). Turbo remains the default.
Palette changes update only the map/colorbar: no data reload, activity computation
or trace redraw is triggered, and selection plus locked color limits are retained.
The choice stays in effect across navigation, metric changes and map hide/show
during the current viewer session. RMS group colors are independent of this control.
See the [palette control in the viewer](benchmarks/channel-activity-2026-10-27/palette-controls.png).

The inset now inherits **General → Detect spikes (µV)** and the existing
**Detect both polarities** setting, including edits made while trace detection is
unchecked. Negative thresholds detect negative entries, positive thresholds detect
positive entries, and both-polarity mode combines them. There is no separate map
threshold. Detection uses third-order, zero-phase 300–3000 Hz Butterworth filtering,
a 1 ms dead time, and exclusion of 10 ms at each window edge. Rate is
count divided by the remaining duration. These are detected activity crossings,
not sorted spikes or unit firing rates; noise and artifacts can contribute.
Raw sample rate must exceed 6000 Hz and the window must exceed 20 ms. LFP data
with an unsuitable sample rate show unavailable values rather than zero activity.

Theta power and spike-band RMS use a mean-removed, periodic-Hann, one-sided
periodogram integrated over their respective frequency bins. At least three
cycles of the lowest band frequency are required (0.75 s for theta). Channels
with NaN/Inf samples are unavailable for detection/spectral measures; amplitude
quality statistics retain their finite-sample policy. Gray sites mean unavailable
values. Channels with missing coordinates are excluded without reindexing; if
all coordinates are absent, the map uses a channel-number strip. Its layout and
measurement details are available in the selected-channel sidebar tooltip.
Independent x/y scales keep broad, shallow probes readable.

The existing instantaneous filter now uses second-order sections to avoid the
nearly singular direct-form theta filter at raw sampling rates. Filter order and
cutoffs are unchanged, but MATLAB's per-section endpoint initialization changes
finite-window edge transients. The inset's Hann power estimate and the
instantaneous view's Hilbert amplitude are distinct measurements. The original
unfiltered RMS inset also now uses already-calibrated µV data directly, fixing
its previous dependence on trace display scaling.

The opt-in `tests/integration/benchmarkChannelActivity.m` accepts an explicit
metadata file (including a frozen copy), raw file and output directory. It reads
1 s and 10 s windows, times all six measurements and cached inset refreshes, and
checks metadata fingerprints and raw size/mtime. Timings exclude disk IO and the
main trace redraw. GUI scenario 25 covers activity changes on navigation, physical
channel selection, scale locking, resize, theta/spectrogram handoff, LFP
unavailability, legacy RMS units/picking and owner cleanup.

For the initial inset revision on the 128-channel, 20 kHz tutorial recording,
median measurement times over five
runs were **118 ms spike crossings / 30 ms theta power** for 1 s windows and
**654 ms / 148 ms** for 10 s windows. Cached inset refreshes took 25–79 ms across
the six modes; these include graphics updates but exclude the main trace redraw.
See the [benchmark JSON](benchmarks/channel-activity-2026-10-27/benchmark.json),
[simplified spiking inset](benchmarks/channel-activity-2026-10-27/compact-activity-spikes.png),
[theta inset at 900×650](benchmarks/channel-activity-2026-10-27/compact-activity-theta-900.png)
and [selected RMS site](benchmarks/channel-activity-2026-10-27/compact-activity-rms-selected.png).
Captures use synthetic signals; timings use read-only tutorial samples with frozen
metadata. The frozen metadata fingerprint and raw size/mtime were unchanged.

Validation after simplification: **369 component tests**, live GUI scenarios
**11, 22 and 25**, and **7 MATLAB parse checks** passed. The saved activity and RMS
layouts were visually inspected.
Tests used temporary fixtures with MATLAB R2024b Update 9/Java 11/macOS. Physical
pointer gestures, other platforms and the full scientific pipeline were not
validated by this slice.

The regular detector retains its existing 500 Hz high-pass filtering; the map
retains its 300–3000 Hz band and 1 ms dead time. Sharing threshold and polarity
does not make the two detection algorithms identical. Invalid threshold edits
restore the previous value and detection state.

### Shared inset canvas and RMS migration

`ce.ui.neuroscope.InsetView` now owns the transparent background, plot axes,
selection-status area, optional colorbar layout, anchoring, resize listeners and
owner/trace-axis cleanup. Both `ChannelActivityInset` and `RmsInset` use it. The
inset axes live beside the trace axes inside the same native panel so alpha
blending works. Default axes interactions/toolbars are disabled and figure zoom
and pan exclude the inset axes; subclasses handle point picking in screen space.

The RMS curves now use channel-position x coordinates and calibrated µV y
coordinates in their own axes. Changing the main trace limits cannot rescale the
RMS data or move the inset. Group curves and the selection ring update in place
across navigation, retaining physical channel IDs even when their display order
changes. Existing relative width/height preferences, filter modes, group colors,
upper/zero labels and selected-channel value are preserved. Numerical RMS/filter
calculations remain unchanged in the viewer. Empty/unavailable data, disabling
the inset and session refresh hide or clear it; closing the owner deletes its
axes and listeners.

For another inset, derive a view from `InsetView`, create graphics on `Axes`,
update them from supplied values, and call the shared visibility/layout methods.
Keep file IO and scientific processing outside the canvas. A view can set relative
dimensions with `setRelativeSize`; otherwise it uses the activity map's bounded
pixel sizing. `pickChannel` translates a click to the nearest point's physical
ID in `UserData`. Data-specific selection and color limits belong in the view.
This is the shared foundation and first legacy migration; the PCA, amplitude,
spike-count and spike-matrix insets remain separate follow-up conversions.

Validation: **371 component tests**, GUI scenarios **11 and 25**, and **6 MATLAB
parse checks** passed. Native values/custom-filter references, channel reordering,
graphics reuse, trace-limit independence and cleanup were checked. The
[RMS capture](benchmarks/channel-activity-2026-10-27/shared-activity-rms-selected.png)
and [activity-map capture](benchmarks/channel-activity-2026-10-27/shared-activity-theta-900.png)
were visually inspected. Validation used temporary fixtures on MATLAB R2024b
Update 9/Java 11/macOS; physical gestures and other platforms remain separate.


### Inset deselection follow-up (27 October 2026)

Click the orange selection ring or the selected dot again to clear the channel
highlight. The RMS inset, activity inset and channel-quality map now have an
explicit ring callback: HitTest-off rings previously intercepted the hit without
forwarding it to the point underneath. GUI scenario 25 exercises that route and
checks clearing across the linked views. The session GUI's new Bookmarks section
is shown in the [editor preview](benchmarks/session-bookmarks-2026-10-27/bookmarks-editor.png).


### Guarded NeuroScope2 departures and controller ownership (27 October 2026)

NeuroScope2 now checks unsaved session metadata, loaded event drafts and loaded
cell-metric drafts before normal window close or recording switch. Save, Discard
and Cancel apply to those drafts. Failed saves keep the viewer open; a successful
partial save clears only its own dirty state. Closing also reads the notes edit
control before comparing drafts, including text whose edit callback has not fired.
Viewer navigation/settings alone do not trigger the scientific-draft prompt.

Event and metric saves are bound to the file revision loaded for editing. Event
replacement preserves companion MAT variables and archives exact prior bytes in
`revisions_events/`; metric saving uses the existing identity-aware snapshot
writer. Metadata and event/metric conflicts retain the local draft and external
file. These are optimistic revision checks, not cross-process locks or a single
transaction across all files. Unchanged viewer settings may fail to save on a
concurrent metadata conflict without preventing an otherwise clean close.

`NeuroScope2.m` is now the public host loop; `ce.ui.neuroscope.createViewer` owns
one isolated viewer's callbacks/state. A session switch prepares the new viewer,
readers and initial trace plot while hidden. It replaces the old viewer only after
that succeeds. Failure closes the candidate's owned readers/figure, restores the
working directory and retains the previous recording and drafts. The host loop
avoids nested viewer run loops across repeated switches. The controller still
contains substantial legacy code; smaller extractions remain on the roadmap.

Existing resource lookup through the public CellExplorer location and MATLAB path
is preserved. The moved code has no caller-sensitive `mfilename`, `inputname` or
`nargout` use, or root-private dependency. Legacy preference, loader, plotting and
format helpers remain explicit migration follow-ups; this is a controller boundary,
not a claim that all NeuroScope2 internals have been decomposed.

The normal-close/switch safeguards do not provide crash recovery or protect drafts
against forced `delete`/process termination. Persistent NeuroScope2 recovery and
separating personal viewer preferences from scientific metadata remain follow-ups.


Verification for this boundary: **387 component tests** and GUI scenarios **4, 6,
7, 8, 12, 18, 21, 22, 25, 26, 30, 31, 32 and 33** passed across focused runs using
temporary fixtures and frozen tutorial metadata. Candidate readiness is checked
separately from exception handling, so a trace-read error cannot silently replace
the previous recording with an empty view. Initial cleanup failures and interrupted
GUI runs were resolved with focused reruns; no compiled/cross-platform claim is
made. The agreed four-track continuation, including all four remaining inset
migrations, is recorded near the top of `cellexplorer-2.0-plan.md`.

## Remaining spike insets (27 October 2026)

`ce.ui.neuroscope.SpikePcaInset`, `SpikeAmplitudeInset`, `SpikeCountInset` and
`SpikeMatrixInset` now share `InsetView` with RMS and channel activity. Refresh
updates existing graphics; trace redraws and trace-axis limits do not own inset
positioning or delete the inset. The controller hides inactive layers on every
frame and deletes the views on session reinitialization. All types retain the
existing upper-right anchor and size settings; simultaneous inset types can still
overlap, as before.

`ce.processing.spikeWaveformPCA` preserves the legacy coefficient calculation,
with waveform samples as observations and spikes as variables. Sorted and detected
spikes use independent fits and per-source normalization; the inset retains raw
coefficients for inspection. `ce.processing.spikeAmplitudeDistribution` preserves
the peak-to-peak waveform calculation and 20 histogram edges. Units follow the
input source: the viewer labels detection-filter samples in microvolts and scaled
trace samples as display units. These are structural extractions with guards for
short windows, constant data and missing components, not a change to the scientific
PCA definition or amplitude scaling.

Spike-count curves support physical channel selection and repeat-click/ring-click
deselection. Amplitude and PCA remain nonselectable summaries. The matrix retains
internal unit indices in `Image.UserData` and does not reinterpret them as channels
or introduce unit-picking behavior. Its independent color scale represents counts
in the current window, including an explicit empty-window state.

`tests/testSpikeInsets.m` checks numerical references, channel identity, object
reuse, empty/rank-deficient data, colormap isolation and cleanup. Background GUI
scenario 34 covers the actual controls, navigation, toggles, selection, subset
filtering, resize and raw/LFP switching. Native pointer and Retina appearance
checks remain separate and require an explicitly requested visible run.

## Session dialog candidates (27 October 2026)

`ce.data.animalMetadataCandidate(original,schema,values)` builds animal records
without GUI access or side effects. Dialogs supply all schema fields; inline table
edits supply the changed field only. Numeric text uses the literal parser rather
than `str2num`, required text cannot be whitespace-only, and optional empty values
clear fields. Related popup records are resolved by the GUI and copied without
their database `id`; existing custom fields survive.

`ce.data.channelAssignmentCandidate(original,values,nChannels,nGroups)` validates
channel and electrode-group lists for brain regions and channel tags. It accepts
literal lists/ranges and multiline edit text, retains physical-ID order, rejects
invalid or duplicate indices, and preserves unspecified/custom fields. The GUI
commits only the returned record. Cancel and window close require no session-wide
rollback because these dialogs have not changed the parent draft.

Background smoke scenarios 35 and 36 exercise late-field failure, retry, Cancel,
window close, a failed Add, custom-field preservation, optional clears, invalid
table edits and preservation of unrelated parent edits. They work on temporary
session files and confirm that child-dialog saves affect the draft only.

## Typed session records (27 October 2026)

`ce.data.sessionRecordCandidate(kind,original,values,context)` validates the editor's
`epoch`, `tracking`, `sorting` and `timeSeries` records without GUI or file access.
Only supplied fields change; custom fields survive. Dialogs supply all displayed
fields, whereas inline table edits supply one. Empty optional text/numbers clear
previous values. Nonempty epoch times obey `0 <= startTime < stopTime`; nonempty
rates are positive, counts are integers, and time-series `leastSignificantBit`
permits zero, matching the existing metadata validator. Sorting channel lists use
1-based physical IDs bounded by `context.nChannels`. Tracking references an epoch
in `context.nEpochs` or explicitly leaves that association empty.

The session GUI commits a candidate and refreshes its table as one operation,
restoring the previous collection if refreshing fails. Duplicating an epoch or
tracking entry opens a candidate without adding a record until Save. A new time
series cannot replace an existing tag implicitly. The Stimuli table column writes
`stimuli`; existing `stimulus` values remain readable as a fallback when that field
is absent. No scientific calculations, public GUI signature or file format changed.

Background smoke scenarios 37–38 cover rejected/valid saves, Cancel/window close,
inline numeric validation and clearing, custom fields, successful/canceled
duplicates, an existing stream-tag collision, and tracking without epochs. The
component tests also cover reversed epoch intervals, unsupported numeric shapes,
nonfinite values, physical channel lists and optional clears.

Scenario 39 covers custom stream tags and sorter names that are absent from the
built-in dropdown lists. The editor retains those choices and commits an edited
stream to its original key. An unsupported saved precision is shown unchanged and
rejected on Save until explicitly corrected; it is not silently replaced by the
first supported option.
