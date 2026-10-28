% CellExplorer compatibility entry points, grouped by responsibility.
%
% Maintained implementations live in the repository's +ce packages.
% These folders retain the original public function names as forwarding APIs.
%
% data          - Data queries, labels and validation.
% io            - File loading, saving and format adapters.
% metrics       - ACG, quality, spatial and monosynaptic metrics.
% processing    - Waveform, signal, interval, behavior and coordinate operations.
% pipeline      - Import and processing workflow entry points.
% plotting      - Reusable plotting and figure export.
% ui            - Session/review interfaces, dialogs and interactive imports.
% integrations  - Optional analytics entry point.
% examples      - Compatibility entries for tutorials/examples.
% native        - Public dispatchers for ce.native MEX implementations.
% vendor        - Attributed compatibility APIs and the intact +mga family.
% resources     - Compatibility copies of component-owned resources.
% private       - Preserved MATLAB private adapters.
%
% Installation: add the repository WITH SUBFOLDERS, as documented:
%   addpath(genpath('/path/to/CellExplorer'))
% Refresh that path after updating an existing installation. Adding only this
% folder no longer exposes all original entry points. New code calls ce.* APIs.
% Personal layout/state MAT files move with this folder; existing installations
% can still read untracked files left under calc_CellMetrics.
% Exact old/new paths: development/migration-inventory.csv (compatibility_path).
