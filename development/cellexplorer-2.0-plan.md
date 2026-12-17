# CellExplorer 2.0 restructuring and modernization

Working branch: `CellExplorer-2.0`. Started 2026-10-26.

## Objectives and compatibility

Replace `calc_CellMetrics` as an implementation bucket with components that have
clear responsibilities. Protect scientific results and manual curation, make
noninteractive operation dependable, and make changes independently testable.

Keep the public entry points, existing MAT filenames and variable names, and
custom calculation/plot packages compatible. Introduce MATLAB package functions
incrementally; retain forwarding functions for established public names. The
organized adapters now live in `compatibility/` (renamed from `calc_CellMetrics`). Do not
change scientific formulas as part of a relocation.

`compatibility/` is temporary: it holds old names kept alive during the transition
and is retired under the policy in step 3. A primary interface or command is not a
temporary name and does not belong there. Its entry point is at the repository
root, with the implementation in `+ce`:

| Kind | Root entry points |
| --- | --- |
| Interfaces | `CellExplorer`, `NeuroScope2`, `gui_session`, `StateExplorer`, `gui_MonoSyn`, `gui_DeepSuperficial` |
| Commands | `ProcessCellMetrics`, `sessionTemplate`, `loadSession`, `loadSpikes`, `loadCellMetrics`, `loadCellMetricsBatch` |

The root, not a plain `ui/` folder: the root and the `+ce` package are reachable
with only the repository root on the MATLAB path, while a plain folder works only
when the repository is added with subfolders. The public names keep their
established spelling; the lowerCamelCase rule applies to `ce.*` names. Before
`compatibility/` is retired, every remaining name in it is classified as either
permanent public API, which gets a visible home, or a legacy alias with a
documented replacement. Do not remove an apparently
unused function without investigating external use.

## Target organization

| Location | Responsibility |
| --- | --- |
| Top-level entry points | Primary interfaces and commands: launch, edit session metadata, load, process |
| `compatibility/` | Temporary: original public names forwarding to maintained `+ce` APIs |
| `+ce/+data` | Data contracts, validation, identity and migrations |
| `+ce/+io` | File loading, verified replacement, format adapters |
| `+ce/+metrics` | Numerical metric calculations |
| `+ce/+processing` | Waveforms, features and signal preprocessing |
| `+ce/+pipeline` | Preflight, stage dependencies, execution, caching, provenance |
| `+ce/+curation` | Annotation updates, history, recovery and conflict checks |
| `+ce/+plotting` | Reusable plotting operations |
| `+ce/+ui` | CellExplorer, NeuroScope2 and metadata interfaces |
| `+ce/+integrations` | External services and optional integrations |
| `tests` | Synthetic fixtures and regression tests |
| `toolboxes` / native directories | Attributed vendor code and native dependencies |

Component-private helpers belong next to their owner, not in a new global utility
bucket. Package code should not depend on GUI callbacks or the base workspace.
During migration, dependencies on unmigrated functions must be explicit and
documented. Resolve resources relative to their owner, not the working directory.

## Migration inventory

The [calc_CellMetrics restructuring plan](calc-cellmetrics-restructuring-plan.md)
defines the component layout, naming rules, compatibility boundaries and ordered
migration batches and implementation/verification record for this folder's restructuring.

The companion `migration-inventory.csv` records the files in `calc_CellMetrics`
and `util`, proposed ownership, compatibility requirements, and migration status.
The inventory also records root entry-point extractions as that work proceeds.
Proposed ownership is a review map, not permission to move vendor/private/native
files independently of their callers or bundled assets. Public-use status is
conservative because repository searches cannot prove external callers absent.

## Ordered work packages

### 1. Establish and exercise the component boundaries

- [x] Record the inventory and developer rules; provide a repeatable test command.
- [x] Introduce `ce.io` for verified MAT/JSON writes and compatible save wrappers.
- [x] Reject unsupported exports explicitly; repair the existing format routing.
- [x] Extract curation application/saving from the batch-save callback.
- [x] Check identity before applying annotations; reject changed identities/counts.
- [x] Keep unsaved changes when a write fails or batch saving is canceled.
- [x] Extract metric validation into `ce.data`, preserving the legacy entry point.
- [x] Move a small set of independent metric functions without changing formulas;
      verify legacy/package agreement and numerical reference cases.
- [x] Add regression tests and CI; run available checks and document limitations.

This is the first executable milestone. It establishes working boundaries used
by the existing application, rather than empty directories or a wholesale rename.

### 2. Make pipeline execution reproducible

- [x] Separate machine-readable session validation from its report window.
- [x] Establish an initial headless contract for local metadata and cached/supplied
  spikes: no dialogs or workspace/cwd changes; errors identify missing inputs
  before computation. Interactive importers and undeclared callbacks are rejected.
- [ ] Expand headless preparation to additional importers and optional stages.
- [ ] Resolve and record configuration, preferences, code revision, MATLAB/toolbox
  versions, input identity and random sampling state.
- [ ] Extract stages with declared inputs/outputs/dependencies and structured results.
- [ ] Invalidate caches when relevant inputs, parameters or implementations change.
- [ ] Keep each stage's provenance when it is reused; distinguish skipped from failed.
- [ ] Add deterministic numerical fixtures and reference-dataset comparisons before
  modifying any calculation behavior.

Acceptance: a changed interval cannot reuse an incompatible ACG; repeated runs
with the same inputs/configuration reproduce results; failures are attributable
to stages; noninteractive runs never require a dialog.

Current coverage: opt-in `spike_import` for Neurosuite/Klustakwik and Phy,
`waveform_extraction`, `waveform_shape`,
`waveform_localization`, `acg_metrics`, `monosynaptic_detection` and
`monosynaptic_metrics`, plus `event_metrics`, `manipulation_metrics` and
`state_metrics`, `spatial_metrics`, `psth_metrics`, `theta_signal` and
`theta_metrics`, the `deepSuperficial` projection, `other_metrics` and
`cell_class_import` satisfy these stage/cache contracts.
The unchecked items above also cover the remaining stages and sorting formats,
and remain open until that migration is complete.

### 3. Complete the implementation migration

- Migrate loaders and format adapters, then processing functions and remaining
  metrics, in dependency-aware batches with compatibility tests.
- Audit `private` resolution, MEX lookup, NWB specifications, embedded assets,
  `inputname`/`nargout` behavior, and dynamic plugin discovery before relocation.
- Preserve vendor attribution; distinguish original code from adapted vendor code.
- Update internal callers to package-qualified names while retaining public wrappers.
- Retire the legacy directory only under an explicitly documented compatibility
  policy after downstream users have a migration path.

Acceptance: implementation ownership is unambiguous, old entry points work, and
each moved component has coverage appropriate to its numerical or I/O behavior.

### 4. Separate curation state and improve interfaces

- Separate scientific data, annotation state, selection/filter state and handles.
- Persist recovery snapshots or a journal; workspace autosave alone is insufficient.
- Check file revisions before overwriting concurrent edits. Existing UID/cluster
  checks cannot detect every re-sorting that reuses identifiers; introduce a sorting
  revision identity before claiming complete conflict detection.
- Standardize undo/redo and show per-session save outcomes and dirty state.
- Profile representative data, then retain graphics objects and refresh only the
  affected panels; measure cell-selection latency and memory.
- Add searchable actions, saved filters and workflow-oriented layouts.
- Evaluate any UI framework change with a representative plotting prototype.

Acceptance: interrupted sessions recover edits, partial saves remain visible,
and measured navigation improves without losing existing analysis workflows.

Current coverage includes guarded save/restore routes, partial-save dirty tracking,
annotation and pending-review disk journals, startup recovery and undo after
recovery. Live same-sorting annotation conflicts now have editing-session guards
and explicit three-way reconciliation. Broader state separation, reconciliation
of stale recovery journals, and remaining interface/navigation work are open.

## Agreed completion sequence (27 October 2026)

The next work follows these four tracks in order. Completion means meeting the
acceptance checks, not just adding package directories or controls.

1. **Protect edits and session transitions.** Guard NeuroScope2 event/metric saves
   using the revision loaded for editing; retain drafts after conflicts/failures.
   Add Save/Discard/Cancel for dirty close/switch, preserve partial-save outcomes,
   and prepare/validate candidate recordings before replacing the active session.
   Verify missing/corrupt targets, canceled transitions and failed saves on temporary
   fixtures. Existing metadata guards and recovery work remain the foundation.
2. **Resume codebase restructuring.** Extract cohesive loader/format, processing,
   and UI-controller groups from the legacy buckets and large entry points.
   Update the migration inventory with each batch; preserve public wrappers,
   resources, vendor topology and caller-sensitive behavior. Each batch must have
   relevant numerical, I/O or UI regression coverage before moving to the next.
3. **Complete pipeline coverage and reference validation.** Expand the managed
   stage/headless contracts to remaining supported preparation/import paths;
   address sidecar and multi-file recovery gaps. Exercise declared dependencies,
   identity, cache invalidation and deterministic outputs on synthetic fixtures and
   representative reference recordings. Record remaining platform/format limits.
4. **Finish UI/plot modernization and release preparation.** Explicitly migrate
   all four remaining NeuroScope2 insets onto the shared framework:
   - [x] PCA
   - [x] Amplitude distribution
   - [x] Spike count
   - [x] Spike matrix
   Preserve calculations, physical channel/unit identities and existing controls;
   share positioning/lifecycle, backgrounds and selection conventions where
   applicable. Validate navigation, resize, mode changes, missing data and cleanup.
   Finish the remaining CellExplorer/session-editor improvements, measure response
   times, and perform cross-interface, platform, export and compatibility checks
   before preparing a release candidate. No release is implied by completing a
   single inset or by the component suite alone.

## Verification and rollout

Use synthetic temporary data for persistence/failure tests, explicit expected
values for simple calculations, and representative reference data for scientific
regressions. Test both legacy functions and package APIs. Run MATLAB Code Analyzer
on changed implementation files and the automated suite through `tests/run_tests`.
CI should run the same suite on a pinned MATLAB release. GUI behavior requires a
separate interactive smoke check; automated component tests do not replace it.

Commit/review each coherent work package independently. Record completed work,
test evidence and outstanding limitations below. Do not mark a later phase done
merely because its directories exist.

## Execution record

### Ten-step implementation and release preparation — 27 October 2026

The next ten steps are tracked in [their implementation record](ten-step-implementation.md),
with one commit per step. This pass covers explicit spike/metric identities,
NeuroScope recovery and personal preferences, remaining metadata editor
transactions, staged import/generation, coordinate/record-order extraction,
pipeline output ownership, measured refresh improvements, simultaneous inset
layout/export, and cross-interface release preparation.

See [release readiness](2.0-release-readiness.md) for migration and extension
contracts, reproducible background checks and outstanding native/platform tests.
The original broad migration inventory remains the long-term scope; completing
this pass does not declare every entry in that inventory migrated.


### 2026-10-27: Typed epoch, tracking, sorting and time-series drafts

The four remaining record dialogs and their inline table editors now build
`ce.data.sessionRecordCandidate` values before changing the session draft. Finite
scalar/count/rate contracts and epoch interval/reference checks reject invalid
input locally; optional empty fields clear existing values. Sorting channel lists
use physical indices and literal ranges instead of converting an entire list with
`str2double`. Custom fields remain. Table refresh failures roll back only the
affected collection, preserving unrelated drafts. No session file is written by
these dialogs; parent Save/Apply remains the persistence boundary.

Epoch and tracking duplication now stages a record until Save, so Cancel/window
close leaves no duplicate behind. Tracking can be explicitly unassigned and works
with no epochs. New time-series tags cannot silently overwrite existing streams.
The Stimuli table column now edits the `stimuli` field it displays, while retaining
a display fallback for the legacy singular field. This completes the identified
epoch/behavior/time-series subdialog P2 work, with input/analysis-tag/electrode
dialogs, remaining imports and the broader NeuroScope2/pipeline backlog still open.

Custom stream tags and sorter method/format names now remain selectable instead
of falling back to the first built-in entry. Editing a stream commits to its
original key. Unsupported saved precision stays visible and must be corrected
explicitly, rather than being silently converted to a default. Scenario 39 covers
these identity-preservation cases alongside an unrelated stream that must remain
unchanged.

Validation: **408 component tests passed** and background GUI scenarios **1, 24,
35, 36, 37, 38 and 39** passed across focused runs. **Four MATLAB parse checks**
passed, including the final dialog changes. Tests used frozen source metadata and
temporary fixtures; source fingerprints were unchanged. The earlier test launch
blocked by approval-review usage limits never ran; the normal background launcher
worked after the user resumed. No visible/native-pointer/Retina checks were run.


### 2026-10-27: Session metadata dialog transactions

Animal-metadata Add/Edit now builds a validated record before changing the parent
session. Required-field and numeric failures leave the dialog open with its input
intact; Cancel/window close does not leak earlier fields or a partial new record.
Literal numeric parsing replaces `str2num` for these records, and inline table
edits share validation. Custom fields and the related-record copy policy survive.
The candidate logic moved to `ce.data.animalMetadataCandidate`; UI/model/resource
lookup stays in the public `gui_session` entry point.

Channel tags and brain-region assignments now use
`ce.data.channelAssignmentCandidate`: both channel/group lists validate before
either changes the draft, blank fields clear assignments, and physical IDs retain
their order with finite/integer/unique/bounds checks. The brain-region Cancel path
no longer resets the entire session to its opening snapshot and therefore keeps
unrelated unsaved edits. Parent file saving remains explicit and revision guarded.

This closes the identified animal-dialog P1 and the channel/region
partial-save paths. Other metadata subdialogs, NeuroScope2 draft recovery/personal
state separation, spike/metric identity reconciliation and pipeline coverage remain
open in the broader plan.

Validation: **401 component tests passed**, including six new candidate-record
tests. Background GUI scenarios **1, 24, 29, 35 and 36** passed, covering existing
save conflicts/import review/bookmarks and the new subdialog failure/cancellation
paths. **Five MATLAB parse checks** passed. The first scenario-36 harness run
matched both channel-tag and analysis-tag buttons; scoping the control lookup
resolved that ambiguity before both new scenarios passed. Source metadata hashes
were unchanged and all writes used temporary fixtures. No visible/native-pointer
or Retina checks were run.


### 2026-10-27: Remaining NeuroScope2 inset migration

PCA, amplitude distribution, channel spike count and unit spike matrix now use
`ce.ui.neuroscope.InsetView` subclasses. Their graphics persist across navigation,
with independent axes, shared positioning, translucent backgrounds and lifecycle
cleanup. The existing controls and relative-size preferences remain in use.
Spike-count points carry physical channel IDs and share selection, deselection,
trace highlighting and the selected-value message with the RMS/quality views.
The matrix has its own count scale and preserves the original unit-index grid
and subset/time-window rules. Empty windows now show a zero/empty state without
reusing old data or dividing by zero. Existing insets retain their upper-right
anchor; automatic arrangement of multiple enabled inset types is not part of this
migration.

Two waveform calculations moved into `ce.processing`. Numerical reference tests
compare complete nondegenerate waveforms against the original calculations.
PCA deliberately retains the legacy coefficient convention (spikes as variables),
including separate fits and normalization for sorted and detected spikes; it is
not redefined as a conventional waveform-score embedding. The amplitude histogram
retains its source and scaling behavior; filtered/display-scaled data is now labeled
as display units instead of incorrectly implying microvolts. Complete-window
bounds, flat-signal bins and rank-deficient PCA receive explicit handling.

The controller also drops the detection-filter cache when loading a new window and
validates the PCA electrode group as a finite integer. Other controller/pipeline
extractions and the wider four-track plan remain open; completing these four
insets does not complete track 4 or establish release readiness.

Validation: **395 component tests passed**, including eight new reference and
inset regressions. Background GUI scenarios **12, 25, 33 and 34** passed, covering
existing spike controls, channel activity, session handoffs and all four migrated
insets. **Nine MATLAB parse checks** passed. All checks used the background
launcher; no visible screenshots or native-pointer/Retina checks were performed.
The frozen source metadata fingerprint remained unchanged; recording writes were
confined to temporary synthetic fixtures.


### 2026-10-27: Background plotting verification

Routine local tests now use `tests/run_background.sh`, which starts a separate
MATLAB process with `-noFigureWindows -batch`. The installed R2024b launcher
supports the flag; unlike `-batch` alone, it suppresses native figure windows
even when legacy startup code requests visibility. The component runner also
temporarily disables default figure visibility and restores it afterward.
Screenshot capture in the four plotting integration helpers is explicitly
opt-in. Contributor instructions require background checks and prohibit visible
tests unless the user requests them. Interactive application behavior is unchanged.

Validation through the background launcher: **387 component tests passed**, UI
smoke scenarios **1, 16 and 25** passed (metadata edit/save failure paths, event
table resizing and live channel insets), and all five changed MATLAB files passed
parse checks. Smoke runs used frozen metadata and temporary synthetic recordings;
the source fingerprint was unchanged. Native pointer, foreground rendering and
Retina appearance remain separate checks requiring a requested visible run.


- Initial state: clean working tree on `CellExplorer-2.0`.
- Work package 1 completed in the working tree on `CellExplorer-2.0`.
- Inventoried all 200 files in `calc_CellMetrics` and `util`, including private,
  vendor, native and resource files. Proposed ownership is recorded for each.
- Migrated nine public entry points into `ce.io`, `ce.data` and `ce.metrics` with
  compatibility wrappers. Preserved legacy function signatures and caller-name
  inference. The four numerical implementations and validator are byte-for-byte
  identical to their pre-migration implementations.
- Added staged/verified persistence and extracted batch curation into `ce.curation`.
  Batch saves align UIDs, compare available cluster IDs, back up on-disk annotations
  in the correct session, and retain dirty cells after partial or canceled saves.
- Repaired JSON literal writing, generic export routing, unsupported-format errors,
  the invalid-datatype loader error, and the UI's missing-path save fallback.
- Added developer instructions, an executable regression suite and a pinned R2024b
  GitHub Actions workflow. The hosted workflow has not yet been executed.
- Local validation: **31/31 tests passed** using MATLAB R2024b Update 9. Coverage
  includes MAT/JSON round trips, failed staging/verification preserving existing
  bytes, backup failures, reordered/mismatched units, partial/canceled save tracking,
  legacy signatures and package use without the legacy directory on the path.
- The NWB routing test uses a temporary synthetic HDF5 adapter, not MatNWB. Its
  source is stored as `.m.txt` so recursive installation paths cannot shadow the
  production adapter. Full NWB schema validation remains outstanding.
- MATLAB Code Analyzer: no new diagnostic kinds in the modified application entry
  points (CellExplorer: 382 to 380 diagnostics; ProcessCellMetrics: 44 unchanged).
  No PARSE diagnostics in package/test files. Existing legacy analyzer findings
  were not treated as a reason to change scientific code during migration.
