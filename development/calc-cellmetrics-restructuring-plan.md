# Restructuring calc_CellMetrics

Status: implementation migrated 27 October 2026; adapters organized and renamed to `compatibility/` on 28 October 2026. Earlier dated sections record the original paths; the final rename section describes the current layout. This narrows the existing 2.0 architecture to completing the migration
of `calc_CellMetrics`; `migration-inventory.csv` remains the authoritative file
inventory and migration-status record.

## Scope and outcome

Move implementation into responsibility-based `+ce` packages, give first-party
APIs consistent names, and separate computation from file access and interaction
where a function currently mixes them. Preserve public entry points, signatures,
outputs, defaults, MAT variable/filename conventions and custom extension packages.

The original folder contained 189 tracked files, including 174 MATLAB files and 140
top-level MATLAB files. It mixed numerical routines, file adapters, UI code,
examples, vendor code, resources and native binaries. Existing inventory ownership
is provisional: actual behavior must determine the destination.

The intended end state is:

- `+ce` contains the maintained implementation, grouped by responsibility.
- `calc_CellMetrics` contains compatibility entry points and explicitly documented
  exceptions awaiting resolution. It receives no new implementation.
- Vendor/native families have dedicated locations and documented path requirements.
- Examples live under `tutorials/examples`, outside the runtime dependency graph.
- Every original file has an exact destination or a justified retained disposition.

This work does not include scientific corrections, a GUI redesign, changes to
saved schemas, removal of supported APIs, or a general reorganization of unrelated
root files and `util`. Those files change only where migration requires caller or
dependency updates.

## Target structure

```text
+ce/
  +data/                       contracts, queries, defaults, table data
    +atlas/                    region hierarchy and its resources
  +io/                         shared MAT/JSON/session/spike IO APIs
    +binary/                   legacy binary adapters and concatenation
    +intan/                    Intan metadata, analog and digital adapters
    +openephys/                Open Ephys settings and digital adapters
    +neurosuite/                XML, feature and waveform adapters
    +nwb/                      NWB import/export and schema resources
    +spikes/                   format-specific spike readers
  +metrics/                    numerical metrics shared across domains
    +acg/                      ACG calculation, fitting and log histograms
    +quality/                  isolation distance and L-ratio
    +spatial/                  firing maps, coherence and place-cell metrics
    +monosynaptic/             detection and transmission calculations
  +processing/                 existing coordinate and shared processing APIs
    +intervals/                membership, subtraction and consolidation
    +waveforms/                extraction, features, channel noise, localization
    +signals/                  LFP, EMG, ripples and signal transforms
    +behavior/                 track linearization and trial segmentation
  +pipeline/                   orchestration, dependencies, provenance, reporting
  +curation/                   review application and guarded persistence
  +plotting/                   reusable plotting with explicit axes/handles
  +ui/
    +session/                  session editor and metadata preparation workflow
    +monosynaptic/             connection-review interface
    +deepsuperficial/          channel-classification review interface
    +states/                   StateExplorer controller
    +dialogs/                  shared dialogs and workspace selection
    +interaction/              maintained interaction adapters
    +neuroscope/               existing component; update callers as needed
    +imports/                  legacy workflows combining IO, plots and saving
  +integrations/               optional analytics/service adapters
  +native/                     packaged C/MEX family and CCG dispatcher
  +vendor/                     attributed FMA, spectral and quality implementations
toolboxes/                     existing external toolbox families, unchanged
tutorials/examples/            examples grouped by subject
compatibility/                 original public entry points
```

Create subpackages as their cohesive families migrate, not empty scaffolding.
Common existing APIs such as `ce.io.readBinaryWindow`, `ce.io.writeMat` and
`ce.processing.generateChannelCoordinates` remain valid. A helper used only by
one implementation stays local or in its owner's `private` directory. Shared
domain operations receive explicit package APIs; no replacement `Helpers` or
generic `utils` directory is introduced.

## Naming rules

1. Package segments use lowercase domain names, following the established
   `+ce/+ui/+neuroscope` convention. Retain existing package names during this pass.
2. First-party functions use lowerCamelCase and a meaningful operation/object name.
   Classes use UpperCamelCase. Function and file names match exactly, including case.
