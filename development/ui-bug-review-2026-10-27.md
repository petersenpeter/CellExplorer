# UI bug review — 27 October 2026

Scope: CellExplorer, NeuroScope2 and `gui_session`, including callback input,
imports, selection identity, rendering, file replacement and window ownership.
This combines source inspection with component tests and live callback tests on
temporary fixtures. It is not a claim that every dialog, extension or acquisition
format has been exercised. Tutorial research files were read only.

## Highest-priority remaining findings

These are still open after this implementation. They take priority over further
visual redesign. Source evidence is distinguished from reproduced failures.

| Priority | Interface / location | Finding and consequence | Next action |
| --- | --- | --- | --- |
| P0 | NeuroScope2: draft recovery and viewer settings | Normal close/switch and explicit metadata/event/metric writes are now guarded. Forced deletion/process interruption can still lose scientific drafts, and personal viewer settings remain mixed with session metadata. | Add persistent draft recovery and separate personal viewer state while retaining guarded saves and conflict handling. |
| P1 | NeuroScope2: `toggleMetrics`, `plotSpikeData` | Source-inspection concern: metrics and spikes are joined by row indices without an explicit UID identity reconciliation at the UI boundary. Equal counts do not establish matching cell identities. The current tutorial fixtures have matching identities, so they do not test this risk. | Add reordered/missing/duplicated UID fixtures and an explicit mapping or rejection contract before enabling metric-driven coloring/filtering. |
| P1 | NeuroScope2: low-frequency branch in trace preparation | Source-confirmed numerical concern: the existing path downsamples before filtering. Aliasing, edge effects and interpolation need numerical reference tests. This review preserves that scientific path. | Treat this as a separate scientific correction, using known frequency mixtures and boundary cases; do not mix it into layout work. |
| P2 | NeuroScope2: remaining analysis controls | Source-confirmed: energy, detection thresholds, CSD/spectrogram and some channel/axis controls retain permissive numeric parsing. This patch hardens navigation, population rate and trace-filter input only. | Extend typed validation one analysis section at a time, with invalid-input rollback and active-stream Nyquist tests. |
| P2 | Session editor: remaining import/generation paths | Source-confirmed: merge-point import, bad-channel XML import, coordinate generation and database refresh have not all adopted the new candidate/diff boundary. Startup template creation is a distinct path. | Convert these routes with format-specific fixtures; verify successful import, cancellation, missing fields and exceptions before claiming universal import coverage. |

## Fixed during this review

| Interface | Trigger / previous failure | Implemented behavior |
| --- | --- | --- |
| Session editor | Loading a MAT template copied `general` from the current session rather than the template; unconditional `rmfield` failed if protected fields were absent. | Recursive template overlay reads the selected template, preserves omitted/custom fields and protects recording identity/provenance/duration. Explicit empty fields clear values. Cells and non-scalar values are replaced as units. |
| Session editor | Importing while controls contained unsaved edits could compare against stale metadata and refresh away edits without review. | Read the controls into a candidate, validate, compare against that draft, then offer **Apply to draft** or **Cancel**. Closing/canceling leaves controls and metadata unchanged; exceptions restore them and the working directory. Applying does not save. |
| Session editor | XML import selected `*.kwik`; several pickers built a path from canceled numeric-zero outputs; KiloSort metadata assumed one `rez` match. | Correct XML filter, early cancellation checks and explicit selection when multiple `rez` files exist. |
| Session editor | KiloSort channel-map option text did not match its callback branch, making it unreachable. | Matching option and verified unique 1-based physical channel IDs with aligned x/y coordinates; unknown sites stay NaN. |
| Session editor | Selecting an external raw file stripped its leading slash and could remove unrelated matching path substrings. | Store a relative path only for a true session-directory child; retain the canonical absolute path otherwise. |
| Session editor | Epoch-file duration always divided bytes by two; an int32 recording appeared twice as long. Partial imports could accumulate against old intervals. | Use declared binary precision and complete channel frames. Build a full contiguous candidate and reject missing/empty/truncated files before applying. Unit fixture: two 100-sample int32 recordings at 100 Hz become `[0,1]` and `[1,2]` seconds. |
| Both viewers | Incomplete filters could index an empty term. Chained `OR` propagated only part of the union. Matrix metrics and invalid numeric comparisons could fail or mis-select. | Shared literal parser, finite scalar comparisons and one-value-per-cell checks. Contiguous OR terms are combined before AND, preserving the existing grouping convention. Invalid expressions retain the previous selection. |
| NeuroScope2 | A zero-match text search reset the subset to all cells. Brain-region resolution attempted to use an unpopulated tree field. | Zero matches remain zero matches; region resolution loads the actual tree. |
| CellExplorer | GoTo accepted fractional cell indices; bin-count and marker dialogs accepted NaN/invalid values. | Finite scalar validation, integer indices/bin counts, and unchanged settings on rejection. |
| CellExplorer | Group membership editors evaluated text as MATLAB code; clearing an existing group could retain its members. | Literal index/range parser, bounded integer membership and explicit empty lists. |
| CellExplorer | Group dialog accessed `importGroundTruth`, whose creation is commented out. | Optional control access is guarded; switching groups/tags/ground-truth categories is covered by live smoke. |
| NeuroScope2 | Event/state/trial controls accepted fractional/vector indices; event index could be changed before validation. | Parse and bound a single integer before assigning navigation state. |
| NeuroScope2 | Population-rate callbacks accepted empty/invalid numbers and could apply half of a two-field edit. | Validate window and smoothing together before committing either. |
| NeuroScope2 | Trace filtering mutated active settings before validating cutoffs or designing the filter. | Build a candidate, validate order and active-stream Nyquist bounds, and retain the previous settings on failure. Existing filter formulas and low-frequency processing remain otherwise unchanged. |
| NeuroScope2 | Saved window-duration bounds used OR, accepting negative or excessive values. | Require a finite real scalar within the intended `[0.001,100]` seconds interval. |

