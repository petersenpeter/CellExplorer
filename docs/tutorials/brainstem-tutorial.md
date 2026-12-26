---
layout: default
title: BrainSTEM
parent: Tutorials
nav_order: 9
---
# BrainSTEM tutorial
{: .no_toc}
[BrainSTEM](https://www.brainstem.org) is an electronic lab notebook and database for neuroscience experiments. This tutorial shows you how to exchange session metadata between CellExplorer and BrainSTEM:

- **Send** what CellExplorer knows about a recording to BrainSTEM, and create the session there if it does not exist yet.
- **Get** what is recorded in BrainSTEM into the [session metadata struct](https://cellexplorer.org/datastructure/data-structure-and-format/#session-metadata), so you do not type it twice.
- **Merge** lists that both sides hold, such as channel tags and data storages.

In the graphical interfaces all of this is one menu entry, **BrainSTEM** → **Synchronize with BrainSTEM...**: it compares both sides and proposes, field by field, to send, get, merge or skip.
- **Update BrainSTEM during processing**: once a session is linked, `loadSpikes` and `ProcessCellMetrics` send the number of units and the recording details on their own.

Every change you start from a menu or a script is shown for review before it is applied, and nothing is deleted on either side. You can work from the graphical interfaces or from a script.

## Table of contents
{: .no_toc .text-delta }

1. TOC
{:toc}

## Before you start

1. You need a session metadata struct for your recording. If you do not have one, follow the [session metadata tutorial](https://cellexplorer.org/tutorials/metadata-tutorial/):
```m
basepath = '/your/data/path/basename/';
session = sessionTemplate(basepath);
```

2. You need a BrainSTEM account and a project you can add sessions to. Create the project on [brainstem.org](https://www.brainstem.org) first; CellExplorer does not create projects.

3. Download the [BrainSTEM MATLAB client](https://github.com/brainstem-org/brainstem_matlab_api_tools) and add its folder to the MATLAB path:
```m
addpath('/your/path/to/brainstem_matlab_api_tools')
```

4. Sign in. The first time you synchronize, your browser opens the BrainSTEM login page. Choose **Read and write** access. The login is stored by the BrainSTEM client on your computer, so you only do this once. The processing pipeline uses the same stored login and never opens a login page. On a server or cluster without a browser, set a personal access token instead:
```m
setenv('BRAINSTEM_API_TOKEN','<your personal access token>')
```

## Send a recording to BrainSTEM

This creates the session in BrainSTEM from a recording folder, using the session editor.

1. Open the session editor:
```m
session = gui_session(basepath);
```

2. Check the fields BrainSTEM uses to find its records. On the **General** tab, **Projects** must hold the exact name of your BrainSTEM project, and **Repositories** the exact names of the BrainSTEM data storages that hold the data. On the **Animal subject** tab, the animal name must be the name of the subject in BrainSTEM.

3. Choose **BrainSTEM** → **Synchronize with BrainSTEM...** from the menu. For a session that BrainSTEM does not have yet, every field is proposed to be sent.

4. Answer the questions about what BrainSTEM requires and the session file does not say. You are asked only when it applies:

| Question | When |
|:---------|:-----|
| Which project? | The project in the session file was not found in BrainSTEM |
| Create the animal? | BrainSTEM has no subject with that name |
| Which probe did the recording use? | The animal has several probes in BrainSTEM |
| Which type of probe to create? | The animal has no probe in BrainSTEM. A recording needs one, so you can add the implant in BrainSTEM first, or let a minimal probe record be created |

5. Review the plan. The window lists every field that differs, with the value in the session file, the value in BrainSTEM, a status and a proposed action. The top of the window says which records will be created. You can change the action of a row to *Send to BrainSTEM*, *Get from BrainSTEM*, *Merge* or *Skip*, within the [rules for each field](#what-is-synchronized). Select a row to read what its action adds, replaces or removes. Press **Apply** to carry out the plan, or **Cancel** to leave everything as it is. While BrainSTEM is being read, and again while your changes are sent, a small status window says what is happening.

6. Choose **File** → **Save session file** in the session editor. Apply changes the open session; saving the session file is a separate step, as with any other edit.

The **General** tab now shows the session as linked, with the date of the synchronization, and **Open in BrainSTEM** opens it in your browser.

## Get metadata from BrainSTEM

Use this when the session, the animal or the epochs were entered in BrainSTEM first.

1. Open the session editor for the recording folder. The folder name must be the name of the session in BrainSTEM, or its *name in data storage*:
```m
session = gui_session(basepath);
```

2. Choose **BrainSTEM** → **Synchronize with BrainSTEM...** What BrainSTEM has and the session file lacks is proposed to be taken from BrainSTEM; what only the session file has, such as the recording details, is proposed to be sent.

3. Review the plan and press **Apply**. The fields are filled in the editor: date and time, notes, projects, data storages, the animal's sex, species, strain, genetic line and birth date, channel tags and epochs.

4. Choose **File** → **Save session file**.

Recording details such as the number of channels and the sampling rate are not taken from BrainSTEM. They come from your data files; see [what is synchronized](#what-is-synchronized).

## Keep both in step

After the first synchronization the session file remembers what both sides held. **BrainSTEM** → **Synchronize with BrainSTEM...** then proposes an action per field:

| Status | Proposed action |
|:-------|:----------------|
| Changed in the session, Only in the session | Send to BrainSTEM |
| Changed in BrainSTEM, Only in BrainSTEM | Get from BrainSTEM |
| Changed on both sides | Skip, until you choose a side or merge |
| Different values (the field was not synchronized before) | Merge for data storages and channel tags; otherwise the side that owns the field, or Skip |
| Removed in BrainSTEM | Skip. An epoch removed in BrainSTEM is not created again and not removed from the session |

The menu is also in NeuroScope2 and CellExplorer:

- In the session editor and NeuroScope2, Apply changes the open session. Save it as usual to write the file (**Session** → **Save metadata** in NeuroScope2).
- In CellExplorer, the session file of the selected cell is synchronized and saved, with a backup of the previous file in `revisions_session`. The number of cells of that session is compared with the number of units in BrainSTEM.

## Update BrainSTEM during processing

Once a session is linked to BrainSTEM (it has been synchronized once and the session file was saved), the processing pipeline keeps BrainSTEM up to date with what it measures:

| Step | What is sent |
|:-----|:-------------|
| `loadSpikes`, when it builds the spikes from the spike sorting output | The number of units |
| `ProcessCellMetrics`, when it saves the cell metrics | The number of units, the recording details (file name and format, number of channels and samples, sampling rate, least significant bit, electrode groups) and the start and end of the epochs BrainSTEM already has |

This happens without questions and can not stop your processing:

- Only sessions that are linked are touched. Link a session once from a BrainSTEM menu or with `ce.brainstem.sync`.
- Only the login stored on your computer is used. If you are not signed in, one line says so and the processing goes on.
- No record is created or deleted in BrainSTEM, and nothing is copied from BrainSTEM to your session. Notes, date, channel tags, epoch names and data storages are left to a synchronization you review.
- A problem is reported as one warning.

The number of units is the number of units `loadSpikes` loads with its default setting, the units labelled *good* after spike sorting and curation. With other labels (`labelsToRead`) or a subset of electrode groups no count is sent.

{: .note}
> The number of units is stored in the BrainSTEM standard field **Number of units** (`nUnits`) of the extracellular electrophysiology data acquisition. A project uses a standard field once it has been added to it: in BrainSTEM, open the project's extra fields and choose **Add standard field**. Until then the count is skipped and you are told why, before anything is sent; everything else is sent.

To switch the automatic updates off or on for your computer, use **BrainSTEM** → **Update BrainSTEM during processing**, or:
```m
ce.brainstem.autoSyncSetting(false)
```

## From a script

Everything above is available without a window. The first argument is a basepath, a `*.session.mat` file or a session struct.

1. See what would change. This is a dry run: it reads both sides, prints the plan and writes nothing.
```m
ce.brainstem.sync(basepath);
```

2. Create or update the BrainSTEM session from a recording folder:
```m
ce.brainstem.push(basepath,'project','My project','dryRun',false);
```

3. Fill the session file from BrainSTEM:
```m
ce.brainstem.pull(basepath,'dryRun',false);
```

4. Synchronize both ways and keep the result in memory instead of saving the file:
```m
session = loadSession(basepath);
result = ce.brainstem.sync(session,'dryRun',false);
session = result.session;
```

5. Send a batch of sessions:
```m
for i = 1:numel(basepaths)
    result = ce.brainstem.push(basepaths{i},'project','My project','dryRun',false,'verbose',false);
    fprintf('%s: %d BrainSTEM record(s) written\n',basepaths{i},numel(result.written));
end
```

6. Inspect or edit the plan yourself before it is applied:
```m
plan = ce.brainstem.planSync(session,'direction','push');
rows = ce.brainstem.summarize(plan)       % field, session value, BrainSTEM value, status, action
missing = ce.brainstem.requirements(plan) % what BrainSTEM still needs before anything is sent
result = ce.brainstem.applyPlan(session,plan);
```

7. Ask whether a session is linked, and open it in BrainSTEM:
```m
status = ce.brainstem.linkStatus(session);
if status.linked, web(status.url,'-browser'); end
```

With a path as the first argument, the session file is saved after a successful synchronization, with a backup of the previous file in `revisions_session`. Use `'save',false` to prevent this. `result` holds the plan, the updated session struct (`result.session`), the list of records written in BrainSTEM (`result.written`), the saved file (`result.saved`) and the address of the session in BrainSTEM (`result.url`).

| Option | Meaning |
|:-------|:--------|
| `'dryRun'` | `true` (default) prints the plan only; `false` applies it |
| `'direction'` | `'both'` (default for `sync`), `'pull'` or `'push'` |
| `'resolve'` | For `'both'`: what to do with fields changed on both sides: `'skip'` (default), `'local'`, `'remote'` or `'merge'` (merges data storages and channel tags, skips the rest) |
| `'project'` | BrainSTEM project for records that have to be created. Defaults to `session.general.projects` |
| `'createSubject'` | `true` to create the animal when BrainSTEM has none with that name |
| `'createInterface'` | Type of a minimal probe record to create when the animal has no probe in BrainSTEM, e.g. `'SiliconProbe'` |
| `'interfaces'` | Names of the animal's probes used by this recording, when it has several |
| `'timeZone'` | Time zone of `session.general.date` and `time`. Default: the computer's time zone |
| `'nUnits'` | Number of units of the session. The session struct does not hold it, so it is compared with BrainSTEM only when you pass it, e.g. `'nUnits',spikes.numcells` |
| `'sessionId'` | BrainSTEM session id, when the name does not identify one session |
| `'relink'` | `true` to link a session to the connected server when it is linked to another BrainSTEM server |
| `'save'`, `'verbose'` | `false` to leave the session file unsaved, or to print nothing |

## What is synchronized

Each side keeps what it knows best. Recording details come from the data files and are never replaced from BrainSTEM. The animal and the projects are managed in BrainSTEM and are not changed from CellExplorer once they exist.

| Session struct | BrainSTEM | Direction |
|:---------------|:----------|:----------|
| `general.name` | Session name in data storage, or session name | Used to find the session; not changed |
| `general.notes` | Session description | Both |
| `general.date`, `general.time` | Session date and time | Both |
| `general.projects` | Projects of the session | To the session. Sent only when the session is created |
| `general.repositories` | Data storages of the session | Both. Sending adds links; it never removes one |
| `animal.name` | Subject name | Used to find the animal; not changed |
| `animal.sex`, `species`, `strain`, `geneticLine`, `birthDate` | Subject sex, species, strain, genetic line, birth date | To the session. Sent only when the animal is created |
| `extracellular.fileName`, `fileFormat`, `precision`, `nChannels`, `nSamples`, `sr`, `leastSignificantBit` | Extracellular electrophysiology data acquisition | To BrainSTEM |
| `extracellular.electrodeGroups` | Electrode groups of that data acquisition | To BrainSTEM |
| `channelTags` | Channel tags of that data acquisition | Both |
| Number of units (from `loadSpikes`, `ProcessCellMetrics`, CellExplorer or the `'nUnits'` option) | Standard field `nUnits` of that data acquisition | To BrainSTEM |
| `epochs{}.name` | Epoch name | Both |
| `epochs{}.startTime`, `stopTime` | Epoch start and end | To BrainSTEM. An epoch that exists only in BrainSTEM can be copied to the session |

A field that differs against its direction is still listed, so you can see it, and is skipped.

The session struct keeps its conventions: channels are one-based in CellExplorer and zero-based in BrainSTEM, and the conversion is done for you. Epoch times are seconds from the start of the session.

After the first synchronization, `session.general.brainstem` holds the link: the server, the ids of the linked session, animal, projects and recording, the address of the session in BrainSTEM, and the values both sides held. This is how later synchronizations can tell which side changed.

Other fields on the General tab (session type, duration, location, experimenters, investigator) and the remaining tabs (probe implants, brain regions, spike sorting, time series, behavioral tracking) are not synchronized yet.

## Rules to know

- **Names identify records.** Until a session is linked, it is found by `general.name`: first as the session's *name in data storage* in BrainSTEM, then as its name. The animal is found by `animal.name`. If several sessions match, nothing is guessed; pass `'sessionId'`.
- **A link belongs to one server.** A session linked on one BrainSTEM server is refused on another, so a session from a test server is not sent to the production server by mistake. You are asked before the link is replaced (`'relink',true` in a script).
- **No record is deleted, and nothing is erased.** An epoch removed on one side stays on the other, and an empty value never replaces a known one.
- **Lists can be merged.** Data storages and channel tags are lists that both sides may hold. *Merge* gives each side everything the other has: tags and data storages are added, and a tag that both sides have gets the channels of both. A merge never removes anything. *Send to BrainSTEM* replaces BrainSTEM's channel tags with the session's, and *Get from BrainSTEM* replaces the session's data storages with BrainSTEM's; the review window says what would be removed before you apply.
- **Species and strains must exist in BrainSTEM.** They are matched by scientific or popular name (`Rat` matches *Rattus norvegicus*), whatever the case, spaces and punctuation (`Long Evans` matches *Long-Evans*). New taxonomy entries are requested in BrainSTEM, not created from CellExplorer.
- **Projects and data storages must exist in BrainSTEM.** They are matched by exact name and never created from CellExplorer. A data storage named in the session file is linked to the session when BrainSTEM has one of that name; a name that is not found is reported and left out. To remove a data storage from a session, or to change the projects of an existing session, do it in BrainSTEM.
- **A recording needs a probe in BrainSTEM.** If the animal has one electrophysiology probe, it is used. With several you choose; with none you can add the implant in BrainSTEM or let a minimal probe record be created.
- **Dates must be ISO dates** (`yyyy-mm-dd`). Other spellings are reported and not sent.
- **Changed on both sides** means the field is skipped unless you choose a side, or merge it where it can be merged.
- **Differences in the animal are not sent.** BrainSTEM holds the animal record, so where the session file differs, BrainSTEM's value is proposed for the session. If the session file is right, skip the row and correct the animal in BrainSTEM.

## If something goes wrong

| Message | What to do |
|:--------|:-----------|
| The BrainSTEM MATLAB client is not on the path | Add the folder of the BrainSTEM MATLAB client to the MATLAB path; see [Before you start](#before-you-start) |
| Nothing was sent. Still needed: ... | BrainSTEM requires something the session file does not say. Answer the question in the interface, pass the option it names (for example `'project'` or `'createSubject'`), or skip the fields that need it |
| ... BrainSTEM sessions have the name or storage name ... | Several sessions match the folder name. Pass `'sessionId'` with the id of the right one |
| This session is linked to another BrainSTEM server | You are connected to a different server than the one the session was linked on. Connect to that server, or relink the session |
| The session file cannot be synchronized (...) | A value in the session file has a form that cannot be sent or stored, for example a channel number outside the recording. The message names the field; correct it in the session editor |
| The BrainSTEM project does not use the standard field "Number of units" | The count is skipped until the field is added to the project in BrainSTEM; see [Update BrainSTEM during processing](#update-brainstem-during-processing). In the review window the row is shown as skipped with this reason |
| BrainSTEM was not updated: ... you are not signed in | The processing pipeline found a linked session and no stored login. Sign in once from a BrainSTEM menu |
| The session file changed while it was being synchronized | Another program saved the session file after it was read. Nothing was overwritten; synchronize again |
| A BrainSTEM write failed ... Already written, and not undone | Part of the plan was sent before the error. The message lists what was written. Correct the cause and synchronize again; the records are found by name and not created twice |

To sign out on a computer, choose **BrainSTEM** → **Sign out of BrainSTEM**.
