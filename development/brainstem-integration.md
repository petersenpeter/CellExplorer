# BrainSTEM integration

Status, 17 December 2026: first slice implemented and tested against an in-memory
server. It has **not** been run against a real BrainSTEM server; see
[Not yet verified](#not-yet-verified). User documentation:
`docs/tutorials/brainstem-tutorial.md`.

The BrainSTEM repository holds a design for the same integration,
`docs/DESIGN-SESSIONS/cellexplorer-integration.md` (16 December 2026). This code
follows its decisions on the stored link, session lookup, server check and field
ownership. Where the two still differ is listed under
[Open decisions](#open-decisions).

## What exists

| Location | Responsibility |
| --- | --- |
| `+ce/+integrations/+brainstem` | Headless synchronization: mapping, comparison, plan, apply. No UI, no file writes except `sync` saving a session file it was given by path |
| `+ce/+ui/+brainstem` | Review dialog, interactive flow, the shared `BrainSTEM` menu |
| `editSession.m`, `createViewer.m`, `CellExplorer.m` | One `addMenu` call and one or two small nested host functions each. The session editor also shows the link on its General tab (status and "Open in BrainSTEM") |
| `tests/testBrainstemSync.m`, `tests/testBrainstemDialog.m` | 26 tests; `tests/brainstemTestServer.m` is the in-memory server |

Public functions: `connect`, `planSync`, `applyPlan`, `sync`, `pull`, `push`,
`requirements`, `summarize`, `localDocument`, `sessionUrl`, `linkStatus`.

The old Buzsaki-lab database is gone from the session editor (17 December 2026):
no `BuzLabDB` menu, no "View db" buttons, no "DB entry ID" field, and no call
into a `db_*` function. `general.entryID` stays in session files and is no longer
shown; investigator, projects and repositories are editable for every session.
The BrainSTEM link takes the place of the entry id on the General tab. A
dedicated tab was considered and not added: the link is one status and one
address, synchronization has its own review window, and implants or epochs that
come from BrainSTEM belong on the tabs that already show them. Still to do: the
editor's pick lists load `db_metadata_model.mat`, a snapshot of the old database,
from `db/`; NeuroScope2, CellExplorer and `ProcessCellMetrics` keep their database
code.

## Design

1. **Read both sides into one comparable form.** `localDocument(session)` and the
   private `remoteDocument` produce the same struct, in CellExplorer conventions.
   Wire conversion happens only when a payload is built or a response is read.
2. **Plan, then apply.** `planSync` reads and writes nothing. It returns one item
   per field with a state, an owner and a proposed action (`push`, `pull`, `skip`,
   `none`). `applyPlan` carries out the actions, which a reviewer may have edited
   within the ownership rules.
3. **Three-way comparison.** BrainSTEM exposes no version or `updated_at` on
   sessions and subjects, so the session stores the values both sides held at the
   last synchronization (`session.general.brainstem.base`). A field is a conflict only when
   both sides differ from their stored value. Both values are stored because the
   server may keep a value differently from what was sent (sanitized rich text,
   UTC date-times); a difference accepted at the last synchronization is not a change.
4. **One network boundary.** `connect` returns a struct with `url`, `load` and
   `save`, backed by the BrainSTEM MATLAB client (`brainstem_matlab_api_tools`).
   Everything else takes that struct, which is how tests run without a network.

`applyPlan` order: build and validate the session candidate from pulled values;
refuse to send while anything is missing; write BrainSTEM records, parents first,
each write confirmed by the server's copy; read BrainSTEM again and store
identities and base values. This follows the write protocol in
`brainstem-agent-skills/references/write-protocol.md` (resolve and reuse, never
invent values, plan, confirm, execute, verify).

## Contracts

- **Identity.** Session: stored id, else the one session whose
  `name_used_in_storage` or `name` equals `general.name` (both are searched; more
  than one distinct match is an error, resolved with `'sessionId'`). Animal: the
  session's subject, else the unique subject name. Recording: stored id, else the
  session's only `ExtracellularEphys` data acquisition. Epoch: stored
  `epochs{i}.brainstemID`, else a name unique among the unlinked epochs on both
  sides. Several candidates are an error or a recorded note. Counts and positions
  never establish identity.
- **Ownership.** Each compared field has an owner, in `plan.items.owner`.
  - `local`: the session file owns what the data files say: the recording details
    except channel tags, and the times of an epoch that exists on both sides.
    Such a value is sent and never replaced from BrainSTEM.
  - `remote`: BrainSTEM owns the animal and the session's projects. They are
    copied to the session and sent only to create an animal or a session
    BrainSTEM does not have. An existing animal is never changed, and the project
    list of an existing session is never sent: a PATCH replaces a list as a whole,
    and the list read back holds only the records the reader may see.
  - `both`: session notes, date and time, channel tags, epoch names, and the
    session's data storages.
- **Data storages are added, never replaced.** For a session that exists, a push
  creates one `sessiondatastorage` link record per data storage that the session
  file names, BrainSTEM has under that exact name and the session does not link
  yet (`order` after the existing ones). The session's `datastorage` list is not
  sent, so no link can be dropped; no link is removed and no data storage is
  created. Names are compared as a set. With nothing to add, push is ruled out
  for that plan. At a first comparison the list that contains the other is
  proposed. A push settles the field only when both sides then hold the same
  names; otherwise the difference stays listed.

  A difference against the owner's direction is listed with a note and skipped.
  At the first comparison (no stored values) the owner's value is proposed.
  Each item names the action its owner rules out (`forbidden`) and why (`rule`).
  `applyPlan` refuses a plan edited to cross ownership (`InvalidPlan`), and the
  review dialog resets such an edit to Skip.
- **One server per link.** A session linked on one server is refused on another
  before anything is read (`OtherServer`), in every direction, because applying
  would replace the link. `'relink',true` ignores the old link and replaces it; the
  dialog asks first.
- **Channels.** One-based in the session, zero-based on the wire
  (`details.electrodeGroups[].channels`, `details.channelTags[].channels`). Group
  numbers in `channelTags[].groups` stay one-based. Decided in BrainSTEM on
  8 December 2026; it follows the server's own CellExplorer parser (branch
  `jp-ephys-channel-editor`, `modules/services/ephys_metadata/cellexplorer.py`).
- **Units.** `sr` is sent in Hz and `lsb` in µV (U+00B5); other listed units are
  converted when read. Epoch `start`/`end` are durations from session onset,
  `[D ]HH:MM:SS[.ffffff]`; the session holds seconds.
- **Time zone.** `general.date`/`time` are wall-clock text without a zone. They are
  interpreted in the `timeZone` option (default: the computer's zone) and sent with
  that offset; BrainSTEM stores UTC. A date without a time is sent as midnight.
- **No deletion, no clearing.** Records are never deleted. An empty value never
  replaces a known one in either direction. A record removed in BrainSTEM is
  reported (`remoteDeleted`) and neither recreated nor removed locally.
- **Updates are PATCH.** A PUT also reassigns the record's creator on the server.
  `details` is replaced as a whole, so it is rebuilt from every value BrainSTEM
  holds plus the pushed fields. The schema is closed, and the document covers all of it.
- **Nothing scientific is guessed.** A missing project, animal, species, strain,
  probe or probe persistence is listed in `plan.missing`, and nothing is sent until
  it is resolved or the fields that need it are skipped. Taxonomy entries are never
  created. New animals get `status: unknown`; new sessions `status: performed`.
- **Session file.** `applyPlan` returns a candidate and never writes a file. `sync`
  given a path, and the CellExplorer menu, save through
  `ce.curation.saveSessionMetadata` with the revision read before planning, after
  checking that revision again before anything is sent.

## Field mapping

| Session | BrainSTEM | Direction | Notes |
| --- | --- | --- | --- |
| `general.name` | `session.name_used_in_storage`, else `session.name`; both set on create | identity | Not synchronized |
| `general.notes` | `session.description` | both | Sent as minimal HTML; read back as plain text |
| `general.date`, `time` | `session.date_time` | both | See time zone |
| `general.projects` | `session.projects` | pull; set on create | Names. Looked up by exact name on create; never created |
| `general.repositories` | `session.datastorage` (many-to-many, ordered) | both; push adds links | Names. Pull copies BrainSTEM's list in its order. Push links data storages found by exact name: in the create payload for a new session, as `sessiondatastorage` records for an existing one |
| `animal.name` | `subject.name` | identity | A mismatch is noted |
| `animal.sex` | `subject.sex` | pull; create | `Male`/`Female` ↔ `M`/`F`; `Unknown` is empty |
| `animal.species`, `strain` | `subject.species`, `strain` | pull; create | By exact name, else one popular name |
| `animal.geneticLine`, `birthDate` | `subject.genetic_line`, `birth_date` | pull; create | |
| `extracellular.fileName`, `fileFormat`, `precision`, `nChannels`, `nSamples`, `sr`, `leastSignificantBit` | `dataacquisition.details` `fileName`, `format`, `type`, `nChannels`, `nSamples`, `sr`, `lsb` | push | Type `ExtracellularEphys` |
| `extracellular.electrodeGroups` | `details.electrodeGroups` | push | |
| `channelTags.<tag>.channels`, `.electrodeGroups` | `details.channelTags[]` | both | Tags that cannot be field names are not pulled |
| `epochs{}.name` | `epoch.name` | both | |
| `epochs{}.startTime`, `stopTime` | `epoch.start`, `end` | push | An epoch only in BrainSTEM can be pulled whole. `order` is set on create |

Stored in the session: the block `session.general.brainstem` and
`session.epochs{i}.brainstemID`.

| Field of `general.brainstem` | Content | Origin |
| --- | --- | --- |
| `session_id`, `subject_id`, `project_ids` | Ids of the linked records | Lab standard, decided 25 October 2026 |
| `url` | Address of the session page | Lab standard |
| `fetched` | Local time of the last synchronization that changed something, `yyyy-mm-ddTHH:MM:SS` | Lab standard |
| `server` | Base address of the BrainSTEM server | Added here; proposed in the BrainSTEM design |
| `data_acquisition_id` | Id of the linked extracellular recording | Added here |
| `base` | Per compared field: `key`, `local`, `remote` at the last synchronization | Added here; see open decisions |

A block written by `lab.brainstem_apply` (no `server`) is recognized: its server is
taken from `url`. Fields other tools keep in the block are preserved. A pulled project or
repository list keeps the form the session uses: a cell array stays one, otherwise
names are joined with `, `. The proposed
`mapping` version field is not written yet. The old `general.entryID` belongs to
the Buzsaki-lab database and is not reused.

## Not yet verified

All of this is from reading the server code (`development` branch) and its
generated reference, not from a request to a server.

1. **Every payload against a real server.** Run the tutorial calls against a local
   development server with a throwaway database, in this order: pull of an existing
   session; push that updates; push that creates a session; `createSubject`;
   `createInterface`. Expect surprises in: whether `experimentalinterface` create
   needs `coordinates`; whether `subject` create accepts a missing `strain`; the
   exact `date_time` and duration formats returned; the response key of each
   resource (the code takes the single non-`meta` key, so this should not matter);
   whether `filter{name_used_in_storage}` is accepted on the session list (it is a
   serializer field; the lookup depends on it); the response of a
   `sessiondatastorage` POST and whether a link needs `order`.
2. **Which server version production runs.** Branches not on `development` change
   what this code relies on: `pp-extra-content-m2m` (shape of `extra_fields`, not
   used here), `Align-token-scopes-with-collaborator-roles` (a write token is
   enough for everything this code does), `jp-ephys-channel-editor` (the
   server-side `session.mat` parser this mapping follows).
3. **MATLAB releases before R2020b.** The client reads server error text from the
   exception message, which older releases do not include. Only R2024b was run.
4. **Native rendering** of the review dialog. Tests drive it hidden.
5. **NeuroScope2 and CellExplorer hosts.** Both files parse and the session editor
   host was exercised hidden end to end. The other two hosts use the same `addMenu`
   and were not run, because their harnesses need recordings.
6. **The relink question** in the interactive flow (`questdlg`). The refusal and the
   `relink` option are tested; the question itself was not driven.

Known client problems, handled here or to fix upstream:

- `brainstem.save` and `brainstem.delete` treat any error whose text contains `204`
  as success; the text includes the record id. Handled: `writeRecord` requires the
  stored record in the response. Worth fixing in the client.
- `get_token` falls back to a paste dialog on any error from the device endpoint,
  including a network error.
- `BrainstemClient` offers no "saved login only" mode, so a noninteractive caller
  must pass a token or set `BRAINSTEM_API_TOKEN`.

## Open decisions

The BrainSTEM design and this code differ on three points that are Peter's to settle.

1. **Where the engine lives.** The BrainSTEM design puts mapping, comparison and
   plan in the MATLAB client (`+brainstem/+cellexplorer/`), because they change with
   the API and the client is versioned against the server. Here they are in
   `+ce/+integrations/+brainstem`. The engine uses from CellExplorer only
   `ce.data.validateSessionMetadata`, `ce.io.readSession` and the guarded save in
   `sync`, so a later move is mechanical. Suggested order: verify the payloads
   against a local server first, then move.
2. **Where the baseline lives.** The BrainSTEM design keeps the fetched records
   beside the session file as `basename.brainstem.json`. Here the baseline is
   `general.brainstem.base`, inside the session struct, for two reasons: the session
   editor applies a synchronization to an unsaved draft, and a sidecar written at
   that moment would describe a synchronization the session file does not contain;
   and the server alters what it is sent (HTML notes, UTC times), so both sides'
   values are stored per field.
3. **NeuroScope2 scope.** The BrainSTEM design gives NeuroScope2 only "open a
   session" and browser links, with every write going through the session editor.
   Here NeuroScope2 has the full menu, and that host has only been parse-checked.

Not adopted from the BrainSTEM design, by its own status as proposals: the
`mapping` version field, and asking for another session name when the folder name
is taken in BrainSTEM (a create then fails with the server's error).

## Next steps, in order

1. Verify against a local server (list above) and correct the payloads.
2. **Probe implants and optic fibers**: `animal.probeImplants{}` and
   `opticFiberImplants{}` ↔ `experimentalinterface` (`SiliconProbe`, `OpticFiber`)
   with `Stereotaxic_BregmaBrainSurface` coordinates (`apCoordinate`, `mlCoordinate`,
   `depth`, `apAngle`, `mlAngle`, `rotation`) and `target_regions` from the brain
   region acronym. Pull first; it replaces `db_load_animal_metadata`. The sign
   convention of `ap` and `ml` has to be written into the CellExplorer
   documentation before coordinates are sent.
3. **Linking by hand**: search BrainSTEM by name or paste a session address, and a
   session name to use when the folder name is taken.
4. **Surgeries and virus injections** ↔ `procedure`, pull only.
5. **Epoch context**: `epochs{}.behavioralParadigm`, `environment` ↔ `behavior`
   (assay, setup); `epochs{}.manipulation` ↔ `manipulation`. Pull; a push links
   only on an exact name match and never creates assays or setups.
6. **Other streams**: `timeSeries` and `behavioralTracking` ↔ data acquisitions of
   type `GeneralTimeSeries`, `VideoTracking`.
7. **Brain regions per channel**: no field in `ExtracellularEphys` holds them.
   Decide with BrainSTEM whether they belong on the interface (`target_regions`),
   the acquisition-interface link (`metadata_json`) or a schema change.
8. **Open a BrainSTEM session from NeuroScope2/CellExplorer** and a BrainSTEM
   resolver in `ce.integrations.resolveMetricSessions`: both need a per-user mapping
   from `session.datastorage` and `name_used_in_storage` to a local path.
9. **Back-filling**: a `scan` over a storage folder that reports each session as
   linked, matched or missing.
10. **Pick lists** for probes, optic fibers, species and strains from the BrainSTEM
    catalog, in place of the cached file of the old database.
11. **Retire `db/`** under the compatibility policy: first move `BrainRegions.mat`
    and `db_metadata_model.mat`, which the editor loads from `db/`, to their owners.

`ProcessCellMetrics` gets no BrainSTEM hook: its preflight stays free of network
access and dialogs. Synchronize before or after a run with `sync`.