## Import-review coverage

The new boundary covers MAT templates, the metadata template script, XML electrode
layout, KiloSort/Phy/Klustaviewa metadata, Open Ephys metadata/epoch discovery,
Intan metadata, channel-coordinate files and epoch recording durations. Format
selection remains in the editor; new reusable data/IO/review logic lives in `+ce`.
The selected template's general fields are applied except recording identity,
storage/database provenance, duration and audit timestamps. Arrays/cells supplied
by a template replace the corresponding values; scalar structs merge recursively.

The comparison includes all values, even when the table summarizes a large array.
It distinguishes absence from an empty value and preserves physical channel IDs.
The reviewed change applies as one draft operation, not a per-field cherry-pick.
Metadata validation errors prevent application; advisory file/context warnings do
not become new Save restrictions. This boundary cannot sandbox arbitrary
user-modified importer scripts or undo side effects those scripts introduce.

See the [import review screenshot](benchmarks/session-preview-2026-10-27/import-review.png).

## Verification and limits

- **362 component tests passed**, including seven new tests covering scalar/index
  input, filter semantics, template preservation, exact diffs, physical channel-map
  identity and typed epoch durations.
- Live import scenario **24** passed Cancel, window-close cancellation, Apply to
  draft, invalid text, an injected importer failure, canceled source pickers,
  custom-field preservation and a real MAT template with cleared notes. The
  temporary session file fingerprint was unchanged throughout review/apply.
- CellExplorer's live tutorial smoke passed with 151 cells and a 302-cell repeated
  batch, covering new invalid-input/group-dialog checks alongside sorted selection,
  tag filters, comparison replacement, reload and rollback.
- All **24 GUI scenarios** passed across isolated runs. Coverage includes typed
  readers, empty/short recordings, section/table resizing, saved layout, events,
  states/trials, spikes/population rate, summaries, channel quality and session
  preview/import behavior. **14 MATLAB files** passed parse checks.
- The initial combined sweep reused generated files between cases. An ADC stream
  from one case contaminated a later absence check; each scenario now owns a
  separate temporary directory. A shared-fixture empty-recording run stalled;
  fresh isolated runs passed. Synthetic resize checks now use a fixed drag origin
  rather than the desktop pointer. CellExplorer's harness also guards against
  reentrant timer execution and measures readiness timeout between active steps.
- A source-fingerprint check correctly detected a tutorial metadata change during
  scenario 21. The user confirmed they were using that session at the time. No
  restoration or overwrite was attempted. Final scenarios 21–24 used a frozen
  metadata copy under `/private/tmp`, whose fingerprint remained unchanged.
  Earlier successful checks retained their source fingerprints; this review does
  **not** claim the original tutorial file remained unchanged throughout the turn.

