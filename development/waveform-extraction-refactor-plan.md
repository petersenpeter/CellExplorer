# Waveform extraction: focused refactor plan

Status: implemented and verified on synthetic inputs, 28 October 2026.
Structural baseline: `f0aaf07` on `CellExplorer-2.0`.

## Outcome and scope

Make waveform extraction independently testable at its file-reading, numerical,
interaction and persistence boundaries. Reuse the managed pipeline's existing
cache and transaction mechanisms. Preserve scientific formulas, public defaults,
output fields, channel bases, session-local identity and random sampling.

This is one workflow, including its bad-channel estimation dependency. It is not
a new processing framework, recording-format expansion, parallelization project
or GUI redesign. Supported original function names remain in `compatibility`;
maintained implementation belongs in `+ce`.

## What the checkpoint source review established

At the structural baseline, the implementation was
[`ce.processing.waveforms.extractFromDat`](../+ce/+processing/+waveforms/extractFromDat.m).
It parses options, resolves metadata, estimates bad channels, opens a memory map,
samples spikes, filters/detrends windows, chooses peak channels, computes waveform
statistics, fits amplitude decay, updates a figure, handles cancellation and
exports figures. Its `saveMat` option is passed to bad-channel detection: it can
save `noiseLevel`, but it does **not** save the returned spikes structure.

[`detectBadChannels`](../+ce/+processing/+waveforms/detectBadChannels.m) also mixes
sampling, file access, filtering, thresholding, session-tag updates, optional MAT
writing and plotting. It consumes random draws before waveform subsampling.

The managed path already has important guarantees worth retaining:

- [`prepareWaveforms`](../+ce/+pipeline/prepareWaveforms.m) fingerprints raw data,
  metadata, spikes and settings, then returns a cache candidate without writing it.
- [`runStage`](../+ce/+pipeline/runStage.m) owns cache decisions, restores the
  caller's RNG/warning state and rejects invalid patches without replacing inputs.
- [`stages.extractWaveforms`](../+ce/+pipeline/+stages/extractWaveforms.m) disables
  MAT/figure persistence and propagates bad-channel failures.
- `ProcessCellMetrics` stages the waveform cache through the existing persistence
  plan after the requested calculations succeed. The canonical spikes file is
  not rewritten by the managed extraction stage.
- [`rawRecording`](../+ce/+pipeline/rawRecording.m) explicitly restricts managed
  extraction to complete, interleaved `int16` frames and checks recording identity.

The checkpoint had a reference-test gap: `testExtractionMatchesLegacyAndReuses` compared managed extraction with `getWaveformsFromDat`, which forwards to the same
implementation. That checks routing and configuration, not independent scientific
equivalence. The independent fixtures now close this gap.

## Implemented ownership and interfaces

These implementation names are now in use; existing public APIs remain valid.
Use local helpers for small implementation details rather than publishing every
loop or assignment as another API.

| Owner | Responsibility and contract |
| --- | --- |
| `ce.pipeline.waveformRequest` | Resolve options, session metadata, selected positional rows, filter/window configuration and recording descriptor. Retain existing default/override precedence. No figure creation or writes. |
| `ce.io.binary.readWaveformWindows` | Read requested sample windows from an already opened recording mapping. Preserve requested order and duplicates, interleaved channel layout and integer precision. Return channel × sample × event data. No random selection, filtering, plotting or persistence. |
| `ce.processing.waveforms.computeUnitWaveforms` | Convert/scale the block, filter and detrend in the original order, calculate waveform fields, select physical peak channels and fit amplitude decay. Return unit fields plus optional view data. No file access, RNG use, figures or writes. |
| `ce.processing.waveforms.computeNoiseLevels` | Calculate the existing channel statistics and threshold decisions from explicitly selected noise windows. Return noise data, detected channel indices and optional view data; do not mutate session metadata or save. |
| `ce.pipeline.extractWaveforms` | Own the extraction sequence, recording lifetime, noise-then-unit sampling order, local metadata updates, selected-row result assembly and optional view/persistence coordination. Both direct and managed calls use this operation. |
| `ce.pipeline.detectBadChannels` | Coordinate the standalone bad-channel API using the same noise reader/kernel. Preserve its two outputs, session tags and existing direct-call defaults. |
| `ce.ui.waveforms.ExtractionView` | Own the extraction figure, progress display, cancellation state and cleanup. Render explicitly supplied results; do not perform waveform computation or write MAT data. Reuse `ce.plotting.saveFigure` for requested exports. |