- Inventory completeness, unchanged numerical/validation bodies, and
  `git diff --check` verified. Interactive GUI and full recording-pipeline smoke
  tests remain outstanding; component tests do not establish those results.
- Work package 2 is in progress; work packages 3–4 remain planned.

### Session validation and headless boundary (2026-10-26)

- Added `ce.data.validateSession` with structured checks/errors/warnings and
  optional filesystem checks. Missing parents, invalid channel indices/counts,
  malformed epochs and missing paths produce reports rather than indexing errors.
- Kept `validateSessionStruct(session)` as the window-opening compatibility API;
  the separate `ce.ui.showValidationReport` renders the same report.
- Extracted pipeline parameter parsing and added `ce.pipeline.preflight`.
  `ProcessCellMetrics(..., 'headless', true)` validates before computation,
  disables presentation/manual steps and file transfers, and avoids DB setup.
- The initial boundary requires local metadata and supplied/cached spikes. It
  rejects source reimport, unsupported export modes, undeclared custom callbacks,
  missing native/toolbox dependencies and interactive optional preparation.
- Reused metric caches must match the spike UID order and available cluster IDs.
  This is an identity guard, not full parameter/input cache invalidation.
- Scoped metrics loading to its named MAT variable so unrelated saved variables
  cannot replace the run configuration. Made nested waveform-cache metadata checks
  safe when fields are absent. Fixed an existing empty nested-struct indexing error
  in metric validation; numerical formulas remain unchanged.
- **54/54 regression tests passed** in MATLAB R2024b Update 9, including an actual
  headless synthetic pipeline run, read-only preflight, invalid inputs, dependency
  detection, cache identity mismatch, and preservation of cwd/figures/input files.
- Opt-in tutorial smoke: `Peter_MS22_180629_110319_concat`, **151 cells**. Copied
  only session/spikes/metrics to temporary storage, removed one cached waveform
  metric to force recalculation, processed and saved the copy, and verified saved
  output, cell IDs, firing rates and waveform results against the standalone
  calculation. Processing took about **6.35 seconds**; no figures or cwd changes.
- Original tutorial session/spikes/metrics SHA-256 hashes were unchanged afterward.
  No raw recording data were copied or modified. This did not validate every
  metric stage or raw waveform extraction.
- Code Analyzer found no parse diagnostics in the new components, tests or pipeline.
  The extracted parser retains legacy string-validator advisories. The current
  branch's legacy validation window also passed an open/table/close smoke check;
  MATLAB's original path contains another installation, so the check explicitly
  selected this checkout.
- Next at that checkpoint: extract stage execution and record stage-specific
  provenance, then replace field-presence cache reuse with parameter/input-aware
  invalidation (initial coverage implemented below).

### Initial stage execution and cache invalidation (2026-10-26)

- Extracted waveform descriptors and ACG orchestration into `ce.pipeline.stages`.
  Added explicit input/output/dependency definitions and a stage runner that
  records completed/reused/skipped/failed results. Failed operations preserve the
  previous metrics; the pipeline stops before saving the metrics file.
- Added typed SHA-256 fingerprints for inputs, effective configuration, resolved
  implementation files/native binaries, environment and outputs. Old caches
  without provenance are recomputed once. Reuse and skipped selections retain
  original provenance instead of relabeling old results with new parameters.
- Added an isolated random seed (default 0), deterministic serial headless ACG
  execution, and plotting-flag handling in the legacy serial fitter. Numerical
  formulas and public function call compatibility are preserved.
- Restricted waveform extraction cannot overwrite the canonical spike file.
  A post-filter identity guard prevents attaching old annotations/metrics to a
  reduced set of cells. Optional outputs are removed when a rerun no longer
  produces them.
- Tutorial waveform check: all **151 cells**, matching standalone waveform
  metrics, saved/returned output equality, successful reuse, and seed-change
  invalidation. No figures. The first processing call took about **17 seconds**,
  including spatial localization; reuse took about **8 seconds** including I/O.
- Tutorial ACG check: **two units (80 and 135), first 120 seconds**. ACGs and fits
  matched standalone calculations. Changing to 60 seconds recomputed both stages;
  repeating that selection reused both. Skipping ACG retained its provenance.
  An injected calculation failure left the saved metrics file byte-for-byte
  unchanged. No figures were created.
- **60/60 regression tests passed** in MATLAB R2024b Update 9. Code Analyzer
  reported no parse diagnostics in 46 package/test/modified pipeline files;
  `git diff --check` passed. The three original tutorial input files retained
  their recorded SHA-256 hashes after integration testing.
- Remaining scope: raw-source cache freshness, spatial localization provenance,
  other metric stages and a full-recording/full-pipeline validation. No UI
  performance changes or hosted-CI execution are claimed by this milestone.
- Next: migrate waveform extraction and spatial localization with explicit raw
  data/channel-coordinate dependencies, then extend the stage contract to the
  remaining metrics.

### Raw waveform extraction and spatial localization (2026-10-26)

- Added a managed extraction stage with a separate, verified waveform sidecar.
  Cache reuse requires raw-content SHA-256, spike/sample arrays, cell identities,
  acquisition metadata, channel selections, preferences, seed and implementation
  fingerprints. Restricted extraction never overwrites the canonical spike file.
- Raw hashing streams the entire recording on every run. This is deliberately
  stricter than timestamp-only reuse, but full-recording performance remains
  unmeasured. Managed extraction rejects non-int16/truncated data rather than
  applying the legacy two-byte duration assumption to other sample formats.
- Extracted spatial localization from `ProcessCellMetrics` without changing its
  fitting formulas. Coordinate and CCF dependencies now invalidate localization
  independently. Removed CCF files remove stale outputs. File-derived coordinates
  are not persisted as session overrides that could hide later edits.
- Managed extraction propagates bad-channel detector failures and suppresses
  ancillary noise/figure writes; legacy direct-call defaults remain available.
  Sidecar persistence occurs after successful computation/validation, but sidecar
  and metrics replacement are not a multi-file transaction.
- **68/68 regression tests passed** in MATLAB R2024b Update 9. Tests include actual
  extraction from an eight-channel synthetic binary file, equality with the legacy
  extractor, same-size file edits, restricted inputs, reuse, failure preservation,
  canonical-spike protection and pipeline `saveMat=false` behavior.
- Tutorial localization on **151 cells matched the pre-extraction baseline exactly**
  for `trilat_x`, `trilat_y`, `peakVoltage_expFit` and channel coordinates. A 100 µm
  coordinate shift on two tutorial units reran localization and reused waveform
  shape/ACG stages. Both tutorial integration checks passed without figures.
- CI configuration now includes Curve Fitting and Signal Processing toolboxes in
  addition to Statistics. Hosted CI and full tutorial raw extraction remain unrun.
- Code Analyzer found no parse diagnostics in 53 package/test/modified pipeline
  files; `git diff --check` passed. All three original tutorial input files retained
  their recorded SHA-256 hashes.
- Next: extend stage execution and dependency-aware caching to monosynaptic
  connections and the remaining optional metric stages, then continue the loader
  and processing-function migration.

### Monosynaptic detection, curation and persistence (2026-10-26)

- Extracted automatic detection and accepted-connection metrics into separate
  stages, preserving the legacy detector, convolution and transmission formulas.
  Input fingerprints include spike identities/times, shank IDs, intervals, explicit
  detection settings, resolved native/code dependencies and the actual optional
  probability-table resource. Preflight checks the interval MEX even without an
  explicit user interval, because the detector always calls it.
- Kept the conventional `mono_res` filename/variable and GUI-compatible pair
  fields. Automatic output hashes exclude manual selections. Matching detection
  provenance retains curated choices, including across forced recomputation.
  Changed/unverified provenance starts a new automatic selection and reports that
  prior selections were not applied; no legacy review is silently relabeled.
- Added exact-file revision archives and verified replacement. Failed backups or
  intervening edits abort saving. Unchanged files are not rewritten, and
  `saveMat=false` now suppresses monosynaptic writes. These are independent writes,
  not a transaction across all pipeline outputs.
- Isolated interactive review in `ce.ui.reviewMonoSyn`. Fixed the projection's
  inhibitory-only omission and stale synaptic-effect labels after all connections
  are removed. Excitatory-only in/out count semantics are retained.
- **76/76 regression tests passed** on MATLAB R2024b Update 9. Native integration
  on two tutorial units matched legacy automatic detection; changed options and
  intervals invalidated results. Coupled synthetic trains verified that manual
  rejection survives reuse and force reload, while prior and legacy files are
  archived. No figures appeared; no-write execution preserved the mono file.
- Code Analyzer reported no parse diagnostics in 62 package/test/pipeline files.
  GUI review, hosted CI and full-population native detection remain unrun.
- Next: migrate optional event/manipulation/state metric stages and their input-file
  dependencies, followed by the remaining loaders and processing implementations.

### Event, manipulation and state stages (2026-10-26)

- Replaced their inline orchestration with three independently cached stages.
  Named MAT-variable loading prevents unrelated saved variables from becoming
  configuration. Complete file hashes, consumed data, preferences and selected
  spike identities/times participate in cache decisions.
- Added dynamic output ownership and retirement. Removed, renamed and ignored
  inputs clear their old scalar metrics and plot metadata only after successful
  computation. Legacy metadata supplies initial ownership; unattributable orphan
  fields are not guessed. Skipped stages retain their results and provenance.
- Added early schema/collision checks, including manipulation files used only for
  exclusion. Duplicate state names and cross-family scalar-name collisions now
  fail explicitly. Empty inputs retire undefined outputs rather than invoking
  calculations with zero events or zero duration.
- Preserved numerical expressions and effective preference differences between
  event and manipulation PSTHs. The new native integration test compared all
  event/manipulation/state outputs exactly with a captured pre-extraction pipeline
  using two tutorial units and synthetic intervals. Reuse, changed files,
  ignored/renamed/deleted inputs and failure preservation passed without figures.
- **86/86 regression tests passed** in MATLAB R2024b Update 9. Code Analyzer found
  no parse diagnostics in 70 package/test/pipeline files; `git diff --check` passed.
  All three original tutorial input files retained their recorded SHA-256 hashes.
- Scientific follow-up remains separate: audit the legacy state-mask/ISI indexing,
  state-duration convention and PSTH center alignment before changing formulas.
- Next: migrate spatial/theta and imported-PSTH orchestration, followed by remaining
  loaders and processing implementations. Full-population validation and hosted CI
  remain outstanding.

### Spatial maps and imported PSTHs (2026-10-26)

- Replaced the inline spatial/PSTH imports with two independently cached stages.
  Named MAT-variable loads and complete-file hashes cover their dependencies.
  Cell columns are aligned using explicit UID or cluster identity; matching counts
  alone are rejected. Conflicting/duplicate identities, invalid dimensions and
  the reserved spatial alias collision fail before headless processing.
- Preserved spatial formulas and the conventional map filenames/variable names.
  The special `ratemap` input produces the original scalar metrics and map alias;
  state-dependent maps keep their per-cell matrices. Missing files retire both
  maps and their metadata, and removal of `ratemap` clears its scalar metrics.
- Fixed imported PSTH variable lookup, per-cell storage and axis-label copying.
  Curves now populate the viewer's existing `psth` container. Validation and batch
  loading recognize that container, including missing-session padding and retained
  per-session axes. Unrelated custom PSTHs remain outside imported-field cleanup.
- **98/98 regression tests passed** in MATLAB R2024b Update 9. Code Analyzer found
  no parse diagnostics in 77 package/test/pipeline/loader files; `git diff --check`
  passed. Tests cover identity alignment/rejection, malformed data, independent
  reuse/invalidation, output edits, renamed/deleted files and batch alignment.
- Tutorial integration passed using **all 151 cell identities**, their cached
  metrics/spikes and synthetic map/PSTH inputs in a temporary directory. Spatial
  calculations and fresh plot metadata matched the pre-extraction pipeline exactly.
  Historical metadata for absent maps was excluded from the numerical baseline;
  its intentional removal was tested separately. Reuse, no-write mode, malformed
  input failure preservation and deleted outputs passed without figures. Original
  session/spikes/metrics hashes remained unchanged. This is import validation,
  not validation of upstream spatial-map estimation.
- Compatibility change: existing imported files require producer-verified `UID`
  or `cluID` metadata. Imports retain their upstream time selection; changing
  pipeline spike intervals does not recompute imported curves. NWB PSTH export,
  interactive viewer checks and hosted CI remain outside this milestone.
- Next: split theta signal preparation from theta metrics. The current helper can
  create an LFP and save a cache regardless of the pipeline's `saveMat` setting;
  migrate its raw/cache dependencies and persistence before claiming a fully
  controlled headless theta stage. Then continue remaining loaders, processing
  functions and UI work.

### Theta preparation, metrics and persistence (2026-10-26)

- Extracted signal preparation and cell metrics into independent cached stages.
  Full LFP content, channel/calibration/rate metadata, selected spike identities
  and samples, behavior contents and preferences now participate in provenance.
  Behavior or interval changes reuse signal preparation while refreshing metrics.
- Moved the public theta helper behind a compatibility wrapper in `ce.processing`.
  Both paths share the original numerical kernel. Direct-call defaults remain;
  the managed pipeline requires an existing int16 LFP and never resamples one
  implicitly. Named MAT-variable loading prevents saved variables from overriding
  options. Interactive diagnostics are isolated in `ce.ui`.
- Retained the conventional cache filename/variable with an embedded signal
  provenance record. Cache preparation is read-only; verified persistence occurs
  after successful pipeline calculation/validation and respects `saveMat`.
  Intervening cache edits abort replacement; unchanged caches are not rewritten.
  These writes remain independent of other pipeline outputs, not a transaction.
- Added behavior/acquisition/frame checks and explicit seconds/sample-index
  validation. Requested theta processing retires old metrics if its behavior file
  or channel tag disappears; excluded theta stages retain their outputs.
- **110/110 regression tests passed** in MATLAB R2024b Update 9. Signal outputs
  matched a frozen pre-migration helper exactly. Tests cover channel reading,
  raw-file edits, independent invalidation, cache edits/conflicts, failure
  preservation, removed inputs and legacy option isolation. Code Analyzer reported
  no parse diagnostics in 91 package/test/pipeline/loader/wrapper files.
- Tutorial integration used units **80 and 135**, first 120 seconds, with synthetic
  LFP and behavior in a temporary directory. Theta outputs matched the captured
  pre-extraction pipeline exactly. Reuse, changed intervals/behavior, no-write
  execution, malformed-input preservation and stale-output retirement passed
  without figures. All three original tutorial input hashes remained unchanged.
- CI now includes Image Processing Toolbox. Hosted CI, actual tutorial LFP/behavior,
  full-recording resource use and interactive plots remain untested. Legacy speed
  gating, phase-index and histogram conventions are preserved for a separate
  scientific audit.
- Next: migrate deep/superficial inputs and remaining core/finalization logic,
  then continue loader separation and UI improvements.

### Deep/superficial import and cell annotation preservation (2026-10-26)

- Replaced inline detection/classification orchestration with an import stage for
  the reviewed channel file. Full file contents, cell identities and peak channels
  participate in cache decisions. Channel IDs are explicit and one-based; source
  electrode-group order is validated when present. The assignment formulas are
  unchanged; reordered channel rows are resolved by identity instead of position.
- Separated the automatic projection from editable cell labels/distances. Edits
  are compared with a verified previous projection and tracked independently of
  the calculation cache. Known overrides, including empty/NaN values, survive
  source changes, missing/restored files and forced computation. Unknown legacy
  annotations are retained and reported rather than overwritten. A damaged
  automatic baseline cannot be used to erase cell edits.
- Forced pipeline rebuilds recover deep/superficial annotation context from the
  previous MAT cache when identities match. This protection does not change the
  legacy force-reload treatment of unrelated annotations. Classification source
  files remain read-only; only normal metric persistence writes imported results.
- Compatibility boundary: the pipeline now requires classification preparation
  explicitly when ripple inputs/tags indicate it is needed, in both interactive
  and headless modes. Existing reviewed classification files can be imported
  without LFP/ripple files. The original classifier/review APIs retain their legacy
  behavior and still await migration; import provenance does not certify their
  freshness against upstream LFP, geometry or ripple changes.
- **123/123 regression tests passed** in MATLAB R2024b Update 9. Code Analyzer found
  no parse diagnostics in 98 package/test/pipeline/loader/wrapper files. Tests cover
  channel/group identity, source/peak-channel edits, manual overrides, damaged
  provenance, forced annotation recovery, missing inputs and headless preflight.
- Tutorial integration used **all 151 cells and the actual 128-channel reviewed
  classification**, with copies of five input files. Fresh assignment and metadata
  matched the pre-extraction pipeline exactly. Legacy annotation preservation,
  reuse, changed source files, manual cell edits, no-write execution and failure
  preservation passed without figures. All original input hashes were unchanged.
- GUI review, classifier numerical generation and hosted CI remain untested by
  this milestone. Next: separate core metric calculation from pipeline
  finalization/persistence, then continue upstream preparation and loader/UI work.

### Core metrics and pipeline finalization (2026-10-26)

- Extracted mandatory `other_metrics` calculations into a managed stage with
  explicit spike/identity, interval, preference, implementation and output hashes.
  Preserved existing formulas and the unconditional calculation contract; matching
  inputs now reuse results. Stale spike totals and undefined duration inputs fail
  explicitly. Legacy duration, histogram, CV2 and burst conventions remain unchanged
  pending a separate scientific audit.
- Separated metadata refresh, legacy output cleanup and invocation provenance from
  numerical calculations. Optional owned metadata is retired when absent, and
  database IDs use scalar numeric parsing rather than expression evaluation.
  Generated Unknown/NaN deep/superficial defaults no longer become accidental manual
  overrides when classification inputs become available.
- Deferred metric backups until computation/validation succeeds. Saving verifies
  metric/session revisions before writes, preserves the entire previous metrics
  file in a hash-verified backup, and writes session MAT files through verified
  replacement. Backup failures abort; session-save errors are no longer swallowed.
  `saveMat=false` suppresses managed saving and metric backups.
- **138/138 regression tests passed** in MATLAB R2024b Update 9. Code Analyzer
  found no parse diagnostics in 108 package/test/pipeline/loader/wrapper files.
  New tests cover numerical fixtures, cache repair/reuse, interval/preference
  changes, metadata updates, stale totals, exact backups, concurrent destination
  edits, invalid destinations and backup failures.
- Tutorial integration used **all 151 cells** from temporary copies of the three
  original input files. Every core-stage output matched the frozen pre-extraction
  implementation exactly, including exclusion-duration behavior. Cache reuse,
  metadata-only refresh, no-save runs, byte-identical backups and stale-input
  failure preservation passed without figures. Original input hashes were unchanged.