3. Use `compute` for numerical results, `fit` for model fitting, `detect` for event
   detection, `read`/`write` for file operations, `import` for format conversion,
   `build` for in-memory construction, `validate` for contracts, and `plot`, `show`
   or `edit` for graphics/interaction. Existing `load`/`save` package APIs retain
   compatibility aliases if a canonical replacement is introduced.
4. New names have no `ce_`, `calc_`, `gui_`, snake_case, unexplained numeric suffixes
   or `_calc` variants. Treat acronyms as words: `Acg`, `Isi`, `Psth`, `Pca`, `Nwb`,
   `Ccf`, `Id`. This rule changes API names, not scientific labels or saved fields.
5. Legacy APIs retain their exact names, even when inconsistent. Previously added
   package APIs also remain callable through forwarding aliases when renamed.
6. Preserve vendor symbols, class/package topology and native binary names. Record
   upstream attribution and local changes rather than imposing first-party naming.
7. Document channel base, row/column shapes, units and identity rules in each migrated
   API. New argument names should make ambiguous units explicit. Old name/value
   options remain accepted with their original meaning.

Representative canonical names (finalized with each family's contract audit):

| Current name | Proposed canonical API |
| --- | --- |
| `calc_gini` | `ce.metrics.computeGini` |
| `calc_logISIs` | `ce.metrics.computeLogIsi` |
| `calc_waveform_metrics` | `ce.metrics.computeWaveformMetrics` |
| `calc_ACG_metrics` | `ce.metrics.acg.computeMetrics` |
| `fit_ACG` | `ce.metrics.acg.fitModel` |
| `calc_logACGs` | `ce.metrics.acg.computeLogAcg` |
| `calc_PSTH` | `ce.metrics.computePsth` |
| `psth` | `ce.plotting.plotPsth` |
| `get_bad_channels` | `ce.data.getBadChannels` |
| `get_channels_with_tag` | `ce.data.getChannelsWithTag` |
| `generateSpinDices` | `ce.processing.buildSpikeIndices` |
| `metrics_labels` | `ce.data.getMetricLabels` |
| `generateMetricsList` | `ce.data.listMetrics` |
| `loadJsonCellMetrics` | `ce.io.readJsonCellMetrics` |
| `exist_LFP` | `ce.pipeline.ensureLfp` (may generate LFP, then returns its extension) |
| `getWaveformsFromDat` | `ce.processing.waveforms.extractFromDat` |
| `getBadChannelsFromDat` | `ce.processing.waveforms.detectBadChannels` |
| `generateChanCoords_Neuropixel1/2` | `ce.processing.generateNeuropixels1/2Coordinates` |
| `gui_session` | `ce.ui.session.editSession` |
| `gui_MonoSyn` | `ce.ui.monosynaptic.editConnections` |
| `ce_savefigure` | `ce.plotting.saveFigure` |

## Keep, consolidate and split decisions

**Keep dedicated functions when they express a reusable operation, a distinct
scientific contract, or an independently testable boundary.** Do not split a
numerical loop into tiny public helpers just to shorten its file. Do not combine
different algorithms merely because their names look similar.

| Family | Inspected evidence and proposed treatment |
| --- | --- |
| `calc_IsolationDistance`, `IsolationDistance_calc` | Their source bodies are identical after the function declaration. Consolidate into `ce.metrics.quality.computeIsolationDistances`, retaining both public wrappers and checking edge/output behavior. |
| `IsolationDistance` | Different single-cluster algorithm, including majority-cluster behavior and NaN outcomes. Retain as a distinct `computeIsolationDistance` operation with attribution; do not substitute the batch implementation. |
| `L_Ratio`, `L_ratio_calc` | Keep single-cluster and batch contracts distinct. Compare formulas and edge behavior before sharing any kernel. |
| `LoadBinary`, `ce_LoadBinary`, `loadBinaryData` | The first two differ in rejection of simultaneous time/sample selectors; the third resolves session defaults and offers memmap mode. Retain these contracts as adapters. Share a read primitive only after fixture comparisons; do not silently substitute the existing viewer reader. |
| `InIntervals`, `ce_InIntervals` | Differ in empty-input handling, numeric conversion and returned interval indexing. Retain distinct implementations/contracts initially. Consolidation requires explicit equivalence or a separate behavioral decision. |
| `raincloud_plot`, `ce_raincloud_plot`, `rm_raincloud` | Different outputs and plotting behavior; keep variants separate, with descriptive adapters and vendor attribution. |
| `dat2lfp`, `ce_LFPfromDat` | Audit chunking, filtering, edge behavior, writes and defaults before considering a shared conversion kernel. No formula consolidation during relocation. |
| `trilat`, `trilat3` | Keep distinct fit models, with names based on verified model/input contracts rather than an unexplained suffix. |
| `alphafunction` and apparently unused helpers | Mark external-use review; lack of repository callers does not justify deletion. |

Mixed-responsibility functions need these specific boundaries:

- `loadSession` / `sessionTemplate`: separate session-file reading, construction
  of defaults, metadata discovery/import and optional editing. The legacy template
  changes the working directory and can open a GUI; preserve its public behavior
  in the adapter while new data/IO functions have explicit inputs and no UI.
- `loadSpikes`: retain a compatibility dispatcher, extract each sorter adapter,
  and reuse the existing managed Neurosuite/Phy import operations where equivalent.
  Keep cache policy and provenance in `ce.pipeline`, not the parsers.
- `getWaveformsFromDat`, `getPCAfeatures`, `ce_EMGFromLFP`, `ce_FindRipples`,
  `classification_DeepSuperficial`: separate input preparation, numerical kernels,
  optional plotting and persistence. Preserve formula bodies, random sampling and
  public defaults; use the existing pipeline stages instead of duplicating them.
- `createChannelMap`: retain the dedicated map-construction operation (source audit
  confirms it does not write a file). Preserve its geometry independently of the
  other coordinate generators.
- `generate_cell_metrics_table`: separate selection dialog and table window from
  table-data construction; inspect/reuse the existing metric-table preparation.
  The current function is not a pure data helper despite its inventory destination.
- `tSNE_from_CellMetrics`: separate metric preparation, embedding calculation,
  progress reporting and user choices. Preserve algorithm and random-state behavior.
- `gui_session`, `gui_MonoSyn`, `gui_DeepSuperficial`, `StateExplorer`: retain
  controllers for interaction; extract domain operations into existing data,
  curation and IO components. A relocated multi-thousand-line file is an intermediate
  step, not the finished decomposition.

Scripts such as `BatchPhy2Neurosuite`, `ImportOptostimData`, `CellMetricsPlots`,
`create_chanCoords_manually` and `*_example(s)` belong in subject-specific examples.
`calc_Burstiness_Mizuseki2012` is a function with a hard-coded `units.mat` load and
plot, not a reusable metric implementation. Preserve it as a documented legacy
example; any new pure metric API needs its own scientific specification. Preserve
script workspace semantics through legacy script entry points where required;
do not convert them into function wrappers mechanically or execute them in tests.

## Relocation hazards and dependency order

- **Private lookup:** move `LoadXml` and `xmltools` as one family, with an explicit
  `ce.io.neurosuite.readXml` adapter shared by session preparation and other callers.
  `LoadBinaryChunk` belongs with the binary reader/converter family. `MultiPlotXY`
  is used by ripple plotting, not IO. Existing `ce.io.importBadChannelXML` also
  calls `LoadXml` unqualified; audit that resolution during this batch.
- **Caller context:** `saveStruct` already captures `inputname` in its wrapper.
  `StateExplorer` also uses `inputname(1)` and writes to the base workspace. Capture
  the original caller name at its public boundary and pass it explicitly. Review
  `uigetvariables` and the Intan reader's nested helper before moving them.
- **Native/vendor topology:** move CCG/CCGHeart and FindInInterval sources,
  dispatchers and platform binaries as audited families, together with their
  helper dependencies. Keep `+mga` with `mgaRoot`. Package the migrated FMA and
  native family under `+ce/+vendor` and `+ce/+native` so qualified calls resolve
  without adding their subdirectories to the global path. Preserve attribution.
- **Paths:** verify `which -all` before/after and document required native/vendor
  path roots. Preserve existing `addpath(genpath(repo))` installations. Do not
  claim root-only operation for components still needing native/vendor paths.
  Defer a family move if it cannot yet preserve caller resolution.
- **Resources:** NWB YAML travels with the NWB adapter; `ColorPicker.html` with its
  dialog; the intro image with its view; atlas data with a shared atlas owner.
  Update lookup to owner-relative absolute paths and test from an unrelated cwd.
  Audit external/resource consumers before removing old copies or locations.
- **Optional probability table:** the detector requests `ce_ProbSynMat.mat` while
  the bundled asset is `ProbSynMat.mat`. Preserve the effective lookup behavior
  during migration. Making the bundled table active is a separate scientific change.
- **Stage caching:** update `ce.pipeline.stageDefinition` and other implementation
  dependency lists with each extraction. Hash the actual numerical implementation,
  not only a forwarding wrapper, and verify implementation edits invalidate reuse.
- **Dynamic lookup:** audit function handles, `which`/`exist`, callbacks stored as
  strings, integration-test stubs and custom package entry points. Retain extension
  discovery and ensure test isolation still blocks external service calls.

## Ordered implementation batches

| Batch | Deliverable | Acceptance gate |
| --- | --- | --- |
| 0. Exact migration map | Reconcile all 189 tracked files with the inventory; add exact canonical symbol/path, disposition, batch, dependencies and verification fields. Correct script/UI/private misclassifications and stale notes without marking work done. Capture callable contracts and current path resolution. | Every file assigned; uncertain vendor/native/API decisions explicitly gated. |
| 1. Small data and numerical APIs | Migrate channel/metric queries, labels and independent metrics; normalize the already migrated `calc_*` package APIs through aliases; consolidate only the confirmed isolation-distance duplicate. | Old/new call parity, shapes, errors and relevant numerical reference cases. |
| 2. Binary, XML and interval foundations | Establish explicit binary/XML adapters and distinct interval contracts. Audit native/helper resolution and relocate dependency families only when all affected callers are ready. | Synthetic binary precision, indexing, time/sample selection, chunk boundaries, interval identities and `which -all` checks. |
| 3. Format and session preparation | Migrate JSON, Neurosuite, Intan, Open Ephys and sorting metadata; split session reading/defaults/discovery and remaining spike import adapters. Treat NWB as a separately gated sub-batch requiring MatNWB. | Format fixtures, unchanged output schemas, canceled/failed operations preserving state, no UI in data/IO APIs. |
| 4. Metric families | Move ACG/PSTH, quality, spatial and monosynaptic implementations with explicit names and declared stage dependencies. | Numerical comparisons, identity/order preservation, deterministic sampling where already guaranteed, cache invalidation. |
| 5. Processing families | Extract waveform, signal, behavior and remaining coordinate operations; separate optional plotting/writing. | Reference outputs including chunk/filter boundaries, RNG contracts and failure preservation. Unverified full-recording cases remain documented. |
| 6. Plotting and UI ownership | Move reusable plots and dialogs; split session/review/state controllers into cohesive operations. Preserve caller context, resources and existing review/save contracts. | Background callback/state/layout checks, cancellation/partial-save tests and unrelated-cwd resource checks. |
| 7. Compatibility and closure | Finish gated vendor/native/NWB moves; relocate examples; remove runtime calls back through legacy wrappers; finalize API map and contributor guidance. | Inventory fully reconciled; each exception explicit; old APIs/extensions work; supported-platform evidence recorded. |

Each batch may contain several small reviewable commits. Move a dependency family
and its callers together; do not mass-rename the entire directory. Introduce the
canonical implementation, add compatibility wrappers, update internal callers and
stage fingerprints, then verify before continuing. Keep formula changes and
unrelated formatting out of structural commits.

## Verification and completion

Run relevant synthetic tests after each family and the component suite at batch
boundaries through `sh tests/run_background.sh`, selecting `MATLAB_BIN` as needed.
The preceding repository review passed 436 tests; this is a starting baseline,
not evidence for future migrations. Batch verification is recorded in the implementation section below.

Verify public and package calls, zero/one/multiple outputs where supported, error
behavior, defaults, resource resolution, custom extensions and path shadowing.
Compare numerical outputs against captured pre-move references, preserving NaNs,
shapes, units and channel/cell identities. Use temporary synthetic files for IO
and failures; test root-plus-declared-dependencies and legacy recursive-path setups.
Use background GUI harnesses only. Native pointer/Retina, other MATLAB/OS versions,
MatNWB integration and full-recording scientific validation remain separate checks.

The restructuring is complete when every inventoried file is accounted for,
first-party implementation ownership and naming are consistent, runtime package
code no longer resolves through legacy adapters except documented external/native
boundaries, and each supported legacy entry point has preserved behavior. The old
folder may remain as compatibility infrastructure; deleting it is not a success
criterion. Unverified or deferred families remain open, not marked migrated.


## Implementation and verification

### Delivered structure

All 189 tracked legacy files have an existing destination or an explicit retained
disposition in `migration-inventory.csv`. The inventory now includes the exact
canonical API, target path, batch, disposition and verification gate. Existing
`util` and root-component entries remain outside this folder's migration scope.

- Public MATLAB APIs remain as forwarding functions with their original argument
  and output counts, optional-argument forwarding, help text and attribution.
  Earlier `ce.metrics.calc_*` and `ce.processing.calcInstantaneousTheta2` APIs also
  remain aliases. `StateExplorer` captures its caller's variable name before
  forwarding; package persistence calls supply MAT variable names explicitly.
- Numerical, interval, binary, format, processing, plotting and UI implementations
  have responsibility-based owners and lowerCamelCase first-party names. The two
  identical batch isolation-distance implementations share one implementation;
  single/batch quality metrics and the distinct binary/interval contracts remain
  separate. Numerical formulas were retained.
- Session-file reading, session defaults, spike-row removal and metric-table data
  construction are separate data/IO operations. `ce.pipeline.loadSpikes` owns the
  legacy cache/provenance workflow; dedicated readers now handle the remaining
  sorter formats, reusing the existing Phy and Neurosuite boundaries. Allen SDK
  waveform orchestration has its own pipeline operation.
- Intan analog/digital, Open Ephys digital/settings, Optitrack and Neurosuite
  feature/waveform readers have no plotting or output persistence. Legacy import
  coordinators retain those actions. Analog/Optitrack readers return workflow
  context for the old plot/save options. Metric embedding separates metric matrix
  construction and PCA/tSNE/UMAP calculations from the selection dialog and progress
  window; the existing formulas and RNG behavior are preserved.
- Large session/review controllers retain their interaction state, while calling
  the existing data, curation and guarded persistence components. Legacy signal
  and waveform workflows retain their optional plots/writes and original defaults;
  the managed pipeline continues to disable or stage these effects. This migration
  does not replace every legacy workflow with a new scientific API.
- Nine examples moved to subject folders under `tutorials/examples`. Legacy script
  entries evaluate the relocated body in the caller workspace without changing cwd.
  The burstiness demonstration remains a function entry around an example script.
  These examples were not executed because they contain named research paths.
- Stage fingerprints and preflight dependency checks name the maintained package
  implementations and packaged MEX files. Internal runtime calls use qualified
  names; local functions that share names with old helpers retain local resolution.
  Custom calculation/plot extension packages retain their discovery conventions.

### Compatibility decisions

The native CCG/CCGHeart/FindInInterval family resides together in `+ce/+native`;
MATLAB forwarding entries are grouped in `calc_CellMetrics/native`. FMA helpers and the
attributed `lpsd`/`rpv_contamination` implementations reside under `+ce/+vendor`.
Vendor/native names are deliberately exempt from first-party renaming. Existing
recursive-path installations continue to work; the packaged native/FMA family
also resolves with only the repository root on the path. Other components still
need their existing `util`/`toolboxes` dependencies: this is not a claim that the
entire application is root-only.

For a platform without a bundled binary, build from the package's C sources, e.g.
from the repository root:

```matlab
mex('-outdir',fullfile(pwd,'+ce','+native'),fullfile(pwd,'+ce','+native','CCGHeart.c'));
mex('-outdir',fullfile(pwd,'+ce','+native'),fullfile(pwd,'+ce','+native','FindInInterval.c'));
```

The optional `+mga` class family and `mgaRoot` reside together in
`calc_CellMetrics/vendor/analytics`, preserving package inheritance/topology. Analytics entry points are
stubbed in GUI harnesses; tests do not exercise the service.

Atlas, intro, color-picker and NWB resources have component-owned copies and
owner-relative lookup. Legacy resource copies are grouped under
`calc_CellMetrics/resources` and remain discoverable on the recursive MATLAB path.
All 15 inventoried non-MATLAB resource/native-source/binary targets were compared
byte-for-byte with HEAD, including retained assets. Bundled `ProbSynMat.mat` now
lives under `resources`; the detector's optional `ce_ProbSynMat.mat` lookup stays
at the historical `calc_CellMetrics` root through an explicit shared resolver,
so this refactor does not activate a different probability table.

### Validation evidence

Validation uses temporary synthetic files and the separate-process launcher:

```sh
MATLAB_BIN=/Applications/MATLAB_R2024b.app/bin/matlab sh tests/run_background.sh
```

The previous baseline was 436 component tests. The closing full component run
passed **457 tests**. Syntax checking parsed 388 changed/added MATLAB files before
that run; the subsequently added embedding harness is checked by execution.
Focused tests have covered public and canonical calls, quality-metric distinctions, integer binary precision,
time/sample selectors, channel bases, interval indexing, XML conversion, waveform
and theta stages, imports, cache invalidation, persistence failure paths, session
defaults, table row identity, resource lookup, native resolution and embedding.

The final hidden GUI run passed the legacy metric-embedding entry and
`runUIRobustnessSmoke` scenarios 1, 24, 30, 32, 40, 41 and 43, covering session
editing/imports, metadata, conflicts and recovery. Each scenario verified its
source fixture remained unchanged. The command was:

```matlab
addpath('tests/integration');
runMetricEmbeddingSmoke;
summary = runUIRobustnessSmoke(syntheticSessionFolder,[1 24 30 32 40 41 43]);
```

These ran with `-noFigureWindows` and synthetic metadata. No native screenshots or
foreground rendering checks were performed. The final inventory audit found all
189 original tracked files exactly once and every target present; the unqualified
migrated-name call audit found only the intentional local `wrap` in annotation
merging. `git diff --check` passed.

Source review found and corrected two qualification collisions: the annotation
merger's local `wrap` and CellExplorer's nested group-dialog function. Tests that
simulate missing dependencies or replace adapters now target the canonical package
boundary. No scientific correction was bundled with those structural fixes.

Native execution was checked on this machine's MATLAB R2024b/macOS ARM platform.
Other MATLAB releases/operating systems, complete research recordings, MatNWB
schema round trips, GPU/Kilosort feature extraction and native foreground rendering,
pointer/Retina behavior remain unvalidated. GUI callback/state checks are separate
from scientific pipeline validation. NWB routing/failure-preservation tests use a
synthetic writer and do not claim MatNWB compatibility.

### Retained scientific/legacy limitations

Several old routines contain unfinished or ambiguous behavior. They were retained
and given owners, rather than silently repaired during a structural migration:
`computePcaFeatures` depends on the legacy external Kilosort/GPU workflow;
Neurosuite feature loading references unfinished subspace metrics; the Intan
analog wheel branch references `wheel_pos`, and its generic branch retains its
historical timestamp shape. ALF/Wave_clus readers retain their cwd-sensitive paths
and existing format assumptions. Their scientific/format corrections need focused
reference datasets and separate changes. Existing long UI controllers can be
further decomposed at tested domain boundaries without another folder migration.


## Legacy folder organization — 28 October 2026

The first migration left the forwarding APIs flat. The follow-up organizes the
compatibility layer itself, so `calc_CellMetrics` now has this visible structure:

```text
calc_CellMetrics/
  Contents.m          folder guide and MATLAB path instructions
  data/               queries, labels and validation
  io/                 binary and format-specific file adapters
  metrics/            acg, quality, spatial and monosynaptic entry points
  processing/         signals, waveforms, intervals, behavior and coordinates
  pipeline/           preparation/import workflow entry points
  plotting/           plots and figure export
  ui/                 session, review, dialogs, interaction and import workflows
  integrations/       analytics forwarding entry
  examples/           topic-specific forwarding scripts
  native/             legacy MEX dispatchers
  vendor/             fma, spectral, quality and intact analytics family
  resources/          legacy asset copies, including nwb/ schema copies
  private/            preserved MATLAB private-scope adapters
```

Only `Contents.m` remains as a top-level MATLAB source file. Personal application
state files are left in place and are neither moved nor opened by this refactor.
The 178 relocated files are forwarding APIs, example entries, vendor files and
resource copies; maintained implementations remain in `+ce`.

The public function names and argument/output conventions remain unchanged.
Use the documented **Add with subfolders** installation and refresh the path in
an existing MATLAB session after pulling these changes:

```matlab
addpath(genpath('/path/to/CellExplorer'));
```

Adding just `calc_CellMetrics` no longer exposes its nested legacy APIs. Package
APIs still resolve from the repository root. Tests and opt-in GUI harnesses now
add the organized compatibility tree, and public documentation links/build
instructions point to the current source locations.

`migration-inventory.csv` retains `current_path` as the original audited file
identifier, adds `compatibility_path` for the current legacy location, and keeps
`target_path` for the maintained implementation. Code or scripts with hard-coded
old source/asset paths should use that map; ordinary calls by function name and
resource lookup on the recursive MATLAB path continue to resolve.

Example scripts resolve their tutorial bodies relative to the new location while
preserving caller workspace and cwd. The optional probability-table resolver is
shared by monosynaptic detection and cache fingerprinting, so moving the detector
wrapper cannot switch the scientific resource. The bundled `ProbSynMat.mat` is
still not automatically used as `ce_ProbSynMat.mat`. The `+mga` classes and
`mgaRoot` move together; tests inspect resolution without contacting analytics.


Verification for this follow-up:

- MATLAB syntax scan: 422 changed/added files parsed without syntax errors.
- Full background component suite: **460 tests passed** (457 existing plus three
  folder-layout tests). The new checks cover every inventoried public legacy
  symbol's resolution, analytics/native family topology, optional probability-table
  path, and caller-workspace/cwd behavior of a relocated example using a harmless
  temporary body.
- Hidden GUI checks: embedding plus session scenarios 1, 24, 30, 32, 40, 41 and
  43 passed, with source fixtures unchanged. The embedding harness also verified
  it preserves an unrelated existing figure; it now checks only figures created
  by the operation rather than requiring an entirely empty graphics environment.
- Synthetic coupled-spike detection: the moved `ce_MonoSynConvClick` entry and
  `ce.metrics.monosynaptic.detectConnections` returned identical results with a
  detected connection and no figures.
- All original inventory records and current targets were reconciled. Native
  source/binary and resource bytes still match HEAD. `git diff --check` passed.

Saved MATLAB paths may still mention removed `Helpers`, `mex` or `nwb_spec`
folders until the CellExplorer path is refreshed; tests reported those startup
warnings without changing the user's MATLAB path preferences. The existing
scientific/platform validation limits above still apply.


## Rename to compatibility — 28 October 2026

The organized adapter directory is now `compatibility/`. It contains supported
original function names, not an obsolete copy of CellExplorer. Maintained
implementation belongs in `+ce`; the adapters preserve existing scripts and do
not have a removal deadline. The remaining attributed analytics family and
resource copies are explicit transitional exceptions, not destinations for new
implementation. Mutable application state should ultimately use application
preference locations rather than be moved into source packages.

All active MATLAB path setup, GUI harness paths, public documentation links and
inventory `compatibility_path` values now use the new name. Inventory
`current_path` values and historical benchmark records keep their original paths
for traceability. The physical directory rename preserves untracked state files
without rewriting their contents; both old and new preference paths stay ignored
by Git.

`ce.io.resolveCompatibilityFile` handles three transitional filenames: layout
preferences, old NeuroScope2 history and the optional `ce_ProbSynMat.mat`. It
prefers an existing file in `compatibility`, falls back to an existing file in
`calc_CellMetrics`, and otherwise returns the new destination. Resolution never
creates, moves or overwrites files. This supports existing installations where
untracked files are left behind by a Git update. Detection and its cache inputs
use the same resolver; bundled `ProbSynMat.mat` remains inactive.

Refresh an existing MATLAB installation with Add with subfolders, or run this
from the repository root:

```matlab
addpath(genpath(pwd));
```

Do not use the old folder name in new code. Call package-qualified `ce.*` APIs
inside maintained components and retain old names only at public compatibility
boundaries. Tests cover renamed symbol resolution, fallback and precedence using
temporary files, saved preference loading, and preservation of both files when
old and new locations coexist.


Rename verification completed in separate MATLAB R2024b processes with
`-noFigureWindows`: **463 component tests passed**, all 424 changed/added MATLAB
files parsed, and the eight hidden GUI checks passed (embedding plus session
scenarios 1, 24, 30, 32, 40, 41 and 43). The 20 focused rename/persistence checks
also passed. All 189 inventory entries resolve to existing targets, all 15
native/resource targets retain their original bytes, and `git diff --check`
passed. No active MATLAB session or saved path preferences were modified.
