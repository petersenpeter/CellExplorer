# Ten-step implementation (2026-10-27)

Work on `CellExplorer-2.0`, one implementation commit per step. Routine GUI
verification uses `tests/run_background.sh`; research recordings are read-only.

1. Explicit NeuroScope spike/metric identity mapping.
2. Recovery journals for unsaved NeuroScope session, event and metric drafts.
3. Personal viewer preferences outside scientific session metadata.
4. Transactional input, analysis-tag and electrode-group editing.
5. Stage remaining metadata import/generation paths before applying.
6. Extract cohesive reusable logic while preserving public entry points.
7. Extend pipeline failure/cache and numerical reference verification.
8. Measure and address interface performance bottlenecks.
9. Consistent plots/interactions and nonoverlapping shared insets.
10. Cross-interface validation and release/migration documentation.

Each section below records implementation, checks, and any remaining limitations.
A background test does not establish native pointer or Retina rendering behavior.

## 1. Spike/metric identity

Mappings use both UID and cluster IDs, when supplied, and reject ambiguous or
missing identity before enabling metrics. Metrics retain their original order;
rendering, selection, sorting, filtering and group highlighting translate indices
at the interface boundary. Saving never rewrites scientific arrays just to match
spike row order. CellExplorer return values are checked before replacing the draft.

Validation: two identity tests passed, plus background GUI scenarios 32 and 34
(save conflicts, spike-only selection and all four spike insets). Tutorial source
fingerprints remained unchanged. The component regression run is recorded below.

Component baseline after step 1: **410 tests passed**.

## 2. Recovery journals

NeuroScope checkpoints changed session/event/metric drafts every ten seconds and
on controller cleanup, in `.cellexplorer/neuroscope-recovery`. Separate viewer IDs
prevent one viewer from overwriting another's journal. Restoring checks exact
source bytes; conflicts retain the journal for reconciliation. Restore is offered
when opening the session or the corresponding event/metric source. Successful
Save retires only that source's accepted journals; Discard retires only journals
owned/accepted by the departing viewer. Failed session handoffs retain them.
Unexpected exits no longer silently save session metadata. CellExplorer's existing
annotation/review recovery remains in place. Changes since the last completed
checkpoint can still be lost on a hard process kill.

Validation: three journal tests cover recovery without source writes, changed
sources, independent viewers and partial retirement. Background transition tests
31–33 cover Save/Discard/Cancel, partial saves and failed session handoffs.

## 3. Personal preferences

NeuroScope now stores per-recording display settings/time/colors beside its
personal layout preferences, under `NeuroScope2-viewers/<source hash>.mat`.
Legacy `session.neuroScope2` values remain readable fallback hints and are never
rewritten by navigation or closing. Known settings are shape/range checked, and
personal-file conflicts cannot overwrite another viewer's settings. Bookmarks
remain scientific session metadata. Explicit metadata Save retains legacy fields.

Validation: two preference tests and background scenarios 7, 8, 26, 31, 33 passed,
covering invalid legacy hints, bookmarks, stale session revisions and handoffs.

## 4. Remaining record dialogs

Input edits now validate channel IDs against their own stream (ADC/digital/ephys),
retain custom fields and allow clearing optional text. Analysis tags explicitly
select Text or Numeric, preserving numeric-looking strings and exponent syntax.
Electrode/spike-group edits validate unique bounded channels before committing,
retain labels/custom fields and update counts from the channel list. Cancel and
failed validation leave the draft intact. Missing optional time-series filenames
no longer prevent the editor from opening.

Validation: three candidate tests, background editor scenarios 1, 36, 37 and the
new scenario 40 passed; the latter exercises failed/retried/cancelled input saves,
text-tag preservation, bounded group edits and unchanged session-file bytes.

## 5. Remaining imports and generation

Merge points, XML bad channels, database refresh and generated coordinates now
use the existing candidate validation/review transaction. Picker cancellation is
handled before building a path; the XML picker now requests XML, not KWIK files.
Database refresh requests `saveMat=false`, preserves local identity/custom fields,
and waits for Apply/Save. Merge-point epochs match existing names, retaining
annotations and tracking references. Coordinate generation checks physical channel
coverage. Common-coordinate generation can return a candidate without plotting or
saving; its public defaults remain compatible. Accepted common coordinates live
in `session.extracellular.ccf`; legacy callers can still export the CCF MAT file.

Validation: three import/generation tests and background scenarios 24 and 41
passed (Cancel/Apply, malformed inputs, producer failure, epoch name matching and
coordinate generation with no source writes). Live database service behavior was
not exercised; no database connection or external writes were needed.

## 6. Cohesive extraction and record identity

Coordinate generation now lives in `+ce/+processing`; the two original public
functions forward with compatible outputs/defaults. The resource/caller audit
found no private-path or `inputname` dependency; atlas lookup remains in the
existing transform, and CCF export still names its local variable `ccf`. Pipeline
implementation fingerprints include the new coordinate implementation.