These runs use MATLAB R2024b Update 9/Java 11 on macOS. The GUI tests invoke real
callbacks but stub file-selection/message dialogs and external database/analytics
connections. They do not substitute for physical pointer testing, Retina/Java
coverage on other releases, arbitrary custom plots, live acquisition hardware,
external database workflows, all sorter formats or complete scientific-pipeline
validation. No claim of cross-platform performance improvement is made here.

## Bookmark persistence follow-up (27 October 2026)

Bookmarks now live in `session.bookmarks`. NeuroScope2's manual and closing
session saves use revision checks and exact backups, addressing the concurrent
metadata overwrite portion of the P0 finding above. Bookmark edits patch only
that field in the latest session and preserve unrelated external metadata.
Smoke scenario 26 covers import, local drafts, external metadata changes, rejected
manual saves and rejected closing saves. Event/metric persistence, dirty-close
recovery, separation of viewer settings and transactional switching remain open;
this follow-up does not resolve the entire P0 item.

## Guarded departures and controller follow-up (27 October 2026)

Normal NeuroScope2 close/switch now offers Save/Discard/Cancel for scientific
drafts and keeps the viewer open after failed saves. Event/metric writes now check
the revision captured on load. Session switches prepare an isolated candidate and
its first plot before replacing the original; failed candidates release their own
figure/readers. These changes address the ordinary-save and failed-switch portions
of the P0/P1 findings above. Forced deletion/process interruption recovery, personal
viewer-state separation, UID mapping and the separate numerical filter concern are
still open. The implementation now lives in `ce.ui.neuroscope.createViewer`, behind
the compatible public entry point.

## Recommended next order

1. NeuroScope2 persistent draft recovery and personal viewer-state separation.
2. Explicit spike/metric identity mapping and remaining transition edge cases.
3. Remaining input/analysis-tag/electrode dialogs and staged imports.
4. Remaining analysis-input validation, then separate numerical filter tests.
5. Resume plotting/performance work with these data-integrity checks in place.

## Atomic animal and channel-assignment dialogs (27 October 2026)

The previously identified animal-metadata P1 is resolved for Add/Edit and inline table
edits. Required fields and literal finite numeric inputs are validated in a local
record; only a complete candidate reaches the parent draft. Failed Save followed
by Cancel or window close leaves the previous record intact. New records are not
created by a failed Add. Custom fields remain, and related database records retain
the existing copy policy that excludes their `id` field. The GUI also restores the
previous draft if rendering an accepted animal record fails.

The same review found partial writes in channel-tag and brain-region
assignment dialogs. These now validate both lists before applying either, reject
noninteger/out-of-range/duplicate physical IDs, and allow clearing an assignment.
Table edits share the same rules. Brain-region Cancel previously assigned the
whole session's opening snapshot back to the draft, discarding unrelated edits;
it now only closes the dialog. Unknown record fields and entered channel order
are preserved. Channel bounds use the currently typed `nChannels` value.

These changes do not cover the remaining epoch, behavior, sorting, input,
analysis-tag and time-series dialogs or arbitrary external database models.
Parent Save/Apply validation and guarded disk writes remain separate boundaries.

## Epoch, tracking, sorting and time-series follow-up (27 October 2026)

The remaining record dialogs now use `ce.data.sessionRecordCandidate` before
changing the parent draft. Epoch times must be finite nonnegative scalars with
start before stop when both are provided. Tracking frame rate must be positive;
its epoch is an explicit existing index or unassigned. Sorting channels retain
physical-ID order and accept literal lists/ranges; time-series rates, counts,
precision and scaling follow their typed contracts. Optional empty fields clear
previous values. Custom fields survive, and direct table edits use the same
validation, including raw numeric text to distinguish clearing from invalid input.

Epoch/tracking duplicates stay local until Save succeeds. Cancel and window close
therefore do not leave an extra record. Adding a time series with an existing tag
is rejected instead of silently replacing it. The epoch Stimuli column now writes
the same `stimuli` field it displays, with a read fallback for legacy `stimulus`.
The four dialogs preserve existing parent/file save boundaries; no record dialog
writes the session file. Input, analysis-tag and electrode-group dialogs, remaining
imports, forced-deletion recovery and spike/metric identity mapping remain open.

Final review also identified silent dropdown fallback for custom stream tags and
sorter method/format names. Those values now remain in the dropdown and edited
streams keep their original struct key. Unsupported precision is retained for
explicit correction. Validation: **408 component tests**, **seven background GUI
scenarios (1, 24, 35–39)** and **four MATLAB parse checks** passed. Research files
were not test write targets; frozen source fingerprints remained unchanged.