Keep `ce.processing.waveforms.extractFromDat` and `detectBadChannels` as forwarding
aliases after their workflow implementation moves. Keep `getWaveformsFromDat` and
`getBadChannelsFromDat` with their existing signatures. Internal callers move to
the appropriate canonical coordinator. Update the migration inventory accordingly.

The managed stage still receives explicit settings and returns a patch containing
only `ce.pipeline.waveformFields` and waveform provenance. Do not introduce a
second cache, transaction system, global callback registry or base-workspace API.

The view receives per-unit numerical diagnostics and progress metadata through
its explicit `update` method. A headless run supplies no view. Do not retain all units'
intermediate tensors solely for rendering; preserve the current per-unit working
set and explicit `keepWaveforms_*` options.

## Contracts that must remain explicit

- `unitsToProcess` contains positional rows, not UIDs. Preserve unselected rows,
  their metadata and the correspondence among `UID`, `cluID`, `shankID` and times.
  Matching counts alone cannot establish that correspondence.
- `maxWaveformCh1` and `channels_all` are one-based physical channels;
  `maxWaveformCh` is zero-based. The peak search excludes bad channels, while
  stored all-channel waveforms still include them. Preserve zero padding in the
  sorted channel/amplitude arrays and electrode-group assignment behavior.
- `spikes.ts` takes precedence when present; otherwise seconds are rounded to
  sample indices using the existing expression. Keep the edge exclusion margin,
  window endpoints, and sample-to-millisecond output axes unchanged.
- Preserve filter coefficients/order, per-channel `filtfilt`, detrending order,
  waveform means/standard deviations, retained windows and exponential fit
  parameters. The output called `rawWaveform` includes the existing detrending.
- Noise-window draws precede per-unit `randperm`; sampling occurs only when the
  eligible spike count exceeds `nPull`. Keep draw count and unit traversal order.
  Direct calls retain their ambient RNG behavior; managed calls retain seeded
  execution and restoration of caller RNG state.
- Preserve the effective filter-frequency clamp, public option names, omitted
  argument behavior, field shapes, processing-info names and MAT names.
  Do not reinterpret `saveMat` as permission to write a spikes file.
- Preserve the direct-call `strictBadChannels=false` behavior in the structural
  change. Managed calls continue to propagate detector failures.

## Implementation sequence and acceptance gates (original plan)

### 1. Freeze the scientific baseline

Capture the checkpoint versions of extraction and bad-channel estimation as
read-only reference fixtures with source revision and hashes. Rename their entry
functions and route the reference extractor to the frozen detector; do not let
either reference delegate to the newly extracted kernels. Run reference calls
with plotting and saving disabled, using explicit options and temporary inputs.

Extend the synthetic fixture beyond the current single-unit/eight-channel case:
multiple units with non-positional UIDs, noncontiguous electrode groups, bad
channels, subset ordering, edge spikes, both timestamp representations, sampling
below/above `nPull`, and both retained-waveform options. Capture all owned fields,
selected sample times, shapes, NaNs and RNG state, not just peak amplitude.

Gate: the checkpoint matches the frozen reference. An intentional fixture change
must never silently regenerate expected output from the implementation under test.

### 2. Extract IO and numerical kernels without changing behavior

Move code in coherent blocks. Keep the existing extraction sequence and public
coordinator temporarily while the new reader and kernels are exercised. Maintain
operation order and memory mapping; do not introduce chunking, vectorization or
filter optimizations during this step. Extract the noise kernel in the same batch
because sampling and bad-channel masks affect all downstream waveform results.