- Limits: individual verified saves are not a multi-file transaction or a lock;
  later failures may leave earlier sidecars/metrics saved. Waveform sidecars still
  lack concurrent-revision checks. Legacy preparation/custom callbacks, database
  submission and summary figures retain their own side effects. GUI, NWB/JSON
  pipeline round trips and hosted CI were not validated by this milestone.
- Next: isolate the remaining custom/classification import boundary, replacing
  count-only CellClass correspondence with explicit identity validation; then
  continue upstream preparation, loader separation and UI work. Multi-file recovery
  and waveform-sidecar revision checks remain persistence follow-ups.

### Identity-safe CellClass import and custom callback dispatch (2026-10-26)

- Replaced the inline Buzcode count-only import with `cell_class_import`, using
  named-variable loading, complete source fingerprints and explicit cell identity.
  UID or cluster IDs determine label order; both must agree when present. Source
  supersets support filtered target cells. Empty labels retain the legacy Unknown
  default, and classification formulas were not changed.
- Extracted shared identity matching into `ce.data.cellIdentityOrder`; spatial and
  PSTH imports retain their existing exact-cell-set contract. Managed CellClass
  labels are cached independently of editable putative cell types/manual labels.
  Missing sources retire managed outputs; absent sources preserve legacy values
  without managed provenance. Source files are never rewritten by the importer.
- Compatibility boundary: CellClass files without verified identities now fail,
  even when counts match. Headless preflight detects invalid files before
  calculation/saving. The unconditional import selection behavior is unchanged.
  Producers must supply verified mappings; current spike order is not sufficient
  evidence to annotate an unidentified historical file.
- Extracted custom calculation discovery/dispatch while preserving package names,
  callback arguments, discovery order and selection/exclusion behavior. Callbacks
  must preserve cell count and declared identity/order. They remain uncached and
  disallowed in headless runs; their own external side effects cannot be rolled
  back. Putative-cell-type callback formulas remain unchanged.
- **150/150 regression tests passed** in MATLAB R2024b Update 9. Code Analyzer
  found no parse diagnostics in 117 package/test/pipeline/loader/wrapper files.
  Tests cover missing/duplicate/conflicting identities, reordered sources, subsets,
  malformed labels, source/output changes, deletion/restoration, preserved manual
  fields, preflight failure preservation and callback selection/identity/failures.
- Tutorial integration used **all 151 real cell identities with synthetic labels**
  in temporary copies. Ordered imports matched the frozen previous implementation
  exactly; reversed source order preserved correspondence. Reuse, edited sources,
  removal, no-save behavior and missing-identity failures passed without figures.
  All three original input hashes were unchanged. This validates import mechanics,
  not biological labels or an upstream classifier implementation.
- Next: separate local metric loading and batch assembly from database/UI progress
  handling, retaining public loader APIs and per-session identity. This prepares
  a testable foundation for UI improvements. Upstream sorting/classification
  preparation, declared callback contracts and multi-file recovery remain open.

### Local loaders, batch assembly and progress boundary (2026-10-26)

- Replaced the mixed database/UI/file/assembly implementation of
  `loadCellMetricsBatch` with a compatible public adapter over `ce.io.loadMetricBatch`
  and pure `ce.data.assembleMetricBatch`. Local reads load only `cell_metrics`,
  validate session identity and never access database settings. Public loaders
  remain at their original paths; MAT loading requires only the repository root.
- Preserved cell/session order, duplicate session requests, per-session metadata,
  group and connection offsets, and UID/cellID/cluster values. Batch IDs scope
  identities across sessions. Fixed implicit zero padding in missing nested
  metrics; all gaps now receive NaN/empty padding. Logical fields survive assembly,
  and incompatible dimensions/types fail instead of silently dropping arrays.
- Separated progress-window ownership and cancellation into `ce.ui`. Local batches
  accept `headless=true` or `showProgress=false`; component loading accepts a
  progress callback. Owned windows close on failures, supplied windows remain
  caller-owned, and cancellation cannot return a partially assembled batch.
- Database resolution is explicit and separate, retains requested order and
  duplicates, and disables resolver writes/cwd changes. Live database/network and
  legacy configuration UI behavior were not exercised; stub tests cover dispatch.
- Fixed single-loader routing for supplied metrics and batch inputs. Extracted
  filtering into `ce.data.filterMetricCells`; multiple exact-match values now work
  as alternatives, and ground-truth filters inspect the correct group container.
- **161/161 regression tests passed** in MATLAB R2024b Update 9. Code Analyzer
  found no parse diagnostics in 128 package/test/pipeline/public-loader/wrapper
  files. Tests cover headless local loads with a rejecting database stub, session
  identity, offsets, missing-data padding, type/shape conflicts, large integer
  precision, filters, failures, cancellation and progress-window ownership.
- Tutorial integration built a **302-cell batch from two temporary copies of the
  151-cell metrics file**. Every field matched the frozen old loader exactly,
  excluding benchmark timings. Single-session filtering, no headless figures,
  unchanged cwd and unchanged source/copy hashes also passed.
- Compatibility limits: missing/invalid files and conflicting shapes now throw
  errors; nested batches are rejected. Batch loading remains eager/in-memory and
  MAT-only. JSON/NWB adapters remain legacy and were not validated here. Progress
  cancellation is checked between operations, not during individual MAT reads or
  concatenation. Full CellExplorer GUI behavior remains to be exercised.
- Next: wire structured loading failures and cancellation into CellExplorer's
  session-switch/reload UI, preserving the current metrics and unsaved edits when
  loading fails. Then profile large-batch opening and rendering before selecting
  UI performance changes. Upstream preparation and persistence recovery stay open.

### Guarded viewer reload and session switching (2026-10-26)

- Routed primary reload, file-picker and database-session selection callbacks
  through a shared load/confirm/capture/apply/restore boundary. Reads and identity
  checks happen before active-state replacement; closed progress windows and
  invalid files leave the current metrics and edits intact. File selection now
  loads only the named variable and does not change cwd.
- Added explicit discard confirmation for unsaved edits, defaulting to Cancel.
  State capture follows loading/confirmation, covering edits made while progress
  callbacks yield. Reentrant load requests are guarded. Success/cancellation are
  logged without an extra modal dialog; errors retain their actual cause.
- Initialization failures restore the data model, dirty tracking, undo history,
  selection, cell-type assignments, preferences, plot/reference state, paths and
  RNG state. Existing control properties and dynamic tags are restored as well.
  Tag-button destruction is deferred until initialization finishes. A secondary
  graphics-restoration failure is reported separately after model restoration.
- Reload resolves the actual selected filename or `saveAs`, including dotted
  basenames and mixed per-session batch names. Fixed batch assembly of legitimate
  single-session viewer saves carrying all-one `batchIDs`; true nested batches
  remain rejected.
- **170/170 regression tests passed** in MATLAB R2024b Update 9. Code Analyzer
  found no parse diagnostics in 136 package/test/pipeline/viewer/loader/wrapper
  files. New tests cover failed reads/initialization, cancellation, confirmation,
  edits during loading, rollback failures, control restoration and reload source
  resolution.
- Actual viewer smoke checks used **151 tutorial cells and a 302-cell batch**
  from temporary copies. Missing files, a late initialization failure after
  history/control updates, declined discard and a closed batch progress window
  preserved edits/history/selection. Successful reload, file selection and batch
  selection passed. Save indicator/title restoration and unchanged cwd/source
  hashes were checked. Dialogs, database and analytics/preferences were isolated
  with test stubs; PCA was used for visualization.
- Limits: the legacy rendering loop after commit, reference/ground-truth loaders,
  explicit reinitialization and other startup paths are not made transactional by
  this change. Arbitrary callback side effects cannot be rolled back. Replacement
  retains both datasets in memory. Live database services and all plot types were
  not tested.
- Next: profile opening/rendering on larger batches, then extract the expensive
  viewer preparation work from graphics updates. Extend guarded loading to
  reference/ground-truth inputs and preserve edits during explicit reinitialization.
  Upstream preparation and multi-file persistence recovery remain open.

### Viewer profiling and display-preparation extraction (2026-10-26)

- Added a reproducible viewer profiler for first display and three redraws, and a
  paired numerical/timing check against frozen legacy display preparation. The
  scaling fixture repeats the tutorial recording 10 times (1,510 cells); it is not
  a collection of independent recordings. GUI profiling uses PCA and isolates
  database, analytics and preference persistence.
- The measurements identify UI/table construction as a larger opening cost than
  file reading or display-array preparation. Profiled first-ready observations
  were approximately 9–10 seconds. Timer polling, profiler overhead and separate
  MATLAB process startup prevent interpreting these as a before/after speedup.
  Raw summaries are recorded in `development/benchmarks/viewer-2026-10-26.json`.
- Extracted waveform interpolation/z-scores, ACG/ISI normalization and theta
  display curves into `ce.ui.prepareDisplayData`, independent of graphics and
  mutable UI state. It runs before control/history updates, preallocates waveform
  matrices and reports invalid waveform/time dimensions explicitly. A partially
  present waveform display cache is now regenerated instead of skipped.
- Preserved per-cell spline evaluation and all existing zero/NaN/range conventions.
  Matrix-valued spline evaluation was rejected after exact tests detected tiny
  floating-point differences. No scientific formulas or embedding defaults changed.
- **179/179 regression tests passed** in MATLAB R2024b Update 9. The new tests
  compare frozen outputs for common/different axes, missing/NaN/constant waveforms,
  per-session theta axes, single cells, optional fields and cache handling.
  Code Analyzer found no parse diagnostics in 140 package/test/viewer/pipeline/
  loader/wrapper files.
- Every prepared field matched exactly on **1,510 tutorial-derived cells**. Five
  alternating warmed measurements gave medians of **53.9 ms legacy / 44.5 ms
  extracted preparation**. This is a small component-level improvement, not an
  application startup claim. Actual viewer load/rollback/cancellation checks also
  passed with 151 cells and a 302-cell batch. Original source hashes were unchanged.
- Limits: display reuse still follows the legacy initialized flag rather than
  dependency fingerprints. Reference preparation and dimensionality reduction
  remain inline; the main rendering loop is unchanged. Default t-SNE/UMAP, distinct
  large recordings and peak-memory limits were not benchmarked.
- Next: investigate deferring construction/population of costly tables until they
  are visible, with measured startup/redraw comparisons. Continue separating viewer
  preparation from graphics, and extend guarded loading/reinitialization coverage.


### Deferred tables and selected-cell formatting (2026-10-26)

- Removed the full-batch metric string cache. `ce.ui.metricTableData` formats only
  the selected cell when its table is visible, preserving numeric/text display
  conventions. Visible values now reflect the current metrics. Scientific arrays
  and calculation formulas are unchanged.
- Deferred the Tags widget until first opening its tab. Starting with Table data
  set to None also defers the main widget; a placeholder retains its layout slot.
  Existing widgets are reused, and tag checkboxes are restored from filter state.
- Fixed custom cell-list headings reverting on mode switches. Live testing also
  exposed missing-field errors when highlighting preference tags absent from the
  session; the affected rendering paths now check whether the tag exists.
- The component suite includes exact comparisons with the former string conversion
  for numeric/text fields, NaNs, infinities and empty values. Live viewer checks
  passed for all three starting table modes with 151 cells and a 302-cell batch:
  lazy creation/reuse, custom columns, sorted navigation, checkbox selection,
  tag-filtered list rows, rollback, successful switches and progress cancellation.
  All three original tutorial input hashes remain unchanged.
- **181/181 regression tests passed** in MATLAB R2024b Update 9; Code Analyzer
  found no parse diagnostics in 140 package/test/viewer/pipeline/loader files.
- Eight balanced measurements after warming both versions used 1,510 cells.
  Median session initialization fell from **357 ms to 281 ms**. First-ready
  medians were **2.705 s before / 2.567 s after**, with overlapping ranges;
  navigation observations were approximately **264 ms in both**, constrained by
  the 250 ms polling interval. This is a reduction in initialization work, not
  evidence of a broad startup/navigation speedup. Selected profile results and
  methodology are in `development/benchmarks/viewer-tables-2026-10-26.json`.
- Limits: first opening a deferred table still pays its construction cost. The
  cell list remains eager over the filtered subset, and plots still use the legacy
  rendering loop. PCA and repeated copies of one recording are the measured scope;
  this does not complete the interface or implementation-migration work packages.
- Next: extend edit-preservation guards to explicit reinitialization and
  reference/ground-truth loading. Then return to upstream preparation/remaining
  processing migration, with recovery journaling and broader recording validation
  still outstanding.


### Guarded reinitialization and comparison datasets (2026-10-26)

- Explicit reinitialization now uses current in-memory annotations and embedding,
  preserving dirty tracking, undo history, selection and filters. It refreshes
  preparation without a discard prompt; failures restore the earlier model,
  controls and RNG state. Undo remains usable after success.
- Fixed initialization using missing animal names to blank unrelated text fields;
  the live fixture now verifies labels survive absent animal metadata.
- Routed reference/ground-truth cache reads and selected batches through staged
  loading and rollback. Only the expected named MAT variable is read. Display
  modes are enabled only after successful loading; existing comparison controls
  are reused. Rollback includes comparison axis bounds, menu checks, selected tabs
  and removal of newly created comparison tabs.
- Extracted comparison preparation into `ce.ui.prepareComparisonData` with
  explicit inputs and frozen legacy comparisons. Histogram, smoothing, waveform,
  normalization and class-mapping formulas are unchanged.
- Comparison cache writes now use verified staged replacement as the final
  fallible commit step. Preparation or write failures retain current comparison
  data and primary-session edits. Local reference paths are used directly when
  available; repository/download fallbacks stage and validate transferred files.
- Exploring either comparison as primary data now honours unsaved-change
  confirmation and initialization rollback.
- **186/186 component tests passed** in MATLAB R2024b Update 9. Code Analyzer
  found no parse diagnostics in 142 package/test/viewer/pipeline/loader files.
  New tests cover named caches, identity errors, selected-tab/menu restoration and
  exact legacy comparison preparation, including empty/NaN waveforms.
- Live checks passed in all three initial table modes, using an exact temporary
  viewer copy with 151 cells and a 302-cell batch. They exercised reinitialization
  success/failure and subsequent undo; rendered both overlays; tested comparison
  selection, preparation/write failures, closed progress windows and declined/
  accepted exploration. Missing animal metadata did not erase labels. All
  comparison caches/catalogues were temporary; all three tutorial source hashes
  were unchanged.
- Every comparison-preparation output matched the frozen legacy exactly for
  **151 and 1,510 tutorial-derived cells**, for both reference and ground-truth
  modes. The ground-truth fixture uses a synthetic all-cell classification to
  test preparation, not to validate biological ground truth.
- Limits: post-commit rendering and arbitrary custom callback side effects remain
  outside rollback. The ground-truth catalogue still selects sessions and uses
  its legacy best-effort list cache. Downloads are individually verified, not a
  multi-file transaction. Live database/network services and all custom plots
  remain untested.
- Next: return to upstream sorting/spike preparation and remaining processing
  migration, starting with explicit importer inputs and headless failure behavior.
  Recovery journaling, sorting revision identity and broader recording validation
  remain outstanding; work packages 2–4 are still incomplete.


### Neurosuite/Klustakwik import boundary (2026-10-26)

- Extracted `.clu/.res` and optional `.spk` reading into
  `ce.io.importNeurosuiteSpikes`, with explicit session/path/group/scaling inputs
  and no dialogs, metadata callbacks, database access, cwd/RNG changes or writes.
  The legacy loader delegates this format branch; its other format routing,
  private metadata helpers and output filters remain in place. No caller-sensitive,
  MEX or resource lookup moved with this branch.
- Preserved timestamp conversion, cluster/UID ordering, noise exclusions,
  0.5 ms timestamp deduplication, waveform means/stds and channel indexing.
  Waveforms continue to use all assigned source spikes, as in the legacy code.
- Added explicit checks for missing/malformed sorting files, mismatched lengths,
  waveform framing, channel groups and sample/scaling metadata. Binary handles
  are closed reliably. OriginalClus discovery now inspects its own directory;
  undeclared OriginalClus/source-waveform alignment is rejected before reading.
- Spike cache reads now load only the named variable. Final cache saves use
  verified replacement and propagate errors. Output filtering still follows saving,
  preserving the established full-cache behavior. A failed import retains an
  existing cache; this does not make all legacy preparation effects transactional.
- **199/199 regression tests passed** in MATLAB R2024b Update 9; Code Analyzer
  found no parse diagnostics in 146 package/test/viewer/pipeline/loader files.
  Frozen legacy comparisons matched every imported field, including source
  waveform statistics, singleton units, scaling and group order. Tests also
  exercised malformed inputs, cache preservation/save failures, filters and a
  headless core-metrics run using the imported spikes without writes or figures.
- Tutorial verification loaded a temporary copy of the **151-cell spike cache**;
  every field matched and the copy remained unchanged. All original tutorial
  session/spikes/metrics hashes remained unchanged. Original sorting files are
  absent from that session, so raw import was verified on controlled fixtures,
  not on the tutorial's original sorting output.
- Updated the migration inventory to mark loadSpikes as partially extracted rather
  than fully migrated. The package API can be used explicitly before headless
  processing; automatic raw import during pipeline preflight remains unsupported.
- Next: declare import-stage dependencies and sorting revision identity before
  enabling managed raw import/cache reuse in the pipeline. Migrate the next
  format (Phy) with the same explicit input and reference-comparison discipline.
  Broader source datasets, recovery journaling and the remaining UI/migration
  work packages are still outstanding.

### Managed Neurosuite import and sorting revisions (2026-10-26)

- Added opt-in `spikeImport` options to headless processing. Preflight prepares or
  reuses imported spikes in memory with no writes or interactive fallback. The
  shared source plan resolves the same files/options used by the importer;
  timestamp conversion, deduplication and waveform formulas are unchanged.
- Declared `spike_import` ownership and dependencies. Reuse checks full source
  content, effective metadata/options, implementation, environment and cached
  outputs, retaining generation provenance. The separate
  `basename.spikeImport.cache.mat` is deferred until pipeline persistence;
  the conventional spike cache remains untouched. Source rediscovery/hashes and
  expected cache revision are checked again before writing.
- Managed imports now carry a sorting revision bound to original cell IDs,
  groups, sample rate and timestamps. Processing validates it before interval
  filtering and stores it in metric metadata. Assignment/timestamp source edits
  change the revision; waveform-only/scaling changes invalidate the import cache
  without changing sorting membership identity. This is conservative content
  identity, not proof that biological cells have been matched across sortings.
