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