Gate: independent reference comparisons pass, including retained tensors and
sampling/RNG behavior. Start with exact same-process equality; any required
floating-point tolerance needs a measured, documented reason, not a blanket
tolerance that hides altered results. Compare time-stamped provenance by schema
and stable parameters rather than expecting identical wall-clock timestamps.

### 3. Separate coordination and the view

Introduce the pipeline coordinators, move figure state/rendering into the view,
and turn the existing package APIs into aliases. Route `loadSpikes`, Allen SDK
waveform orchestration and the managed extraction stage through the appropriate
canonical operations. Update the standalone detector's caller in event-window
extraction as well.

Initially report progress/cancellation at the same completed-unit boundary as
the current implementation. A view closure signals cancellation rather than
invalidating numerical workspace variables. The coordinator owns cleanup on
success, cancellation and error. Rendering callbacks cannot alter sampling,
filtering or the returned numerical result.

Gate: managed/direct/compatibility outputs match their reference contracts;
headless calls create no figures; hidden callback checks preserve unrelated
figures and release owned resources. Optional exports retain filenames/defaults.

### 4. Harden failure behavior in a separate commit

After structural equivalence is demonstrated, add explicit validation for invalid
requests and defer direct-call noise MAT persistence until extraction succeeds.
Keep successful-call filenames and content conventions unchanged. This is an
intentional failure-behavior improvement: today a direct call can save noise
estimates and later fail or be cancelled during waveform extraction.

Distinguish an invalid request from a scientific edge case. Missing/partial files,
invalid row/channel selections and impossible window dimensions can fail before
opening a view or writing outputs. Empty eligible spikes, all-bad channels and
underdetermined fits need an explicit error/output decision informed by the
reference; do not invent replacement scientific values during extraction.

Use existing atomic writers and transaction boundaries. Managed cancellation or
failure must leave previous cache files, canonical spikes, metadata and unsaved
review edits unchanged. Preview figure export remains an explicitly requested
side effect; do not imply multi-file atomicity for image exports.

Gate: injected reader/kernel/view/write failures and cancellation preserve input
structures and existing file bytes, leave no temporary files or owned figures,
and permit an immediate retry. Do not assume `onCleanup` protects a hard process
termination; use the guarantees of the existing persistence layer.

### 5. Update cache dependencies and validate end to end

With each extraction, update `stageDefinition('waveform_extraction')` to fingerprint
the actual reader, request resolver, kernels and coordinator—not just aliases.
Numerical dependency changes invalidate reuse; view-only changes should not force
scientific recomputation. Keep rendering outside numerical dependency files where
practical so this separation is meaningful.

Run the component suite and hidden extraction-view checks. Then compare the
frozen and new implementations on representative recording slices in temporary
workspaces, including multiple shanks, channel exclusions and interval-restricted
extraction. Read source recordings without modifying them. A representative
recording fixture has not yet been selected; synthetic implementation work can
proceed before that selection, but full-recording equivalence remains unclaimed.

Gate: numerical equivalence, stable identities/units, preserved output schemas,
RNG restoration, cache invalidation/reuse, failure preservation, and bounded
per-unit memory behavior are demonstrated. Record runtime/memory observations
without turning this structural change into a performance rewrite.

## Known issues to keep separate

The low-pass selection condition tests a predicate and its negation on the same
input, making that branch unreachable. The direct extractor accepts a precision
argument but computes duration assuming two-byte samples; managed extraction
already restricts precision to `int16`. There are also ambiguous empty-spike,
all-bad-channel and small-fit cases. Document and characterize these cases, but
do not fix their scientific behavior as an incidental consequence of relocation.

## Verification commands and evidence

All tests run through `tests/run_background.sh` in a separate MATLAB process:

```sh
MATLAB_BIN=/Applications/MATLAB_R2024b.app/bin/matlab sh tests/run_background.sh \
  "addpath(genpath(pwd)); r=runtests('tests/testWaveformStages.m'); assertSuccess(r);"
MATLAB_BIN=/Applications/MATLAB_R2024b.app/bin/matlab sh tests/run_background.sh
```

The focused command will include the new reference/kernel/view tests as they are
added. No visible plotting tests, native screenshots or use of the active MATLAB
session are part of this plan. Foreground rendering and other-platform/scientific
validation are reported separately.