- Cached metric reuse and annotation application reject differing or one-sided
  missing sorting revisions, including when UIDs/cluIDs happen to match. Batch
  annotation checks use the selected session's revision, and annotation backups
  retain it. Unversioned legacy pairs keep their previous identity checks.
- **215/215 regression tests passed** in MATLAB R2024b Update 9. New coverage
  includes source edits with restored mtimes, waveform/scaling changes, modified
  cache outputs/implementation provenance, new groups, concurrent cache edits,
  dry-run and failed-save preservation, revised/legacy metric conflicts and
  single/batch annotation protection. A fresh synthetic recording successfully
  bootstraps import, raw waveform extraction, waveform/ACG/core metrics and reuse
  without an existing spike or metric cache.
- Code Analyzer found no parse diagnostics in 155 package/test/viewer/pipeline/
  loader files. The temporary tutorial spike-cache smoke check matched every
  field for 151 cells; original session/spikes/metrics hashes remained unchanged.
  The tutorial lacks original sorting files, so managed raw import was tested on
  synthetic recordings rather than that recording's original sorting output.
- Limits: managed import supports Neurosuite/Klustakwik only and remains opt-in.
  Existing unversioned metrics need a separate `saveAs` or explicit full required
  recomputation, with curation reconciled separately. Legacy import paths do not
  acquire managed revisions, and not every viewer whole-file save path checks
  them. Full source hashing has an I/O cost; checks provide neither file locks nor
  a multi-output transaction. Broader raw sorting datasets remain unverified.
- Next: migrate Phy with explicit inputs and frozen reference comparisons, then
  extend managed import support using these contracts. Expand revision checks to
  remaining curation/save routes and address recovery journaling. Work packages
  2–4 remain incomplete; this closes the first format's managed import/revision
  slice, not the full pipeline or persistence modernization.

### Phy import boundary and managed reuse (2026-10-26)

- Extracted the Phy branch from `loadSpikes` into `ce.io.importPhySpikes`, with
  explicit session/path/label options, shared file discovery and no UI, cwd/RNG
  changes or writes. The public loader retains cache/save/filter behavior and
  delegates parsing. No private/MEX/caller-sensitive lookup moved; the existing
  NPY reader and optional `tdfread` remain dependencies, with vendor code intact.
- Preserved label-file precedence and table-order UIDs, case-insensitive labels,
  sample conversion, 0.5 ms deduplication, original spike-row IDs and amplitude
  selection. Frozen comparisons also preserve plugin channel remapping and
  cluster-info precedence, including the legacy `phy_amp = amp + 1` convention
  and plugin shanks surviving a later cluster-info channel override.
- Added explicit errors for malformed/truncated NPY data, invalid/duplicate
  labels, incomplete plugin metadata, missing selected-cell mappings and invalid
  peak channels. Numeric NPY v1.0 is validated before the bundled reader runs;
  other versions/object arrays are outside this boundary. `rez.mat` loads only
  the named `rez` variable, and file handles are closed on failure.
- Extended managed import fingerprints, revision identity and deferred cache
  persistence to Phy. Optional file discovery is rechecked, and amplitude-only
  changes invalidate cache reuse without changing sorting membership. Shank ID
  is bound when supplied; timestamp-only Phy imports retain its absence until
  managed raw waveform extraction supplies channels/groups. A fresh recording
  can now run import, waveform/ACG/core metrics and reuse without old caches.
- Compatibility tightening: Phy `raw_clusters=true` now fails explicitly because
  the old path referenced an undefined timestamp tolerance. Source template
  waveforms are also rejected because Python IDs were used directly as MATLAB
  template indices and scaling/indexing are unvalidated. Use `.dat` waveform
  extraction. Correcting those scientific conventions requires separate work.
- Validation uses controlled synthetic files and frozen legacy results, including
  both cluster-info ID headers, label fallback, channel remapping, malformed
  inputs, public-loader save/filter/failure behavior, managed cache invalidation
  and fresh pipeline reuse. No independent real Phy sorting export is available
  in the supplied tutorial; source-template validation remains outstanding.
- **228/228 regression tests passed** in MATLAB R2024b Update 9, including
  Python-style one-dimensional/big-endian NPY input and cluster ID zero. Code
  Analyzer found no parse diagnostics in 160 files. Every cached tutorial spike
  field matched for 151 cells; original session/spikes/metrics hashes were
  unchanged.
- Next: extend sorting-revision checks to the remaining viewer/curation save
  routes, then implement recovery journaling. Continue other format migrations
  as distinct, reference-tested increments. Work packages 2–4 remain incomplete.

### Viewer save and restore identity checks (2026-10-26)

- Routed ordinary single-session Save, Save As and batch annotation persistence
  through `ce.curation.saveMetricSnapshot`. Existing MAT files require compatible
  cell identities/sorting revisions; batch snapshots also verify session keys and
  order. New exports remain available; existing non-MAT exports require a new
  filename because this boundary cannot verify their identity.
- Replacements now archive the complete previous MAT file with hash verification.
  A backup failure aborts the save, replacing the single-session viewer's former
  best-effort backup behavior. Destination hashes are checked again after staging;
  annotation saves preserve the expected revision from before their file read.
  This is not a lock or conflict detection over the entire editing session.
- Save follows an explicitly loaded filename, clears dirty state only after
  success and persists an empty dirty-cell list. Save As keeps source edits dirty.
  Partial batch saves clear only confirmed sessions. Full-file backups require
  more disk space than the previous annotation-only archives.
- Extracted annotation identity ordering, complete-session snapshots and pure
  restore preparation. Restore checks UID/cluster/revision identity before
  creating a backup or changing viewer state, and maps groups through actual
  batch indices. Count-only legacy backups are rejected rather than guessed.
  Alternate saveAs backups are discoverable in the picker.
- Restore applies through the existing viewer snapshot/rollback boundary. Fixed
  multi-cell history capture so undo restores each cell's own label/region/
  deep-superficial value, instead of repeating the first selected cell's value.
- **240/240 component tests passed** in MATLAB R2024b Update 9; no Code Analyzer
  parse diagnostics in 169 files. Live viewer checks passed on temporary
  151-cell/302-cell copies: Save/Save As conflicts, backup failure, exact backup,
  rejected/successful restore, multi-cell undo, partial batch saves and dirty-color
  preservation. The existing load/reinitialize/comparison rollback smoke also
  passed in table mode 1. Tutorial cached-spike fields and all three original
  session/spikes/metrics file hashes were unchanged.
- Next: harden the two specialized legacy writers (ground-truth subset export and
  manual monosynaptic curation), then implement recovery journaling. Same-sorting
  concurrent editing and the remaining format/UI work are still open; work
  packages 2–4 are not complete.

### Ground-truth and manual monosynaptic save boundaries (2026-10-26)

- Extracted ground-truth subset preparation/export from the viewer. Overlapping
  tags deduplicate cells; source arrays/groups and session-local metadata retain
  identity. Catalog subsets may change only while old cells still belong to the
  same complete source session and declared sorting revision. Existing exports
  get exact backups and checked replacement; cancel/partial failure no longer
  appears to be a successful all-session export.
- Manual connection review now captures both source-file revisions before the
  GUI and checks UID/cluster/shank/positional identities. Managed detections carry
  explicit cell/sorting identity. Versioned metrics reject unversioned detection;
  legacy pairs retain explicit structural identity checks. Nonsequential UIDs are
  mapped to the GUI's positional IDs.
- Separated selection projection, persistence and viewer application. Detection
  arrays cannot change during review. Preserved inhibitory precedence and legacy
  excitatory-only count/histogram rules; retained transmission probabilities are
  subset by pair identity, and unsupported stale probability fields are removed
  for recalculation. Viewer inhibition now clears when the saved selection clears,
  and unrelated annotation edits stay in memory.
- Both MAT replacements are staged and both originals archived before committing.
  A caught second-write failure rolls back the first file only if its new hash is
  still ours. Concurrent edits prevent destructive rollback and report backup
  locations. These checks do not provide crash recovery or a multi-file atomic
  transaction. Exact backup creation is shared with ordinary viewer saves.
- Failed reviews remain in the live viewer for retry. Changed inputs require an
  explicit discard decision before starting a new review; choices are never
  silently rebased. The connection model changes only after persistence succeeds.
  Drafts are not yet persisted across closing/crashing the viewer.
- **253/253 component tests passed** in MATLAB R2024b Update 9; no Code Analyzer
  parse diagnostics in 178 files. Frozen ground-truth projection comparisons,
  revision conflicts, exact backups, injected second-write rollback and refusal
  to overwrite a concurrent edit passed. Live save callbacks passed on a temporary
  151-cell tutorial copy with synthetic connection candidates and stubbed review
  choices. The separate two-unit tutorial pipeline check matched legacy numerics,
  verified invalidation/manual-selection retention and archived previous files.
  All three original tutorial session/spikes/metrics hashes remained unchanged.
- Next: recovery journaling for annotations and pending reviews, including startup
  recovery and identity checks before replay. Same-sorting concurrent annotation
  conflict handling and remaining importer/UI work remain open; work packages
  2–4 are still incomplete.

### Durable annotation and pending-review recovery (2026-10-26)

- Added `ce.curation.recovery` with read-only baseline capture, per-viewer/per-source
  journals, discovery, checked in-memory recovery, retirement and save refresh.
  Drafts live in `<basepath>/.cellexplorer/recovery/`, outside source metric files.
  They contain annotations/identity/dirty UIDs and compact connection selections;
  scientific metrics and CCG arrays are not duplicated.
- Wired checkpoints after completed main-loop callbacks, before Save/session
  replacement, immediately after connection review and at normal exit. The old
  workspace autosave remains, but its pre-edit timing is not used for recovery.
  Unchanged drafts skip rewriting; partial batch errors retain successful state.
- Startup and a File-menu action offer Recover/Later/Discard draft. Recovery checks
  exact source hashes, UID/cluster/sorting identity and loaded baseline annotations
  before transactional application with undo. Pending reviews additionally check
  detection bytes and automatic results. Multiple drafts require choosing one;
  malformed or stale drafts remain on disk for explicit reconciliation.
- Successful saves retire only corresponding owned/accepted drafts. Save As keeps
  source drafts, failed batch sessions retain theirs, and selection discard cleans
  up only after replacement succeeds. Journal replacement/removal checks hashes.
  Review discard does not rebase source hashes. A failed new checkpoint after a
  source save preserves accepted older drafts.
- Added exact previous/staged-file hashes to successful save results. A pending
  review can follow this viewer's own confirmed annotation save only when that
  save replaced its reviewed revision and detection remains unchanged. The review
  can then survive another close/reopen before it is saved. External changes before
  or after the save still reject this transition.
- Recovery covers the last completed checkpoint, not edits inside an unfinished
  callback/review. Read-only/full disks report failures while keeping live edits.
  These are optimistic checks, not a live-instance lock, conflict merge, multi-file
  crash transaction or power-loss guarantee. No original research files were used
  as test write destinations.
- **267/267 component tests passed** in MATLAB R2024b Update 9; no Code Analyzer
  parse diagnostics in 188 files. Live recovery passed across five viewer launches,
  including annotation-only checkpoints, Later, undo, saving annotations before
  a pending review, another recovery and final journal cleanup. Ordinary save/
  restore/partial-batch and specialized-save smoke checks passed. Cached spike
  fields matched for 151 cells; original tutorial session/spikes/metrics hashes
  remained unchanged. Process-kill, power-loss and network-share failures were
  not simulated.
- Next: detect same-sorting annotation conflicts across the whole editing session
  and provide an explicit reconciliation flow. Continue remaining importer and UI
  state-separation work as independent increments; work packages 2–4 remain open.

### Editing-session conflict detection and annotation reconciliation (2026-10-26)

- Ordinary viewer Save, partial batch saves and Save As to a loaded source now
  retain the source revision captured at session opening. A same-sorting change
  blocks the write instead of silently overwriting another user's annotations.
  New connection reviews require that same baseline. Direct scripted annotation
  saves accept an optional expected hash without breaking three-argument callers.
- Capture original disk annotation snapshots alongside normalized viewer recovery
  baselines. Confirmed save receipts advance the expected revision; changes after
  the save are not accidentally adopted. This remains an optimistic check, not a
  filesystem lock or protection against the final check/rename race.
- Added pure three-way merging by session-local UID. Independent scalar edits and
  group memberships combine; differing values and deletion versus editing require
  explicit decisions. Sorting/cluster changes remain nonmergeable identity errors.
- Added File > Reconcile changes from disk, with per-conflict Mine/Disk/Cancel
  choices. It reloads current scientific data, applies combined annotations through
  the viewer rollback boundary, and leaves persistence to a later Save. Checks
  before/after reading, decisions and application reject intervening changes.
  Cancellation preserves old edits/history. Successful reconciliation starts a
  fresh history with undo for the applied annotations; selection/filter state can
  reset, and affected sessions are conservatively marked dirty in full.
- Added explicit pending-review discard so users can reconcile without entering
  another review. Annotation edits survive discard. Prior recovery drafts remain
  until the reconciled state is successfully saved. Merging stale recovery files
  against changed sources is still separate work; this flow handles live edits.
- Fixed an existing theta test's comparison of the shared temporary parent folder
  timestamp. It still verifies the fixture's own directory and contents, while
  ignoring unrelated creation/removal of files in its parent.
- **277/277 component tests passed** in MATLAB R2024b Update 9; no Code Analyzer
  parse diagnostics in 194 files. Live 151-cell and 302-cell checks covered stale
  Save/Save As, conflict cancellation, changes during choices, reconciliation,
  undo and preservation of updated scientific fields. Existing recovery,
  save/restore/partial-batch and specialized-save checks passed. All cached spike
  fields matched; the three original tutorial file hashes remained unchanged.
  Choices were stubbed and races injected deterministically; no filesystem locks,
  physical multi-process race tests or network-share guarantees are claimed.
- Next: extract curation history and edit state from the large viewer into a
  component with explicit operations. Continue remaining importer migration and
  broader recording validation; work packages 2–4 remain incomplete.

### UI-focused review: CellExplorer, NeuroScope2 and session editor (2026-10-26)

The current priority is functionality, performance, robustness and scientific plot
clarity across all three interfaces. This review changes the next-work ordering;
Phy1/Phy2/raw_clusters compatibility remains open in the importer backlog. No
production UI implementation was changed during the review.

Evidence: current source inspection, current rendered screenshots, existing paired
CellExplorer profiles, and isolated MATLAB R2024b checks on temporary copies.
See [observations](benchmarks/ui-review-2026-10-26/observations.json),
[CellExplorer](benchmarks/ui-review-2026-10-26/cellexplorer.png),
[NeuroScope2](benchmarks/ui-review-2026-10-26/neuroscope.png),
[session General](benchmarks/ui-review-2026-10-26/session-general.png), and
[session Extracellular](benchmarks/ui-review-2026-10-26/session-extracellular.png).
The tutorial metadata/metrics supplied the first two views; NeuroScope2 used a
synthetic 16-channel recording. All original session/spikes/metrics hashes remained
unchanged. The full 277-test suite was not rerun for this review. Capture-run
startup observations are not performance benchmarks: they are single trials with
Java code-cache/rendering warnings. Use the earlier balanced profiles only within
their documented limits, and establish fresh baselines before optimization.

#### Findings requiring correction before broader redesign

| Priority | Finding and evidence | Required outcome |
| --- | --- | --- |
| P0 | NeuroScope2 reads with configurable precision but uses two bytes per sample for seeks and duration (`NeuroScope2.m`, `load_ephys_data`, lines 952–981; precision at 5207; duration at 5258). Reproduced: a six-second int32 recording reports twelve seconds; after moving to 0.25 s, the final ramp sample is 1500 instead of 2500. | A typed reader owns bytes/sample, sample indexing, complete reads, EOF and growing-file behavior. Regression fixtures cover int16/int32/single and reject unsupported encodings explicitly. Preserve all scientific unit conversions. |
| P0 | `gui_session` Save calls `readBackFields` and direct `save` without validation (1386, 1441). Typing `not-a-number` into sampling rate saved `NaN` in the temporary session file. Validation is a separate menu action. | Parse and validate a candidate draft before replacing the accepted model or disk file; actionable field errors, checked replacement, backup/revision handling, and preserved edits on failure. |
| P0 | NeuroScope2 closes unrelated file readers with `fclose('all')` (179), reproduced with a sentinel opened before launch. Session switches reset data before successful initialization (7519 onward) and replace file handles without scoped ownership. | Close only owned handles, clean up on errors/switch/exit, and prepare a new session before committing it. A failed load retains the previous data, view, edits and handles. |
| P0 | CellExplorer's recent curation guards are not applied uniformly across the other UIs. NeuroScope2 saves session metadata on normal exit by default (190, 224), and its metric/event save callbacks use generic `saveStruct` (6413, 6421). Session-editor Save uses direct `save`. Generic verified writes do not supply an editing-session revision or curation reconciliation. | Shared persistence contracts appropriate to each file type. Separate viewer preferences from scientific metadata; explicit dirty state; unchanged browsing should not rewrite session metadata. Protect concurrent session, event and cell-metric edits. |
| P1 | Both large viewers delete/recreate plot children during normal updates (`CellExplorer.m` 1530; `NeuroScope2.m` 746). CellExplorer also resets stored zoom state (454) and resamples some >2000-cell overlays on redraw (1648 and similar branches). | Update affected graphics/data only; retain zoom and selection deliberately; keep population sampling stable for the same view. Profile individual paths before claiming gains. |
| P1 | Session-editor numeric arrays use `eval`, including channel coordinates (1243), channel groups (3128) and epochs (3093). Most scalar fields accept `str2double` without finite/range checks. | Explicit parsers supporting documented scalar/list/range syntax, field-level messages, and cross-field validation. Preserve custom metadata fields and legitimate channel-list workflows. |

Additional source-inspection concerns to include in the test matrix:

- `NeuroScope2('session', session)` reads the supplied name/path (84–86), but
  initialization subsequently loads metadata from disk (5146 onward). Verify and
  formalize whether the caller's unsaved struct or the disk session is authoritative.
- The low-frequency display filter downsamples before filtering (1014 onward).
  Review aliasing and edge handling with numerical fixtures as separate scientific
  work; do not hide a formula change in a renderer extraction.
- Slider normalization divides by recording duration minus window duration (155).
  Cover empty/short recordings, equal-duration windows, truncated final samples and
  live acquisition growth. Distinguish load failures from valid empty windows.
- Session-editor OK returns changes without saving, while Save persists and keeps
  the window open; Cancel returns the input struct but cannot undo earlier explicit
  saves/import side effects. Window-close behavior lacks an explicit common contract.
  Button names, dirty state and close decisions should make these distinctions clear.

#### CellExplorer: retain the scientific workflows, simplify review

Functionality:

- Introduce named review layouts for cell classification, recording quality and
  connection review. Keep existing custom plots and shortcuts available.