`ce.data.reindexSessionRecords` now owns epoch/group reorder and deletion.
Tracking references follow epoch identity; region/tag references follow electrode
groups, and labels move with their groups. Removed references become unassigned;
physical channel IDs and custom record fields are retained.

Validation: six reindex/import tests and background scenarios 37, 40, 41 passed,
including the real group-move callback. Seven implemented coordinate layouts
match commit `8202f46` exactly. The legacy advertised `poly4` option has no formula
implementation and still raises an error; no new geometry formula was invented.

## 7. Pipeline ownership and reference verification

A computed stage patch is now checked against its declared outputs before commit.
Undeclared fields cannot overwrite curation/custom data; failures return the
original metrics. Empty containers cannot erase an undeclared scalar value.
Implementation fingerprints include this guard. New regression tests cover
undeclared annotation writes, missing implementation dependencies and resolution
of all stage dependencies, including the extracted coordinate implementation.
`runModernizationReference` provides a repeatable isolated tutorial pipeline check.

Validation: **427 component tests passed**. Frozen tutorial data passed the core
run (151 cells), theta run (two units with synthetic LFP) and ACG run (two units),
including cache reuse/invalidation and failure preservation. Seven coordinate
layouts were also compared exactly with their pre-extraction source in step 6;
theta/core component reference tests remain in the full suite. The tutorial runner
records `baselineCompared=false`: it did not compare the complete pipeline against
an old executable or recompute all raw-recording waveforms.
Results: `benchmarks/modernization-2026-10-27/reference-validation.json`.

## 8. Measured interface performance

Unchanged session previews now retain their graphics and viewport while updating
the save target. Shared insets skip unchanged geometry assignments, redundant
stacking and repeated size calculations. Hidden children are still hidden even
when a subclass adds graphics after construction. Changed data and invalid-draft
recovery still rebuild correctly.

Paired hidden refresh medians on this machine: session preview **56.4 ms → 0.7 ms**;
RMS inset **89.4 ms → 5.1 ms**. These are unchanged-view refreshes, not full trace
navigation or screen rendering. CellExplorer navigation measured roughly
**0.17 s (151 cells)** and **0.19 s (1,510 cells)**; its existing population cache
passed reuse/invalidation checks, so no speculative rewrite was made there.

Validation: 22 preview/spike-inset/channel-activity tests passed; background GUI
scenarios 23, 25, 34 passed after the optimization. Benchmark scripts and before/
after JSON plus CellExplorer navigation results are retained in the benchmark
folder. Timings are local observations, not portable performance guarantees.

## 9. Shared inset arrangement and export

Visible RMS, activity, PCA, amplitude, count and matrix insets now share an
upper-right grid. Requested sizes are retained when they fit and shrink within
crowded cells; hiding/deleting an inset reclaims space. A trace redraw batches
layout until the frame is complete, avoiding repeated repacking. Registry and
resize-listener lifetime remain tied to the owning trace/figure.

PNG/PDF export now includes visible shared insets, their colorbars and status
messages. Export works on hidden copies, preserving the live viewer's dimensions,
renderer and selection. A rendered-image assertion caught an export stacking bug
(the black backdrop dimmed the plot); explicit background/data ordering fixes it.

Validation: 17 layout/spike-inset/activity tests and background scenarios 25 and
34 passed. Layout tests cover one through six insets, narrow/tiny viewports,
hide/delete/resize and registry cleanup. Export checks verify actual inset colors
in PNG, PDF creation, unchanged live geometry and no visible export window.

## 10. Cross-interface validation and release preparation

The final pass verifies nonconsecutive/reordered UIDs through actual NeuroScope
filtering and saving, plus restore/Discard across viewer sessions. Cluster IDs may
repeat across shanks; the mapping now checks their namespace and declared sorting
revisions. Accepted recovery drafts are validated before journal retirement.
Returning to the saved state clears obsolete owned checkpoints. Recent-file
history moves to personal storage with a read-only legacy fallback. Generated
session CCF coordinates are now consumed by localization with explicit precedence.
Remaining group-count updates use the number of groups, including column cells.

Final verification on macOS ARM64 / MATLAB R2024b Update 9:

- **436 component tests passed.**
- **All 43 NeuroScope/session-editor callback scenarios passed.**
- **40 changed MATLAB files passed parse checks.**
- CellExplorer load/curation checks passed on 151-cell sessions and a 302-cell
  batch, covering tables, navigation, tag filters, reinitialization, comparisons,
  reload and file/database-selection boundaries (the latter use isolated stubs).
- CellExplorer close/reopen recovery, Later, undo, pending-review retry, save order
  and journal retirement passed on 151 tutorial cells.
- Frozen session/spike/metric source files retained their SHA-256 fingerprints.
  All routine figures were suppressed by the background launcher.

[Release readiness and migration notes](2.0-release-readiness.md) document the
remaining native pointer/Retina, Windows/Linux/other-MATLAB, live-database and full
raw-recomputation checks. Those are not claimed as passed. The ten implementation
steps are complete in separate commits; no push or release publication is made.
Machine-readable evidence and tested MATLAB-file hashes are in
`benchmarks/modernization-2026-10-27/final-validation.json`.