Checkpoint evidence is 463 component tests and eight hidden GUI checks from the
completed structural migration. Those checkpoint results are separate from the waveform refactor checks below.


## Implementation record

- `7561139`: froze independent extraction and noise-detector fixtures from
  `f0aaf07`, recording source and fixture hashes. Only entry function names and
  the reference extractor's detector call changed. Fixture files are copied to
  a temporary path for execution and never call the new kernels.
- `6533a34`: extracted the binary reader, numerical kernels, pipeline
  coordinators, request/recording resolution and views. All 21 focused checks
  passed before failure-behavior changes. Exact comparisons include every output
  field, retained tensors, timestamps and RNG state; no numerical tolerance was
  required on MATLAB R2024b.
- The subsequent hardening change validates positional rows, channel metadata,
  complete int16 frames, window dimensions and eligible spikes before opening a
  view. Reader bounds are checked before indexing. Empty eligible spikes,
  all-bad channels and fewer than three channels for the three-coefficient fit
  fail explicitly instead of manufacturing scientific outputs.
- Direct extraction now estimates noise without writing, then atomically writes
  `basename.noiseLevel.channelInfo.mat` after every requested unit and preview
  update succeeds. The variable remains `noiseLevel`; provenance retains
  `getBadChannelsFromDat`. It never writes a spikes file. Standalone noise
  detection saves after its requested plot succeeds. A persistence error is now
  reported, including when the direct extractor uses `strictBadChannels=false`.
- Cancellation and plotting/kernel/write errors close only the operation's
  unfinished preview. Successful previews stay open. Rendering restores RNG
  state even if graphics callbacks consume random draws. Image exports remain
  explicit side effects, separate from atomic MAT replacement.
- Cache dependencies name the coordinator, request/recording resolution,
  sampling validation, reader and numerical kernels. A temporary changed kernel
  triggers `changed_implementationHash`; a changed view preserves cache reuse.
  Compatibility aliases and view implementation files are not numerical cache
  dependencies.

`waveformRecording` and `validateWaveformSampling` are shared pipeline helpers;
`ce.io.saveNoiseLevel` owns the established noise-file provenance and atomic write.
The original `getWaveformsFromDat` / `getBadChannelsFromDat` APIs and the first
`ce.processing.waveforms` aliases remain supported. Internal pipeline and
Allen/event-window callers use the canonical coordinators.

### Verification and remaining limits

- Full component suite: **483 tests passed**, logged in
  `/tmp/ce-waveform-component-suite.log`.
- Final focused run: **32 waveform tests passed**, including the additional
  standalone noise-preview check added after the full run. This overlaps the
  component suite; it is not 32 additional component tests. Log:
  `/tmp/ce-waveform-final-focused.log`.
- `checkcode` parsed 26 waveform-related MATLAB sources without reported syntax
  errors. `git diff --check` passed.
- Both runs used `tests/run_background.sh`, MATLAB R2024b and
  `-noFigureWindows`, in separate processes. Hidden view checks are included;
  no native/foreground screenshots or active-session execution occurred.

The final focused set covers the independent baseline; unsorted and duplicate
binary windows; multiple non-positional UIDs and physical channel groups; sample
and second timestamps; subset ordering; optional retained tensors; hidden view
updates/cancellation; invalid requests; reader/kernel/replacement failures;
retry; cache invalidation/reuse; and preservation of existing MAT files.

All inputs and failure probes are temporary synthetic data. No recording in the
research workspace is changed. Full-recording equivalence, foreground/native
rendering, other MATLAB releases/platforms, and peak process memory remain
unverified. Intermediate window/tensor storage is scoped to the current unit;
only the explicit `keepWaveforms_*` outputs accumulate across units. The reader
returns an additional integer block of channel × sample × selected-event size;
no performance improvement or large-recording memory benchmark is claimed.

The low-pass branch and direct-call two-byte duration assumption remain unchanged.
Managed extraction still requires int16. A representative recording can be
selected for read-only comparison in a temporary workspace as a follow-up.