- Pin a reference cell/session for comparison; show which cells are selected versus
  merely visible, and preview the count/sessions affected by bulk annotation actions.
- Add action/metric search and saved filter presets; expose active filters as a
  compact summary with an obvious reset. Provide explicit missing-data explanations.
- Open NeuroScope2 at the selected cell's session/channel/time interval, with an
  explicit channel-index and time-unit contract.

Performance:

- Separate scientific data, annotation/history state, selection/filter state and
  graphics handles. Extract view-data preparation before changing the renderer.
- Cache population backgrounds by source revision, filters, plotted variables and
  representation; move only the selected-cell overlay during ordinary navigation.
- Reuse scatter/line/image objects and update XData/YData/CData where appropriate.
  Cache invalidation must cover annotation-dependent colors and grouping as well.
- Use deterministic UID-based population sampling and display the sampled/total
  count. Keep full-resolution analysis separate from display simplification.
- Preserve the existing deferred-table improvements. Previous paired measurements
  reduced initialization work (357 to 281 ms); navigation was polling-limited and
  did not demonstrate a meaningful improvement. Do not extrapolate a broad speedup.

Plots and illustrations:

- Label embedding axes specifically (PC1/PC2 and explained variance for PCA), show
  units consistently, and make selected cells identifiable by outline/shape as well
  as color. Respect saved user cell-type palettes.
- Replace crowded vertical epoch text and stacked annotations in firing-rate plots
  with aligned, labeled timeline lanes and hover details. Keep gaps/unknown states
  visibly distinct; expose the displayed time interval.
- Offer density/aggregate views for large populations with explicit counts and
  binning, alongside raw points. Retain spike/waveform detail for the selected cell.
- Share a probe/channel illustration with the other UIs, highlighting the selected
  cell's channel/shank and distinguishing physical coordinates from channel index.

#### NeuroScope2: make time navigation accurate, responsive and legible

Functionality and robustness:

- A recording overview should show the visible window, current epoch, bookmarks and
  edited events. Extend the existing epoch overview rather than adding a competing
  timeline. Provide exact-time jumps and predictable keyboard pan/zoom commands.
- Make event edits undoable and recoverable, with dirty state and checked save
  results. Preserve the active time/channel selection on recoverable failures.
- Show raw/LFP source, precision, sampling rate, filter/reference settings and
  display representation. Clarify which transformations affect analysis versus view.
- Own the binary readers and session replacement boundary independently of figures;
  release only resources belonging to this viewer.

Performance:

- Preserve the existing overlap-reuse and Range/min-max display modes. These are
  already present; the opportunity is better cache boundaries and graphics reuse.
- Cache raw windows, transformed traces and display envelopes separately. Keys
  include file revision/size, channel selection, time range, sampling rate,
  reference/filter parameters and plot representation. Live files need growth-aware
  invalidation. Bound cache memory and cancel superseded work during navigation.
- Update existing trace and overlay handles. Coalesce repeated drag/scroll requests
  so stale windows are not rendered after the user has moved on.
- Extend display reduction according to actual plot pixel width, retaining extrema
  and time alignment. Rendering reduction must never change event detection inputs.
- Profile channel count, window duration, overlays, spectral calculations, filtering
  and file reads separately. Existing built-in benchmark functions are useful
  starting points but need assertions, reproducible fixtures and resource isolation.

Plots and illustrations:

- Make amplitude/time scales and channel identifiers readily visible. The captured
  default view has group colors but lacks on-trace channel numbers and an amplitude
  scale bar; both already exist as options, so improve discoverability/defaults.
- Link trace selection to the probe layout. Use restrained group colors, a consistent
  highlight style and accessible ordered color scales for continuous quantities.
- Give events, spikes, states and behavior separate aligned lanes when needed;
  provide a compact overlay legend and avoid hiding traces under dense annotations.
- Make spectrogram color scale/quantity, frequency axis and processing settings
  explicit. Validate scaling separately before changing existing calculations.

#### Session editor: a validated draft with visual context

Functionality and robustness:

- Edit a draft that preserves unknown/custom fields. Distinguish Apply to caller,
  Save to file and Discard local changes, while retaining the public return-value
  contract for pipeline and viewer callers.
- Reuse `ce.data.validateSession` for required metadata and cross-field checks;
  augment it with precise field locations and editor-friendly messages. Validation
  should identify sample/channel counts, finite rates, group membership, coordinate
  lengths, epoch bounds and missing paths without silently coercing values.
- Show a summary of changes before imports/templates replace existing metadata,
  including source and affected fields. No incidental save merely from inspection.
- Provide a file/path status and explicit target filename, rather than inferring
  save destination from substring comparisons with the current working directory.

Performance and plots:

- The captured editor eagerly creates 14 tables and 158 controls, including hidden
  tabs. Measure tab initialization and large channel-group updates before introducing
  lazy creation; validate the whole model even when controls have not been built.
- Embed a probe preview beside electrode/spike groups: linked row/site selection,
  groups, regions, bad channels, channel IDs and coordinate units. Avoid requiring
  inspection of long coordinate strings or labeling every site at every zoom level.
- Embed an epoch timeline alongside the table, showing ordering, gaps, overlaps and
  recording bounds. Changes should update both views from the same draft model.
- Add compact acquisition summaries (duration, samples, channels, dtype, byte-size
  consistency) and a prioritized validation list that navigates to the relevant field.

#### Shared implementation and acceptance sequence

1. **Correctness and editing contracts.** Fix NeuroScope2 byte indexing, scoped
   readers and failed-load preservation; add session-editor candidate validation and
   guarded saves; close the remaining cross-UI curation save bypasses. Add temporary
   fixtures covering invalid input, canceled dialogs, read-only destinations,
   concurrent changes, EOF/short files and cleanup. Keep original recordings read-only.
2. **Measurable responsiveness.** Establish comparable first-ready, input-to-painted
   response, p50/p95 navigation, handle counts and peak-memory measurements. Use
   151/302 tutorial cells, larger independent recordings when available, and synthetic
   16/128/384-channel traces at multiple rates/durations. Warm runs and startup runs
   are separate; measure actual painting rather than a coarse timer polling interval.
   Candidate target: cached selection updates below 100 ms and ordinary cached pan
   below 150 ms on the documented reference fixture. These are targets, not claims.
3. **Visible workflow/plot improvements.** Deliver shared scale/legend/selection
   conventions, session probe/epoch previews, CellExplorer pinned comparisons and
   clear timeline lanes, and NeuroScope2 visible-window/channel context. Review
   resized/HiDPI views and light/dark/export variants; check for clipped text and
   distinguishable categories without relying only on color.
4. **Reproducible figures and connected workflows.** Extend existing PNG/PDF export
   with consistent sizing/fonts/backgrounds, axis limits, units and an optional
   metadata sidecar containing source revision, selected UIDs/channels, time window,
   filters and display sampling. Export from a view snapshot so export styling does
   not mutate the live axes. Validate selected-cell/session/time handoff between UIs.

Continue within MATLAB's current interfaces while extracting components under
`+ce/+ui`, `+ce/+plotting`, `+ce/+io` and `+ce/+curation`. Do not commit to a framework
rewrite before a representative plotting prototype demonstrates compatibility and
measured benefit. Keep scientific changes separate from UI changes, preserve custom
plot/plugin entry points, and retain explicit file/identity/unit contracts.

### UI implementation: binary readers and validated metadata edits (2026-10-26)

First delivery within UI step 1 (correctness and editing contracts):

- NeuroScope2 now routes raw, LFP, analog and packed-digital windows through
  `ce.io.binaryPrecision`, `binarySampleCount` and `readBinaryWindow`. Offsets are
  zero-based samples multiplied by the declared scalar width and channel count;
  incomplete trailing frames are excluded. Raw precision comes from
  `extracellular.precision`; LFP uses `extracellular.precisionLfp` when supplied,
  otherwise `int16`, independently of raw precision.
- The raw-window cache retains overlap in both navigation directions and avoids
  reads when the window is unchanged. It is bounded to one window and keyed by
  reader/file, precision, channel count, file size and modification time. Growth
  invalidates it. This is display caching, not content-hash provenance; a same-size
  rewrite with an unchanged filesystem timestamp cannot be detected by this key.
- Reader ownership is scoped to the viewer, including exceptional exit. Reloads
  close the previous readers; closing NeuroScope2 no longer calls `fclose('all')`.
  Short recordings bound the window to complete samples, the slider avoids zero
  division, and read failures clear traces and suppress dependent plots.
- `gui_session` parses numeric literals/lists/ranges without `eval`. Missing
  coordinates may use `NaN`; rates, counts and indices may not. Apply and Save
  validate a candidate and preserve the prior draft/typed controls on failure.
  The editor profile reuses `ce.data.validateSession`, permits unsorted recordings,
  and adds precision, optional scalar, coordinate-length and time-series checks.
  Custom fields survive edits. Digital-stream gain metadata may be zero.
- The buttons now distinguish **Apply & Close** (validated return to caller),
  **Save** (disk write), and **Cancel** (restore input values; already saved files
  remain saved). Title-bar close follows Cancel and also restores input parameters.
  Upgrading old metadata through the template no longer immediately saves it.
- Saves retain the explicitly opened filename, use canonical paths, handle picker
  cancellation, and check the revision captured when editing began. Existing
  destinations get an exact-byte backup under `revisions_session/`; replacement is
  staged and its full session value verified before the last revision check.
  These are optimistic checks, not an interprocess filesystem lock.

Verification:

- MATLAB R2024b Update 9: **289 component tests passed**; **204 files** checked
  without parse errors. Binary tests cover all ten scalar precisions, overlap in
  both directions, cache hits/growth, EOF/partial frames and reader ownership.
  Metadata tests cover parsing, unsorted sessions, invalid values/groups/epochs,
  unknown fields, literal matrix/column shapes, relative paths, exact backups,
  revision conflicts and backup failure.
- Opt-in `tests/integration/runUIRobustnessSmoke.m` exercises live callbacks on
  copied tutorial metadata and synthetic recordings. A `uiwait` shim invokes
  callbacks after construction/plotting, avoiding timer/graphics races. All eight
  scenarios passed across isolated runs, including a relative, nonstandard session
  filename. Repeated GUI launches showed Java code-cache warnings and intermittent
  stalls in this installation; run `1:3`, `4:6`, `7` and `8` in separate MATLAB
  processes. These are correctness checks, not UI timing measurements.
- Original tutorial session, spikes and cell-metrics hashes remain unchanged.

Still open within UI step 1: transactional NeuroScope2 session replacement after a
failed reload; explicit dirty/save decisions and revision checks for its metadata,
metrics and event writers; broader import/template draft handling. Its current
save-on-exit preference is unchanged. Filtering/scientific calculations are also
unchanged. Steps 2–4 (response profiling/graphics reuse, probe/epoch previews and
plot styling/export) remain pending; this delivery does not claim speed targets or
a completed visual redesign. CellExplorer's rendering changes have not begun.

### NeuroScope2 layout and feature research (2026-10-26)

Requested focus: make sidebar elements easier for contributors to add and resize,
and identify useful plots/functions beyond the current viewer.

#### Finding: layout sizes have several independent sources

`NeuroScope2.m` uses `uix.GridFlex`, `VBox`, `HBox` and `ScrollingPanel` for its
outer layout, but most section contents still use normalized `Position` vectors.
The General tab sets section `Heights`/`MinimumHeights` and separately assigns a
975-pixel scroll minimum. Data initialization repeats the section-size logic with
another total (`605 + ...`). The analysis tab separately specifies five section
heights and a 510-pixel scrolling minimum. Contributors therefore have to keep
control positions, section dimensions, and tab totals synchronized.

There are also conflicting sidebar minimum widths: the 220-pixel minimum is
immediately replaced with 5 pixels. The lower status/navigation strip has many
fixed-width columns. These need explicit narrow-window behavior, not just changes
to sidebar panel totals.

#### Recommended architecture: sections measured from their rows

Keep the current figure/axes and bundled layout toolbox for the first migration.
Add a small shared layout layer under `+ce/+ui/+layout`, with NeuroScope2 section
builders under `+ce/+ui/+neuroscope`. This is a proposed API, not implemented code.

- A section defines an ID, title and ordered rows. Row types cover labeled fields,
  checkbox/field pairs, button groups, bounded tables, plots and custom content.
  Each exposes its preferred/minimum size, visibility and resize policy.
- Centralize control height, font, label width, padding and spacing policies.
  Measure label text where necessary; account for native widget minimums. Text
  controls retain usable heights while value columns stretch horizontally.
- Derive section height from visible rows, spacing, padding and title/border size;
  derive the scrolling extent from the visible sections. Calculate this in one
  place when rows are added, hidden, expanded or resized. Callers never maintain a
  second total. Uix supplies allocation; the new layer supplies measurement.
- Support collapsible sections and an Advanced group. `uix.BoxPanel` already has
  collapse hooks; the parent must also reclaim the collapsed section's height.
  Preserve state by stable section IDs, not child order. Do not assume `Visible`
  alone removes a layout slot.
- Give tables a bounded viewport and internal scrolling, rather than expanding
  every table to the entire recording's channel/event count. Avoid conflicting
  mouse-wheel behavior between table and sidebar scroll containers.
- Reflow label/field pairs vertically when narrow; define a usable minimum sidebar
  width and a separate collapsed-sidebar mode. Reflow the bottom strip or move
  low-priority status text into a secondary row.
- Separate layout updates from trace recomputation. Resize/reflow should update
  existing handles; adding many rows should trigger one layout pass. Guard against
  resize feedback loops. Lazy construction of optional sections is a later,
  measured optimization, not a prerequisite for this layout change.

A contributor should be able to add a numeric field with its label, units, default,
validation and callback in one section builder. No normalized coordinates or tab
height edits should be required. Start with regular MATLAB functions/structs and a
small set of row builders; avoid inventing a general UI configuration language.

For optional panels, add a registration contract: stable ID/title/order, a
`create(parent, context)` function, preferred-size notification, update hooks and
cleanup. Pass explicit state access/commands to new panels instead of exposing all
nested variables. Keep existing `+analysis_tools` entry points working through an
adapter; those already offer user extensions, but their current inputs expose
`UI`, `ephys` and `data`, and category dispatch is hard-coded.

#### Alternatives and local compatibility checks

MathWorks' [grid layout manager](https://www.mathworks.com/help/matlab/ref/uigridlayout.html)
supports fixed, proportional and content-fit rows/columns. It is a strong option
for a future programmatic `uifigure` UI; App Designer files are not required.
However, the [migration workflow](https://www.mathworks.com/help/matlab/creating_guis/modern-programmatic-app-building.html)
includes controls, callbacks, containers and dialogs. Its documentation also
explains current-figure/current-axes differences. NeuroScope2's implicit graphics
targets, drag/zoom, ROI tools, streaming, keyboard handling, exports and extensions
need representative validation before selecting that migration.

A temporary isolated probe on MATLAB R2024b Update 9 found:

- `uigridlayout` rejected a classic `figure` parent.
- A `uifigure` grid with modern labels/fields and fit sizing was created.
- A legacy `uicontrol` could be parented to that grid, but it had no `Layout`
  property. Constructor success is not proof of compatible grid behavior.
- Existing `uix.VBox`/`HBox`/`ScrollingPanel` containers accepted a central row-size
  calculation: adding four 28-pixel rows changed the derived scroll minimum to
  40, 72, 104 and 136 pixels, including padding/spacing, without separate totals.

This was a feasibility check, not a full responsive-layout implementation or a
performance/HiDPI benchmark. No production UI code changed in this research pass.

The repo bundles GUI Layout Toolbox **2.3.5**. The upstream
[release history](https://www.mathworks.com/matlabcentral/fileexchange/47982-gui-layout-toolbox)
currently lists **2.4.2**, with intervening web-graphics, theme and panel changes.
Evaluate an upgrade independently; upgrading alone will not remove hard-coded
NeuroScope2 geometry, and it affects CellExplorer/gui_session as well.

#### Useful additions, distinguished from existing functions

The viewer already has spectrograms, CSD, RMS inset, instantaneous signal/power/
phase, population rate, waveforms, probe coordinates, an epoch strip and a summary
figure. `+analysis_tools` adds linear/log PSD, channel correlation, temporal offsets,
RMS, CCGs and rasters. These need discoverability and integration improvements;
they should not be presented as wholly missing analyses.

| Priority | Addition or extension | Concrete benefit and scope |
| --- | --- | --- |
| 1 | Recording overview and named bookmarks | Extend the existing epoch strip/summary with a visible-window rectangle, clickable event/state lanes, named bookmarks and a cached multiresolution amplitude/activity overview. Avoid scanning the full raw file on every pan. Navigation history already exists; persistent named bookmarks are the addition. |
| 1 | Channel-quality map | Extend the existing probe view with RMS, clipping fraction, flatline indicators and line-noise measures for an explicitly selected interval. Link site selection to traces and a channel table; show gaps/unknown coordinates rather than inventing physical placement. RMS already exists; integration and additional quality indicators are new. |
| 2 | Event-aligned trace browser | Select events and channels, then show a trial-by-time heatmap, individual/mean traces and event context; allow jumping back to the source event. Report included/excluded events and boundary handling. This complements existing event overlays, rasters and CCGs. |
| 2 | Raw/processed comparison | Linked views of the same samples before/after the selected filter/reference, with units, amplitude scales and processing labels. Explicit channel selection for reference calculations could extend the current median-across-channels option; changing reference math is a separate scientific change. |
| 2 | Linked spectral inspection | Promote existing PSD and spectrogram tools into discoverable panels with shared channel/time selection and consistent quantity/units. A frequency-by-channel/depth heatmap adds a useful view; label channel index when physical depth is unavailable. Audit existing display-scaling dependencies before reusing calculations. |
| Later | Coherence and band-power maps | Add only for a defined scientific workflow, with explicit windows, estimator, reference and channel-pair selection. Keep numerical validation separate from layout refactoring. |

Workflow gaps worth pairing with the layout work: searchable controls/actions,
saved view presets, persistent named bookmarks, undo/redo for event edits, dirty
state and guarded saves, and visible raw/LFP/reference/filter status. Existing
notes, event flags and navigation history should remain supported. Heavy analysis
panels should update on demand or after navigation settles, with cancellation and
stale-result rejection; layout flexibility should not cause more recomputation.

#### First implementation slice and acceptance

Convert the General tab's Extracellular/filter section to the proposed row-based
builder while preserving its handles/callback behavior. Make section measurement
and the scroll extent follow its contents. Add one optional example field through
registration to demonstrate that no parent dimensions need editing. Then migrate
Navigation, Events, Spectrogram and the remaining sections incrementally.

Check add/remove/hide/collapse, reorder by ID, saved preferences, empty/large tables,
long labels, larger fonts, narrow/wide sidebars and repeated resizing. Include
macOS/Windows and HiDPI review when those environments are available. Verify
callbacks still address the same settings, resizing does not recompute traces or
leak handles, and extension failure leaves the core viewer usable. Only then add
new plots, beginning with overview/bookmarks and the channel-quality view.

### NeuroScope2 row-layout pilot implemented (2026-10-26)

The first layout slice from the research proposal is implemented:

- Extracted the Extracellular/filter controls to
  `ce.ui.neuroscope.buildTraceSection`, preserving their existing handle names,
  defaults and callbacks. Its row definitions contain no normalized positions.
- Added `ce.ui.layout.RowSection` for labeled fields and paired controls with
  stable IDs, adding/removing/hiding rows, collapse/expand, font sizing and
  narrow-width reflow. Hiding/collapsing preserves typed values.
- The General tab derives its scrolling extent from actual section requirements;
  the separate 975-pixel initial total and `605 + ...` reload total are removed.
  Metadata-driven table minima remain in place for sections not yet migrated.
- Restored the intended 220-pixel minimum sidebar width by removing the immediately
  following assignment that replaced it with 5 pixels.
- Parent height updates are deferred/coalesced outside the current `uix` redraw.
  Visual verification caught reentrant resizing that could position siblings using
  stale dimensions; the binding now settles pending sizes and disposes its timer
  and listeners on section destruction. Layout changes do not invoke filtering or
  other analysis callbacks.

Contributor instructions and an optional-field example are in
[development/README.md](README.md#adding-neuroscope2-trace-controls-2026-10-26).
No changes to parent dimensions are needed when adding that field. This is a
reusable row API, not yet a complete external panel/plugin registry.

Verification covers extension, hide/remove, collapse, font changes, narrow/wide
layouts, repeated resizing without handle growth, parent scrolling requirements,
callback preservation and timer cleanup. Live smoke scenario 9 uses synthetic
recordings and copied metadata, including real filter and LFP-switch callbacks.
The next sections to migrate are Navigation, Events and Spectrogram. Saved
collapse/layout preferences, the remaining tabs, the lower status strip, and
Windows/HiDPI review remain open; the plots proposed in the research section are
also still pending.

Final verification for this pilot: **296 tests passed** in MATLAB R2024b Update 9;
**210 files** passed parse checks. Scenario 9 passed with original tutorial
metadata unchanged, and its settled view was visually inspected. The synthetic
[layout preview](benchmarks/neuroscope-row-layout-2026-10-26/neuroscope.png) records
the migrated section after exercising filtering and LFP switching. MATLAB emitted
its previously observed Java code-cache warning during GUI checks; no response-time
benchmark or cross-platform rendering claim is made here.

### NeuroScope2 measured sections expanded (2026-10-26)

Navigation, Event controls and Spectrogram now use dedicated row-based builders.
Navigation retains playback/time/amplitude callbacks; events retain their table,
selection, flagging, editing and save callbacks; spectrogram settings retain the
existing calculation and validation. Labeled event counts and frequency fields
make their meaning visible without relying on tooltips. Button groups reflow
vertically when needed, and all three sections support collapse/expand.

All four sidebar tabs now calculate their scrolling minima from section heights,
minimum sizes, spacing and padding. This removes the remaining duplicated tab
height totals. Legacy sections still specify their own individual dimensions;
only the four migrated sections automatically measure their contents.

Next: migrate the remaining analysis controls (CSD, instantaneous metrics,
RMS noise and audio), then spike/state/behavior controls and the lower
status strip. Saved layout preferences and an external section registry remain
follow-ups. The proposed overview/bookmark and probe-quality plots are still
pending. Event persistence and transactional session reload remain separate
robustness work; this increment does not change their behavior.

Verification: **299 component tests passed** and **213 files passed parse checks**
on MATLAB R2024b Update 9/macOS. Live scenario 10 passed with the tutorial session
SHA-256 unchanged across the run. The synthetic
[General](benchmarks/neuroscope-sections-2026-10-26/neuroscope-general.png),
[Events](benchmarks/neuroscope-sections-2026-10-26/neuroscope-events.png) and
[Spectrogram](benchmarks/neuroscope-sections-2026-10-26/neuroscope-spectrogram.png)
captures were visually inspected. Windows/HiDPI review and performance benchmarks
remain pending. MATLAB again emitted its Java code-cache warning during GUI tests.


Navigation follow-up: restored the original compact arrangement at the user's
request, including its 65-pixel panel and stacked central amplitude arrows.
Its builder and existing callbacks remain separate from the main viewer. The
sidebar still derives its total scroll height; Events, Spectrogram and trace
controls retain their measured rows. Navigation no longer collapses or reflows
into separate button rows. The earlier General preview shows the superseded
navigation arrangement. The
[restored navigation preview](benchmarks/neuroscope-sections-2026-10-26/neuroscope-navigation-restored.png)
was visually checked, and live smoke scenario 10 passed again.
The regression run also exposed a timer firing while a sidebar container's child
list and size vectors were temporarily out of sync. SectionBinding now defers
that update until the container finishes registering its children.
It also skips updates while any parent is being deleted: MATLAB can dispatch a
timer after the scrolling panel's internal controls are removed but before the
section destruction listener runs.
Final follow-up verification: 299 component tests passed, plus three consecutive
runs of the ten layout tests, with no layout timer errors in the final run.

### NeuroScope2 Analysis tab migration (2026-10-26)

Completed the remaining Analysis sections: CSD, RMS noise, instantaneous metrics
and audio. Each has a builder in `+ce/+ui/+neuroscope`, measured rows and its own
height binding. The tab now takes its section heights entirely from content;
adding controls no longer requires editing the former 60/100-pixel allocations.
Existing control names, callbacks, defaults and scientific formulas are preserved.
Navigation retains its restored compact layout.

The row API now supports groups of ordinary controls through `addControls`, used
for the Power/Phase/Signal checkboxes. Groups stack when necessary; labeled
channel/frequency fields and gain controls retain their values through resizing
and collapse. No analysis or audio callback runs during layout changes.

Live smoke scenario 11 checks synthetic CSD surfaces, custom RMS filtering and
inset rendering, all three instantaneous plot selections, audio gain/channel
updates while playback is off, and overlay removal. It also exercises optional
fields, narrow/wide sizing and section collapse without changing recording data
or analysis settings. The tutorial session fingerprint was unchanged across the
run. The [Analysis preview](benchmarks/neuroscope-analysis-2026-10-26/neuroscope-analysis.png)
and [CSD preview](benchmarks/neuroscope-analysis-2026-10-26/neuroscope-csd.png) were
visually inspected on MATLAB R2024b Update 9/macOS.

Next: migrate spike/metric controls, then states/behavior and the lower status
strip. Saved layout preferences, an external section registry and the proposed
new overview/probe-quality plots remain follow-ups. This slice preserves the
legacy analysis input validation and audio configuration semantics; output-device
playback, Windows/HiDPI rendering and performance benchmarks remain unverified.

Verification: **300 component tests passed**, **217 files passed parse checks**,
and live scenario 11 passed. No layout-timer errors were reported by the suite.

### NeuroScope2 spike sidebar migration (2026-10-26)

Migrated Spikes, Cell metrics, Cell selection, Population dynamics and Other spike
sorting formats into five builders under `+ce/+ui/+neuroscope`. All their controls
now use measured rows, with collapse and narrow-sidebar reflow. The cell-type
list and cell table retain flexible sizes. The tab derives its scrolling extent
from these combined requirements rather than fixed control-panel heights.

The migration preserves handles, initial enabled states, keyboard callbacks and
scientific routines. Population controls retain their legacy `UI.panel.spikes`
location; selection buttons preserve their callback-dispatch strings. The
population smoothing tooltip now correctly identifies its units as bins.
Navigation retains the original compact arrangement.

Added component coverage for all 27 control callbacks, initial values/enabled
states, repeated reflow, measured heights and preservation of typed filters.
Live scenario 12 uses temporary synthetic spikes/metrics and recording bytes to
exercise rasters, metrics, sorting/grouping, filtering, selection and population
rate. Vendor-format dialogs and waveform/PCA/matrix rendering are not exercised
by this scenario; their callbacks are retained and covered by wiring checks.

Next: states/behavior controls and the lower status strip. Saved layout
preferences, a section registry, new overview/probe-quality plots and the
previously identified validation/persistence work remain follow-ups.

Verification: **301 component tests passed**, **222 files passed parse checks**,
and live scenario 12 passed with the tutorial session fingerprint unchanged.
The [spike/metric preview](benchmarks/neuroscope-spikes-2026-10-26/neuroscope-spikes.png)
and [population/sorting preview](benchmarks/neuroscope-spikes-2026-10-26/neuroscope-population.png)
were visually inspected on MATLAB R2024b Update 9/macOS. No layout-timer errors
were reported. Windows/HiDPI review and performance benchmarking remain pending.

### NeuroScope2 states, behavior and responsive status strip (2026-10-26)

Migrated States and Behavior into measured row builders, preserving file
selection, visibility, state/trial navigation, linearization and below-trace
options. Session refresh now uses their measured heights as well. The original
compact Navigation section remains unchanged.

Replaced the lower fixed-width HBox with `ce.ui.neuroscope.StatusStrip`. It wraps
label/edit pairs, processing information and the recording slider into additional
rows when needed, and grows the allocated lower area through the existing
deferred section binding. Controls retain identity and typed values during
resizing; layout does not invoke their scientific/navigation callbacks. Dynamic
time/scaling labels are measured and the full processing text has a tooltip.
Bindings now also support stacks without a scroller.

Added component checks for status geometry without overlap, parent allocation,
value/callback preservation and cleanup, plus States/Behavior defaults and all
15 active callbacks. Live scenario 13 exercises synthetic state/behavior/trial
loading and navigation, linearized traces, status edits and slider movement.
Its resize check leaves MATLAB's maximized window state before changing the
window dimensions. Scientific routines and persistence behavior are unchanged.

Remaining layout work includes General-tab metadata/channel actions and raw-time-
series controls, plus the standalone full-timeseries action. Saved layout
preferences and an external section registry remain follow-ups, as do the
previously proposed overview/probe-quality plots and input/persistence hardening.

Verification: **303 component tests passed**, **225 files passed parse checks**,
and live scenario 13 passed with the source session fingerprint unchanged.
The [wide preview](benchmarks/neuroscope-behavior-2026-10-26/neuroscope-wide.png)
and [narrow preview](benchmarks/neuroscope-behavior-2026-10-26/neuroscope-narrow.png)
were visually inspected on MATLAB R2024b Update 9/macOS. No layout-timer errors
were reported. Windows/HiDPI rendering and performance benchmarks remain pending.

### NeuroScope2 General actions and time-series migration (2026-10-26)

Moved channel selection, tag actions, notes, raw time-series controls and the
full-time-series plot action into five measured builders. Added `addTextArea` for
multiline edits with a font-aware line-count minimum. The raw recording table now
fills its own panel and its actions occupy a separate measured section; the
former fixed 80/20 split is removed. Initial and session-refresh minima include
all measured sections. Existing action strings and callback handles are preserved.

This completes the planned migration of ordinary sidebar control groups. The
original Navigation arrangement remains intentional; tables, lists and epoch/probe
axes still use flexible space, and standalone dialogs retain their own layouts.

Live scenario 14 covers group/channel selection, scripted tag dialogs, notes,
opening/canceling both metadata editors, raw analog traces and a full time-series
figure. It caught an existing keyboard callback failure: `E` called the event
loader without a row; inspection also found `T` called a nonexistent function.
Both now use the corresponding table callback to toggle the selected dataset,
with a first-row fallback and an empty-list no-op. The live test exercises both
shortcuts on and off. No scientific formulas or persistence routines changed.

Next: saved collapse/layout preferences and a contributor-facing section registry,
then the proposed overview/bookmark and probe-quality views. Input validation,
transactional reload and guarded event/session persistence remain separate
robustness work. Cross-platform rendering and performance measurements remain open.

Verification: **304 component tests passed**, **230 files passed parse checks**,
and live scenario 14 passed with the source session fingerprint unchanged.
The [General preview](benchmarks/neuroscope-general-2026-10-26/neuroscope-general.png)
and [time-series preview](benchmarks/neuroscope-general-2026-10-26/neuroscope-timeseries.png)
were visually inspected on MATLAB R2024b Update 9/macOS. Final runs reported no
layout-timer or keyboard callback errors. Windows/HiDPI rendering and measured
performance remain unverified.


### Event browser height regression and Retina diagnosis (2026-10-26)

Restored a useful event-table minimum after the measured sidebar sections exposed
an old file-count bug. The refresh path incorrectly checked for `timeSeries`
instead of `events`, often reducing the table allocation to 50 pixels. Initial
and refreshed layouts now reserve at least 180 pixels, growing with the number
of detected event files independently of time-series metadata.

Visual verification also exposed stale child positions after a scroll-extent
shrink. Section bindings now reserve the new extent before applying child
allocations, so the final redraw uses the new stack height. Added a component
regression for repeated narrow/wide resizing and a live viewport-bound assertion.
The [Java 11 preview](benchmarks/neuroscope-events-2026-10-26/neuroscope-events-java11.png)
was inspected with all nine event-file rows and the table header visible.

Opt-in scenario 15 exercises nine event files without time-series metadata,
narrow sidebar widths, and an empty browser after metadata refresh. Scenario 14
also verifies the single-file minimum. Both scenarios passed on installed
Corretto 11.0.25 with the tutorial metadata fingerprint unchanged; all recording
and event writes were temporary. Scenario 15 was repeated successfully after the
update-order fix. The final required component suite passed all 305 tests on the
default Java 8 runtime (which emitted a code-cache-full warning).

Local diagnostics found native ARM MATLAB R2024b Update 9 using Corretto 8 on
macOS 26.5.2. This matches the configuration implicated by MathWorks Support in
its [blurry GUI report](https://www.mathworks.com/matlabcentral/answers/2180229-after-updating-to-macos-tahoe-my-matlab-2024b-text-in-gui-becomes-super-blurry).
Java 11 was tested with a process-local `MATLAB_JAVA` override; persistent MATLAB
settings and the user's running session were not changed. The contributor guide
records the `jenv` command for selecting the already-installed Java 11 runtime.
The live tests verify viewer operation with that runtime; final appearance in
the user's interactive desktop should be checked after restarting MATLAB.

A failed diagnostic capture/cleanup run also produced a native MATLAB graphics
crash; the later isolated resize/capture run completed successfully. These checks
are not a comprehensive validation of Java 11 across MATLAB tools and plugins.


### Section-header collapse interaction (2026-10-26)

Fixed the measured section's title/triangle callback to toggle `Minimized` before
recalculating its height. The previous callback only refreshed the layout, so
programmatic collapse worked while a user's click did nothing. Added a regression
that invokes the actual header callback twice and checks collapsed/expanded
allocation and preservation of an unsaved edit.

Interaction boundaries: measured sections with title triangles collapse; the
original Navigation panel and plain table panels do not. Sidebar width remains
draggable. Table heights currently follow automatic allocations and minima;
manual height handles and saved user sizes remain follow-up work. Keep measured
control sections automatic when adding table resizing.

Verification: the required MATLAB suite passed all **306 component tests**,
including the header-callback regression. No new live viewer smoke was run for
this callback-only change.


### User-adjustable table heights (2026-10-26)

Added independent resize strips below the General channel tabs, channel tags and
raw time-series table; the Spikes cell-type and cell lists; and the Other event
and processed time-series tables. `ResizablePanel` uses the existing measured
section binding, so dragging grows/shrinks the scroll extent without changing
control-section heights. A context-menu action restores automatic height.

Heights persist as personal preferences under MATLAB's preference directory,
separate from session metadata. The viewer reads validated sizes on construction,
updates data-derived defaults on refresh, and retains explicit user sizes. Writes
occur on drag release and use staged replacement; failed writes warn while keeping
the current height. Unsupported preference files are preserved. The optional
`layoutPreferencesFile` input supports isolated tests and alternate preference
locations. Simultaneous cross-process preference writes are not locked.

Added component coverage for real grip callback entry, drag/release persistence,
reset, bounds, neighbor/draft preservation, cleanup during dragging and invalid
preferences. Live scenario 16 invokes the grip callback, checks collapse/reopen and
metadata refresh, and runs twice to verify saved heights survive viewer reopening.
Remaining layout work includes saved collapse state and the external section
registry; table height persistence is implemented.

Verification: **309 component tests passed**. Live scenarios 14 and 15 passed,
and scenario 16 passed twice with a populated event list and a shared temporary
preference file. The source session fingerprint remained unchanged. The final
[resized event table preview](benchmarks/neuroscope-table-resize-2026-10-26/neuroscope-resized-events.png)
was visually inspected on MATLAB R2024b Update 9/Java 11/macOS. Native pointer
events could race an artificial drag; the synthetic drag portion now hides its
figure briefly, then restores it for geometry checks and capture. The focused
component tests passed again after this test isolation change. These are callback
checks; a physical mouse/trackpad drag and other platforms remain manual checks.


### Saved collapse states and sidebar registry (2026-10-26)

Implemented persistence for all 19 measured built-in control sections and for
registered extensions. `CollapsedChanged` separates intentional state changes
from height changes caused by reflow. Personal layout reads accept the previous
v1 table-only file; writes merge table heights and collapse states before staged
replacement. Restoring state does not write preferences or invoke scientific
callbacks. Invalid/unreadable files and save failures warn without discarding
visible state or replacing unsupported files.

Added `SidebarRegistry` with stable IDs, binding ownership, saved collapse state,
append/remove/get operations and destruction cleanup. The optional
`sidebarExtensions` argument accepts `{struct('id',...,'tab',...,'build',...)}`.
Factories receive a parent and read-only context getters for current session/time,
and return a measured section. Duplicate IDs/unknown tabs fail before building;
failed builders have newly added direct children removed. Existing construction
order remains unchanged. Refresh no longer overwrites sidebar sizes with
fixed-length vectors, allowing extensions to survive metadata/session reload.

This completes the saved-layout and initial external-registry steps. Future UI
work returns to the proposed recording overview/bookmark and probe-quality views,
with input validation and transactional persistence as separate work. Extension
reordering and arbitrary third-party side-effect rollback are outside this change.

Live scenario 17 passed twice with a real added section, unsaved draft preservation,
metadata refresh, remembered table height and both built-in/custom collapse state.
The source session fingerprint was unchanged. The
[saved-collapse preview](benchmarks/neuroscope-sidebar-registry-2026-10-26/neuroscope-saved-collapse.png)
was inspected on MATLAB R2024b Update 9/Java 11/macOS.

Final verification: **313 component tests passed**, live scenario 14 passed, and
scenario 16 passed twice after the registry integration. Together with the repeated
scenario 17, these cover existing actions, table sizing, collapse persistence and
an external section across refresh/reopening. All source-session fingerprints
remained unchanged. Tests exercised callbacks and temporary synthetic data; physical
mouse gestures, other platforms and full scientific pipeline validation are separate.


### Recording overview and named bookmarks, first slice (2026-10-26)

Extended the existing epoch strip with an orange visible-window rectangle, time
labels and clickable purple bookmark markers. Window/cursor handles are updated
in place during navigation and recreated after metadata refresh clears the axes.
Added a registered Bookmarks section below the strip with named add, rename,
remove, previous/next/go-to and reload actions. The original compact Navigation
controls and epoch/event navigation behavior remain in place.

Personal bookmarks are keyed by canonical recording path plus basename and stored
beside layout preferences, outside research/session files. Names/positions and
stored identity are validated. Writes use staged replacement and last-read
fingerprint checks; stale writers and failed saves retain existing data. This is
not a cross-process lock. Moving a recording changes its bookmark identity. A
bookmark outside a shortened recording remains listed but cannot navigate outside
its duration. Name drafts survive metadata refresh; ordinary typing does not invoke
viewer shortcuts. No numerical processing or full-recording scan was introduced.

This completes the visible-window and persistent named-position portion of the
overview proposal. Dedicated event/state lanes and the cached multiresolution
amplitude/activity summary are still pending; this is not the whole overview/QC
roadmap. Probe-quality views remain a later, separately validated addition.

Verification: **317 component tests passed**. Live scenario 14 passed; scenario 13
passed after replacing its implicit maximized-window assumption with explicit wide
and narrow dimensions. The focused bookmark tests passed again after final overview
styling, and scenario 18 passed twice with a shared temporary bookmark directory.
The source-session fingerprint remained unchanged in every successful live check.
The [overview/bookmark preview](benchmarks/neuroscope-bookmarks-2026-10-26/neuroscope-overview-bookmarks.png)
was visually inspected on MATLAB R2024b Update 9/Java 11/macOS. Checks exercised
callbacks and marker navigation methods; physical gestures and other platforms
remain manual checks. No full scientific pipeline or large-recording performance
benchmark was run for this UI addition.


### NeuroScope2 UI stabilization checkpoint (2026-10-26)

Reviewed the measured sidebar, persistent layout, extension registry and bookmark
work before starting another feature. Fixed six edge cases:

- Clicking a table resize grip with less than three pixels of pointer movement
  keeps automatic sizing and does not save an accidental manual height.
- Removing the last registered section releases its scrolling space.
- Deleting either overview window or cursor independently recreates only the
  missing graphic, avoiding duplicate cursors and invalid-handle errors.
- Bookmark files with unsupported entry fields are rejected on load without
  overwriting their bytes, rather than failing later during an add operation.
- Previous/Next follows saved bookmark times when multiple positions near the
  recording end share a clamped viewing window. Manual navigation elsewhere uses
  the new viewing time as its reference.
- Go to preserves the selected bookmark name when two names share a timestamp.

Four new component regressions were run against the preceding implementation and
failed before the fixes. Added a fifth component regression for end-of-recording
neighbor selection. Live scenario 19 exercises the actual viewer callbacks at the
recording end, stale-writer rejection with draft/file preservation, reload/retry,
and names sharing a timestamp. The shared-time selection assertion also failed
before its targeted callback fix.

This checkpoint does not complete the broader modernization plan. Next work is
the dedicated event/state overview lanes, followed by a separately benchmarked
cached recording summary. Probe-quality views, broader CellExplorer rendering
work, session-editor previews and the remaining package migrations remain open.

Verification: **322 component tests passed**, including all 16 tests in the three
focused regression files. Live scenarios 16 and 17 passed; after the shared-time
callback fix, scenario 19 passed and scenario 18 passed twice. Source-session
fingerprints remained unchanged in all successful live runs. Code Analyzer checked
all 37 modified/new MATLAB files and reported no parse errors; existing advisory
messages remain. `git diff --check` passed. Validation used MATLAB R2024b Update 9,
Java 11 and macOS with temporary synthetic recordings and copied tutorial metadata.
Physical gestures, other platforms, large-recording performance and full scientific
pipeline validation remain separate checks.


### Event/state lanes in the recording overview (2026-10-27)

Added labeled lanes below the existing epoch strip for visible event datasets,
manual additions, flagged events and state categories. Bars navigate to original
event times or state onsets. The window highlight spans the lanes, and measured
panel height follows their count. Event/state toggles, annotation edits and
metadata refresh update the lanes without changing navigation controls or table
height preferences. Empty gaps remain visible for explicit state intervals;
state colors follow the trace colormap, including its preview/restore actions.

New `overviewLanes` and `overviewGeometry` helpers separate annotation extraction
and bounded display geometry from UI callbacks. The overview reads already-loaded
data; it does not scan the recording. Invalid and out-of-range rows are filtered
for display without source mutation. More than 1,024 intervals in a row use 1,024
occupancy bins (marked `~`), limiting that row to 4,096 vertices. Dense display may
merge sub-bin gaps, while navigation retains original timestamps. Ordinary pans
reuse lane handles and geometry. The component regression includes 100,001 events.

Visual review exposed a sidebar reflow defect: narrowing from 330 to 240 pixels
could leave Bookmarks at 214 pixels despite a requested height of 338. The uix
height arrays were correct, but an enclosing redraw had overwritten child geometry;
equal assignments subsequently skipped redraw through `AbortSet`. `SectionBinding`
now reapplies the existing content order only when actual height differs from the
requested height, forcing geometry to catch up through the public container API.
A subsequent deferred pass verifies the result outside the enclosing redraw.
A component regression checks restored geometry/order/drafts, and scenario 20
checks the neighboring bookmark panel after deferred reflow and before capture.

This completes the initial clickable event/state lane slice. Cached amplitude/
activity summaries, richer hover details, probe-quality views and broader
CellExplorer/session-editor improvements remain open. No numerical processing
formulas or research files were changed.

Final verification: **329 component tests passed**. Live scenario 20 passed after
the deferred geometry repair, including the neighboring-panel height assertions.
Existing scenarios 14, 16 and 17 passed, and scenario 18 passed twice. All successful
live checks preserved the tutorial source-session fingerprint. Code Analyzer checked
all eight changed/new MATLAB files with no parse errors; advisory messages remain.
`git diff --check` passed. The [330-pixel preview](benchmarks/neuroscope-overview-lanes-2026-10-27/neuroscope-overview-lanes-330.png)
and [240-pixel preview](benchmarks/neuroscope-overview-lanes-2026-10-27/neuroscope-overview-lanes-240.png)
were visually inspected on MATLAB R2024b Update 9/Java 11/macOS. Tests exercised
callbacks and navigation methods with temporary synthetic data. Physical pointer
gestures, other platforms, large-recording throughput and full scientific pipeline
validation remain separate checks.


### Cached signal and population-activity overview (2026-10-27)

Implemented the initial cached recording-summary slice. A measured General-tab
section offers LFP/raw selection, explicit build/rebuild, cancellation, progress
and display visibility. Signal rows show all-channel RMS and absolute peak amplitude
in physical units; loaded spikes add total population spikes/second. Rows share
the existing overview's time axis, visible-window highlight and navigation.

Processing is isolated in `ce.processing.RecordingSummaryBuilder` and
`spikeActivitySummary`; personal cache identity/persistence lives in `ce.io`.
The UI schedules bounded signal reads between callbacks and cancels on source,
session or owner changes. Initial builds are explicit; reopening uses a matching
cache. The first implementation stores six resolutions for a sufficiently long
recording and renders at most 512 bins. Counts weight the RMS aggregation, while
maximum absolute peaks retain brief extremes. Nonfinite values are excluded and
empty bins remain gaps. Raster filters do not alter the all-unit spike summary.

Cache invalidation uses path, size, modification time and interpretation parameters,
with checks during processing and cache load/save. The cache itself is checksummed
and staged before replacement. Source files are read-only. Size/mtime-preserving
rewrites require explicit rebuilding; continuous acquisition and cross-process
locking are outside this implementation. Spike summaries are retained in memory,
while signal pyramids persist beside personal layout preferences.

This completes the first signal/activity-summary implementation alongside the
previous event/state lanes. Probe-quality views, richer hover details, broader
CellExplorer rendering work and session-editor previews remain follow-up work.

Validation: **338 component tests passed**, with all nine summary tests repeated
after the final cache-consistency and bounded-work scheduler changes. Live scenario
21 passed with real timers; existing scenarios 14 and 20 passed, and scenario 18
passed twice. Code Analyzer checked 11 modified/new MATLAB files with no parse
errors. `git diff --check` passed. The [wide](benchmarks/neuroscope-signal-summary-2026-10-27/neuroscope-signal-summary-330.png)
and [narrow](benchmarks/neuroscope-signal-summary-2026-10-27/neuroscope-signal-summary-240.png)
previews were visually inspected on MATLAB R2024b Update 9/Java 11/macOS.

A read-only benchmark of the supplied 3.89 GB, 128-channel tutorial LFP took 7.83 s
for direct computation and 16.53 s through the timer scheduler. The 140 KB cache
loaded in a median 16.75 ms over five reads. The scheduler batches bounded reads
within roughly 25 ms of work before yielding. A direct first-bin numerical reference,
source size/mtime checks and session fingerprint checks passed. The
[benchmark JSON](benchmarks/neuroscope-signal-summary-2026-10-27/benchmark.json)
contains the full measurements. Timings reflect local repeated reads; the timer
benchmark uses a hidden owner figure without full-viewer rendering. Physical
gestures, other platforms and full scientific pipeline validation remain separate.

### Current-window channel-quality table and probe map (2026-10-27)

Implemented the next NeuroScope2 inspection slice under **Analysis > Channel
quality**. An independently resizable window shows all physical channels with
RMS, peak-to-peak range, missing-sample percentage, finite-signal status and trace
visibility. Sorting and map coloring are independent. Table and probe selections
highlight the selected channel in orange, retaining its 1-based identity through
sorting and navigation. The map uses session coordinates, reports incomplete
placement and moves below the table at narrow widths.

`ce.processing.channelQuality` operates on already-loaded physical samples, before
viewer filtering or display scaling, and bounds scratch storage to one channel.
RMS includes DC; nonfinite samples are counted separately and excluded from
amplitude measurements. Constant means at least two equal finite samples, not an
automatic bad-channel classification. No recording-wide scan or quality file is
created. The UI caches measurements by loaded source, sample interval and
interpretation parameters, including forced reloads. Owner deletion closes the
window; metadata refresh invalidates its state. Hidden channels stay hidden.

Integration also corrects downsampled trace highlighting in multiple columns.
The full regression run exposed stale flexible-sibling positions after scroll
extent changes; section bindings now check sibling bounds as well as the measured
section's own height. Bindings defer while row/title controls are being updated,
preventing timer-driven resizes during font changes.

Validation: **344 component tests passed**. Live scenarios **22, 11 and 21** passed,
covering channel measurements/selection, navigation, source switching, multiple
columns, No traces, metadata refresh, cleanup, Analysis section collapse/reflow and
existing recording-summary behavior. Wide and narrow quality previews were
visually inspected. All fixture writes were temporary and tutorial session
metadata remained unchanged. Physical gestures, other MATLAB/platform versions
and complete scientific pipeline validation remain separate checks.

This completes the initial channel-quality view. The next planned UI focus is
CellExplorer rendering and selection performance, followed by session-editor
previews and validation. Recording-wide channel classification and automatic
bad-channel tagging are outside this slice.

Final verification repeated all five quality tests and live scenario 22 after the
window-lifecycle, map-scaling and unchanged-window redraw refinements. Ten modified
MATLAB files passed the parse-error check; `git diff --check` passed. The real
128-channel tutorial LFP matched direct RMS/range references for 1- and 10-second
windows, with median calculation times of 2.04 and 17.52 ms. Cached, unchanged UI
refresh took 0.17–0.22 ms; a new window still incurs MATLAB table/plot rendering
(160–391 ms in this standalone hidden-view benchmark). Disk reads and full-viewer
navigation are excluded from these timings. Source size/mtime and session-file
fingerprints were unchanged. See the
[benchmark](benchmarks/neuroscope-channel-quality-2026-10-27/benchmark.json) and
[tutorial preview](benchmarks/neuroscope-channel-quality-2026-10-27/tutorial-channel-quality.png).

### CellExplorer population rendering and selection (2026-10-27)

Implemented the first CellExplorer renderer slice. Standard 2-D population
backgrounds and density curves, the cell-type separation plot, and the embedding
population now survive ordinary cell navigation. The selected-cell cross updates
in place; connection lines are refreshed inside a separate graphics layer using
the existing connection calculations and drawing order.

The new `ce.ui.PopulationViewCache` compares exact display inputs rather than
counts: metric values, UID/batch identity, visible indices, group membership,
colors, annotation groups, preferences, labels and axis settings. Changing filters,
classification, plotted metrics or representation invalidates the background.
Initialization resets the caches. Missing/replaced graphics trigger the normal
renderer; navigation removes transient hover graphics and restores plot limits.
Each panel retains only its current background. Scientific data and curation
remain in their established owners.

Reference/ground-truth comparison rendering for the first two panels and the
custom 3-D/raincloud modes keep their previous paths. Cell-specific and custom
extension plots still redraw normally. This milestone does not complete all
CellExplorer rendering work or claim a sub-100-ms end-to-end interface.

Validation: **348 component tests passed**, including four cache ownership,
invalidation and transient-graphics tests. Paired 151-cell runs against commit
`8781c01` matched all 12 population-render snapshots through navigation, log-scale
changes, reclassification, filters, metric changes and missing-graphics recovery.
Median navigation including drawing decreased from **348 ms to 215 ms** in that
fixture; displayed processing time decreased from **239 ms to 106 ms**. The
existing tutorial viewer-load smoke also passed its table, sorted selection,
filter, reload, comparison, replacement and rollback checks. Source metric-file
fingerprints remained unchanged; edits and recovery files were temporary.

The 1,510-cell repeated-session fixture also matched all 12 snapshots. Median
navigation decreased from **317 ms to 251 ms**, with displayed processing time
decreasing from **208 ms to 133 ms**. Its ten copies had distinct temporary
save/recovery destinations. The smaller benchmark ran previous/current and the
larger current/previous, each measuring five advances with `drawnow` and excluding
startup from navigation timings. These are local MATLAB R2024b Update 9/Java 11/
macOS measurements, not independent scientific recordings or a cross-platform
performance claim. Four changed/new MATLAB files passed the parse-error check;
`git diff --check` passed. See the
[benchmark](benchmarks/cellexplorer-population-cache-2026-10-27/benchmark.json) and
[preview](benchmarks/cellexplorer-population-cache-2026-10-27/preview.png).

Further renderer work can target the remaining single-cell/custom plots and
comparison backgrounds. The next planned cross-UI slice remains session-editor
previews and validation.

### Session editor draft previews and validation (2026-10-27)

Implemented the initial **Preview & checks** page, also accessible through the
existing validation menu. The lazy `ce.ui.SessionPreview` shows acquisition
metadata, the resolved Save target, group-colored channel coordinates, an epoch
timeline and a clickable issue table. Probe and epoch selections navigate to the
matching editor row; issue selection opens the relevant field. Physical channel
IDs survive missing coordinates. The probe explicitly labels its independent
x/y scales, and the timeline marks overlaps and the declared duration.

`ce.data.sessionPreview` combines existing validation with advisory cross-field
and file-size checks, without reading binary samples. The editor reads current
controls into a temporary draft and restores working metadata before rendering.
Invalid text clears stale plots and reports its field. Typed edits and custom
fields survive review; existing Save/Apply/Cancel semantics and validation rules
are preserved. Preview and Save share the same target resolver, including an
explicitly opened nonstandard filename. Refresh is explicit or on page entry;
there is no background scan or automatic save.

Validation: **352 component tests passed**. Live scenarios **23, 1, 2 and 3** passed
preview/navigation, preservation and existing persistence checks. The 11 focused
preview/editor tests and scenario 23 passed again after final refinements. Six
MATLAB files passed the parse-error check. Default and enlarged editor previews
and the standalone tutorial preview were visually inspected. All fixture writes
were temporary; source metadata fingerprints and raw-file size/mtime were unchanged.

The supplied tutorial displayed 128 channel positions and three epochs. Five
model evaluations had a **14.7 ms** median; initial standalone hidden rendering
including drawing took **392 ms**. File-size inspection found 243,000,720 frames
against 243,001,000 declared samples. Direct stored-metadata validation also found
the duration stored as text (`'12150'`); existing editor readback parses that value
as numeric. Neither finding was corrected in the source. These local MATLAB
R2024b Update 9/Java 11/macOS timings exclude editor startup and recording reads.
See the [benchmark](benchmarks/session-preview-2026-10-27/benchmark.json),
[default editor preview](benchmarks/session-preview-2026-10-27/preview-session-preview-780.png)
and [tutorial preview](benchmarks/session-preview-2026-10-27/tutorial-preview.png).
Physical gestures, other platforms and complete scientific pipeline validation
remain separate checks.

This completes the initial session-editor preview slice, not the overall UI
modernization. Follow-up work includes region/bad-channel overlays and clearer
import/template differences before applying changes. Remaining CellExplorer
single-cell/custom renderers and comparison backgrounds also remain open.

### Session preview region and bad-channel overlays (2026-10-27)

Implemented region/tag selection in the probe preview and a persistent optional
red-ring overlay for `channelTags.Bad`. Explicit physical channel assignments and
electrode-group assignments are combined without discarding overlapping region
memberships. Unknown coordinates remain unplaced and are counted explicitly.
Malformed metadata remains visible in validation; invalid indices never index
the plot. Clicking a highlighted site or Bad ring selects the corresponding
region/tag editor row. Selection survives refresh by annotation path, rather than
by dropdown index. The existing group views remain available.

Validation: **355 component tests passed**, including three new annotation tests.
Live scenarios **23, 1, 2 and 3** passed map navigation, overlay state, draft/custom
field preservation and existing persistence behavior. Five modified MATLAB files
passed the parse check; `git diff --check` passed. The [default-size overlay](benchmarks/session-preview-2026-10-27/overlay-780.png)
and [enlarged overlay](benchmarks/session-preview-2026-10-27/overlay-980.png)
were visually inspected. Fixtures were temporary and tutorial metadata remained
unchanged. Verification used MATLAB R2024b Update 9/Java 11/macOS; other platforms,
physical gestures and full scientific pipeline validation remain separate.

The next slice is staged import/template review. Inspection found that
`loadSessionTemplate` currently takes its general-field values from the current
session rather than the selected template, and uses an unconditional `rmfield`
list. Address that bug together with explicit overwrite behavior, a comparison
against current unsaved edits, preservation of session identity/custom fields,
and cancellation/failure tests. Imported candidates should be reviewed before
changing the draft, with saving still an explicit editor action. Startup template
creation and menu-driven imports need separate coverage. This change does not yet
alter those import paths.

### Staged imports and cross-interface bug review (2026-10-27)

Implemented the next editor slice and reviewed all three interfaces. The
[detailed review](ui-bug-review-2026-10-27.md) separates implemented corrections
from remaining source-confirmed issues and areas requiring further reproduction.
It records triggers, consequences, evidence and the next implementation order.

Session imports now compare an independently built, validated candidate against
the current unsaved draft. Apply updates the draft; Cancel/close/failure preserve
metadata and controls. The wrapper restores the working directory even when an
importer changes it. MAT template overlays now read the selected general fields,
preserve omitted/custom fields and protect recording identity/provenance/duration.
Corrected picker cancellation, XML file filtering, multiple-rez selection,
external raw-file paths and the unreachable KiloSort channel-map branch. Epoch
recording imports now derive durations from the declared precision rather than
assuming two bytes/sample; incomplete/missing files reject the candidate.

CellExplorer now rejects fractional GoTo indices and invalid bins/marker sizes,
uses literal group index parsing and guards an absent optional group-dialog
control. Both viewers use shared filter parsing with complete chained-OR unions,
safe scalar metric comparisons and invalid-expression rollback. NeuroScope2 keeps
zero-match subsets empty, rejects invalid event/state/trial indices, validates
population-rate fields together and prepares trace filters before changing active
settings. Saved window-duration bounds now use the intended finite range.

**Remaining priority:** NeuroScope2 still saves metadata automatically on exit,
its scientific save paths lack editing-session revision checks, and failed session
switches can discard the current state. Those issues need dirty-state/close
semantics, guarded persistence and candidate initialization. Spike/metric identity
mapping, remaining subdialog transactions and analysis controls also remain open.
The review does not mark the UI modernization or scientific filter validation
complete.

Validation: **362 component tests passed**. All **24 live GUI scenarios** passed
across isolated runs, and CellExplorer's 151/302-cell load/comparison/rollback
smoke passed with the new filter, numeric-input and group-dialog checks. **14
MATLAB files** passed parse checks; `git diff --check` passed. The import-review
dialog was visually inspected. Fixtures now have per-scenario directories to
prevent generated stream/event files contaminating later cases; the synthetic
table drag no longer depends on the live desktop pointer, and the CellExplorer
smoke guards its timer callback against reentry. See the detailed review for the
initial interrupted/failed runs and their limits.

During the final sweep, the source fingerprint detected an external change to
the tutorial metadata. The user confirmed active use of that session. Their file
was left untouched; scenarios 21–24 were repeated using a frozen temporary metadata
copy and passed its integrity check. No whole-turn unchanged-source claim is made.
Verification used MATLAB R2024b Update 9/Java 11/macOS. Hardware, other platforms,
physical pointer gestures, all acquisition formats and full scientific-pipeline
validation remain separate.

### Live channel activity inset — 27 October 2026

Implemented the requested current-window activity map in NeuroScope2's upper-right
trace area. The user's selected default is detected spike-band activity on every
physical channel. Analysis → Channel quality now offers the opt-in overlay,
six measures, threshold control, color-scale lock and selected-channel handoff
to theta/instantaneous and spectrogram views. Probe sites and the original RMS
inset select the same physical channel as the channel-quality window and trace
highlight. Resize/navigation reuse the overlay graphics; unchanged windows reuse
measurements. Missing coordinates preserve channel identity, and unavailable
measurements appear gray rather than as zero activity.

The numerical component defines negative 300–3000 Hz threshold-entry crossings
(default magnitude 50 µV), 1 ms dead time and 10 ms excluded at each window edge.
Theta power and spike-band RMS use integrated Hann spectra. The
[implementation notes](README.md#live-channel-activity-inset) record formulas,
minimum window/sample-rate requirements, missing-data behavior and selection
semantics. These detection rates are activity indicators, not sorted-unit rates.

The new theta handoff exposed a nearly singular direct-form filter at raw sample
rates. The instantaneous view now uses second-order sections with unchanged order
and cutoffs. Tests compare steady-state response and bounded theta output at
10/20/30 kHz; finite-window endpoint transients can differ. This is a numerical
fix, not a claim of bitwise equivalence. Corrected the old unfiltered RMS inset's
extra display-gain division as a separate units bug.

The read-only 128-channel, 20 kHz benchmark measured median spike/theta computation
of **118/30 ms** for 1 s and **654/148 ms** for 10 s, excluding file IO and main
trace redraw. Cached overlay refreshes took **25–79 ms**. The frozen metadata
fingerprint and raw-file size/mtime remained unchanged; no live session metadata
was rewritten. [Results and screenshots](benchmarks/channel-activity-2026-10-27/)
are retained outside the public documentation website.

This completes the live inset slice. The earlier UI audit's persistence,
transactional session switching and spike/metric identity work remains open;
this addition does not mark the wider modernization plan complete.

Validation: **368 component tests passed**, live GUI scenarios **11, 22 and 25**
passed, and **10 modified/new MATLAB files** passed parse checks. Both saved inset
layouts were visually inspected; `git diff --check` passed. An initial filter
reference test incorrectly assumed identical endpoint transients for direct-form
and SOS filtering. Inspection of MATLAB's implementation confirmed per-section
initialization; the test now checks steady-state equivalence and separately checks
high-rate theta stability. The full suite passed on rerun. GUI fixtures were
temporary and used frozen tutorial metadata. MATLAB R2024b Update 9/Java 11/macOS
was tested; other platforms, physical pointer gestures and the full scientific
pipeline remain separate checks.

### Simplified inset and shared detection settings — 27 October 2026

Replaced the white native panel with transparent axes on the trace canvas and a
black background at 60% opacity. The activity overlay now shows only its plot,
colorbar, metric title and selected-channel message. Removed source/timing text,
placement counts, coordinate labels/ticks and calculation notes from the overlay;
measurement and coordinate-layout details remain in the sidebar tooltip.

The RMS inset now marks the selected site with an orange ring and a concise
channel highlight message. The channel-quality window uses the same ring color
and message format. RMS selection and its trace highlight survive navigation even
when the activity map and standalone quality window are closed.

Removed the independent activity-map threshold. The map inherits the regular
signed spike threshold and the Detect both polarities setting. Threshold edits
apply even when trace spike detection is unchecked, invalidate the map cache and
reject invalid input without changing the previous setting. The regular detector
keeps its 500 Hz high-pass; the map keeps 300–3000 Hz filtering and 1 ms dead time.
Sharing settings does not imply identical detection algorithms.

The first transparent-axes capture exposed native-panel stacking hiding the
overlay despite passing callback checks. Moving the overlay into the trace panel
resolved it; final captures show the map, colorbar and selection above the traces
with alpha blending. This was caught by visual inspection, not by numeric tests.

Validation: **369 component tests passed**, GUI scenarios **11, 22 and 25**
passed, and **7 changed MATLAB files** passed parse checks. Scenario 25 now checks
shared threshold edits with trace detection off, invalid-input rollback, signed
polarity changes, and RMS selection retained on navigation before another click.
The saved compact map and RMS captures were visually inspected; `git diff --check`
passed. Temporary fixtures used frozen tutorial metadata and preserved its
fingerprint. Tested on MATLAB R2024b Update 9/Java 11/macOS; physical pointer
gestures and other platforms remain outside this validation.

RMS label follow-up: the selected-channel message now includes the plotted RMS
value in µV, with four significant digits. Values are attached to each plotted
group before coordinate scaling, preserving physical channel identity and the
active RMS filter mode. The label is refreshed with the selected dot on navigation;
the updated compact RMS screenshot is retained with the inset captures.
Validation: GUI scenario 25 checked the label against calibrated samples before
and after navigation; **369 component tests passed**. The screenshot was visually
inspected and `git diff --check` passed. Tests used temporary fixtures and preserved
the frozen source metadata fingerprint.

### Shared inset infrastructure and RMS migration — 27 October 2026

Extracted `ce.ui.neuroscope.InsetView` from the activity map. It manages the
transparent sibling axes, black background, status area, optional colorbar,
top-right anchoring, relative/bounded sizing, point-picking geometry and lifecycle
listeners. Both inset axes are excluded from figure zoom/pan and default axes
interactions/toolbars. Activity measurements and physical channel selection remain
in the activity view, with its existing cache and color-scale behavior.

Migrated the RMS inset to `ce.ui.neuroscope.RmsInset`. Curves now use native
channel-position and µV coordinates, so main trace limits do not affect their
geometry or values. Per-group graphics and the selection ring are reused across
navigation; reordered channels retain physical identity. Preserved group colors,
relative size preferences, upper/zero labels, linked trace selection and the
selected RMS-value message. The existing raw, trace-filter and custom-filter RMS
calculations were left unchanged. Missing data, session refresh and toggle paths
hide/clear the retained graphics rather than leaving stale overlays visible.

This completes the shared foundation and the first legacy inset migration. The
PCA, amplitude-distribution, spike-count and spike-matrix inset conversions remain
follow-up slices with their own reference checks. See the
[shared RMS view](benchmarks/channel-activity-2026-10-27/shared-activity-rms-selected.png)
and [activity-map regression capture](benchmarks/channel-activity-2026-10-27/shared-activity-theta-900.png).

Validation: **371 component tests passed**, live GUI scenarios **11 and 25**
passed, and **6 changed/new MATLAB files** passed parse checks. Tests cover native
RMS values and custom-filter references, physical ID mapping after reordering,
graphics reuse, selected-value labels, independent trace limits, resizing,
hiding/clearing and owner/trace-axis cleanup. Both captures were visually
inspected and `git diff --check` passed. Fixtures were temporary and retained the
frozen metadata fingerprint. MATLAB R2024b Update 9/Java 11/macOS was tested;
physical mouse gestures, other platforms and full scientific pipeline validation
remain separate.

### Activity-map contrast — 27 October 2026

Brightened the activity-map scale from blue through cyan/green to yellow, removing
the dark low-end purple that blended into the trace canvas. Enlarged sites from
28 to 44 points squared, added a thin light edge, enlarged the selection ring,
and increased this inset's black backdrop from 60% to 80% opacity. RMS group colors
and backdrop are unchanged. Measurement values, linear color limits and scale
locking are unchanged.

The [128-channel contrast preview](benchmarks/channel-activity-2026-10-27/contrast-128-channel.png)
uses a standalone view over read-only tutorial samples, with frozen metadata and
a 100 µV detection threshold. It was visually inspected at recording-like density;
the raw file's size/mtime remained unchanged. This supplements the synthetic
full-viewer GUI capture.

Validation: **371 component tests** and GUI scenario **25** passed; the dense
128-channel preview was visually inspected and `git diff --check` passed.

Palette follow-up: replaced the custom blue–yellow palette with the middle 15–85%
of MATLAB's `turbo`, adding a broader blue/cyan/green/yellow/orange/red range while
avoiding the darkest endpoints. Point size/outlines, backdrop, linear measurement
limits and scale locking are unchanged. The
[turbo preview](benchmarks/channel-activity-2026-10-27/turbo-128-channel.png) uses
the same read-only 128-channel tutorial window as the earlier contrast preview.
The preview was visually inspected, **371 component tests passed**, and
`git diff --check` passed.

### Channel deselection and palette controls — 27 October 2026

Repeated clicks on the selected site now clear the shared selection in the
activity map, RMS inset and channel-quality map. The linked trace highlight,
selection rings and value messages clear together; theta/spectrogram handoff
buttons disable. Programmatic selection, ordinary redraws and table row selection
remain idempotent, so navigating or recoloring cannot accidentally deselect a
channel. Empty selection notifications now propagate correctly between the views.

Added **Analysis → Channel quality → Palette** with Turbo (bright), Blue-yellow
(bright), Parula, Hot (bright) and Grayscale (bright). A shared palette catalog
supplies labels and colors. Its dedicated callback changes the map and colorbar
without data IO, metric computation or main trace redraw. Measurements, physical
selection and locked limits are preserved. A choice made before showing the map
is applied when it is created, and the choice persists during the current viewer
session. RMS group colors remain separate. Further inset migrations remain the
next implementation slice.

Validation: **372 component tests passed**, GUI scenarios **11, 22 and 25** passed
across the focused/final runs, and **10 MATLAB files** passed parse checks. Checks
cover deselection propagation and disabled handoff buttons, missing-value sites,
idempotent programmatic selection, palette changes with locked limits, retained
measurements/graphics, and palette choice before lazy inset creation. The
[sidebar capture](benchmarks/channel-activity-2026-10-27/palette-controls.png) was
visually inspected; `git diff --check` passed. Temporary fixtures preserved frozen
tutorial metadata. MATLAB R2024b Update 9/Java 11/macOS was tested; physical pointer
gestures and other platforms remain separate checks.


### Session-owned bookmarks — 27 October 2026

Moved active NeuroScope2 bookmarks into `session.bookmarks` in the recording's
`<basename>.session.mat`, with `name` and `time` (seconds) fields. Add, rename and
remove still persist immediately. The saved session is authoritative when present;
a supplied session can seed a recording that has no metadata file yet. Moving or
sharing the recording metadata now carries its bookmarks without a path-keyed
personal identity.

Added explicit **Import personal bookmarks** for the former personal store when
no session bookmark field exists. Opening the recording does not migrate it.
Import preserves the legacy file; an intentionally empty session list prevents
reimport. The old store class remains compatible for existing callers and tests.

The new curation store checks the previous bookmark field before patching the
latest session, preserving unrelated concurrent metadata and companion MAT
variables. A shared session snapshot writer verifies staged content, checks the
target revision and archives exact previous bytes in `revisions_session/`.
The metadata editor retains its full validation through its existing wrapper.
NeuroScope2's explicit and closing session saves also use revision guards, so a
stale whole-session draft cannot overwrite externally saved bookmarks or metadata.
Bookmark reload preserves unrelated drafts and typed names; invalid reloads and
failed saves retain local entries. Dirty-close recovery and event/metric save
routes remain separate work in the UI audit.

Validation: **380 component tests passed**; GUI scenarios **18, 19 and 26** passed.
After final reload/authority refinements, all **8 session-bookmark tests** and GUI
scenario **26** passed again. **7 modified/new MATLAB files** passed parse checks;
`git diff --check` passed. Checks used temporary synthetic recordings and frozen
tutorial metadata; no research session or actual personal bookmark file was
modified. Tested on MATLAB R2024b Update 9/Java 11/macOS. Revision checks remain
optimistic rather than cross-process filesystem locking.


### Bookmark editor and inset selection-ring clicks — 27 October 2026

Added a Bookmarks section to `gui_session`, with an editable name/time table,
Add bookmark and Remove checked actions. It follows the host editor's draft
contract: Apply returns changes, Save writes guarded session metadata, and Cancel
restores the opening draft without undoing prior saves. Shared bookmark validation
rejects duplicate/blank names and invalid times; unsupported stored schemas remain
intact and block saving. Viewing a session without bookmarks does not create the
field. NeuroScope2 updates its list after metadata Apply and adopts the saved
revision after metadata Save, preserving subsequent bookmark editing.

The activity inset, RMS inset and channel-quality map now make the orange
selection ring an explicit clickable deselection target. Previously the ring had
HitTest disabled but was still pickable; a physical click could route to its
ancestor instead of the underlying point. Earlier synthetic tests invoked the
point callback directly and missed that route. The GUI harness now invokes the
ring callbacks and checks linked selection, trace highlight and status clearing.

The [bookmark editor preview](benchmarks/session-bookmarks-2026-10-27/bookmarks-editor.png)
was visually inspected. GUI scenarios 25 and 27–30 cover ring deselection, bookmark
validation, Apply, Save, Cancel, external-file conflicts and editing again after
returning to NeuroScope2. Checks use synthetic data and frozen tutorial metadata.
Native physical pointer gestures and other MATLAB/platform combinations remain
separate manual checks.

Validation: **383 component tests**, GUI scenarios **25, 27, 28, 29 and 30**,
and **12 MATLAB parse checks** passed on MATLAB R2024b Update 9/Java 11/macOS.
`git diff --check` passed. Research sessions and personal bookmark files were not
modified by the checks.


### Four-track execution: safe departures and controller boundary (27 October 2026)

Recorded the agreed sequence near the top of this plan, explicitly including PCA,
amplitude-distribution, spike-count and spike-matrix inset migrations in track 4.

The first implementation slice guards NeuroScope2 event and metric saves with
editing-session revisions, tracks scientific drafts, and adds Save/Discard/Cancel
for normal close and switch. Save failures keep the viewer open, successful partial
saves clear only their own dirty state, and Discard prevents metadata autosave from
writing the discarded draft. Notes text is read even before focus-loss callbacks.
Immediate session bookmark saves update the clean baseline independently.

The public `NeuroScope2` entry now hosts isolated controllers in
`ce.ui.neuroscope.createViewer`. Switches prepare the candidate's readers and first
plot while hidden before releasing the current view. Initialization errors dispose
only of the candidate resources; the old recording, drafts and directory survive.
A non-nested host loop bounds the call stack across repeated switches. The inventory
now includes this root entry-point extraction in addition to its original 200
legacy-directory entries. Resource lookup and scientific formulas are preserved;
the large controller still needs smaller responsibility-based extractions.

This advances tracks 1 and 2. Track 3's remaining managed pipeline/reference coverage
and track 4's four inset migrations are still open. Crash/forced-delete recovery,
separation of personal viewer settings, explicit spike/metric UID reconciliation,
and remaining metadata subdialog transactions remain on the robustness backlog.


Validation for this slice: **387 component tests passed**. GUI scenarios **4, 6,
7, 8, 12, 18, 21, 22, 25, 26, 30, 31, 32 and 33** passed across focused runs.
The new cases cover uncommitted notes, save/discard/cancel, external event/metric
changes, partial saves, failed-candidate resource cleanup and successful handoff.
An unreadable candidate is rejected even when the trace loader reports its error
without throwing; directly opening an empty recording retains its existing UI
behavior. Initial checks exposed a retained-workspace cleanup issue and a harness
cleanup gap; both were corrected before the successful focused runs. Some GUI runs
were stopped and rerun in isolation; this is not a claim of one uninterrupted run.
Research sessions were not used as write targets. Verification used MATLAB R2024b
Update 9/Java 11/macOS; compiled builds, other platforms and crash recovery remain
outside this validation.

Final verification also passed **7 MATLAB parse checks** and the consecutive-switch
case with a dotted basename and explicit LFP selection. Six core trace/scientific
rendering function bodies were compared against the prior commit and are unchanged
apart from removing legacy trailing whitespace in the extracted file.
`git diff --check` passed.
