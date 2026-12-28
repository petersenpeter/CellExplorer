---
layout: default
title: BrainSTEM
parent: Tutorials
nav_order: 17
---
# BrainSTEM tutorial
{: .no_toc}
[BrainSTEM](https://www.brainstem.org) is an electronic lab notebook and database for neuroscience experiments. This tutorial shows you how to exchange session metadata between CellExplorer and BrainSTEM:

- **Send** what CellExplorer knows about a recording to BrainSTEM, and create the session there if it does not exist yet.
- **Get** what is recorded in BrainSTEM into the [session metadata struct](https://cellexplorer.org/datastructure/data-structure-and-format/#session-metadata), so you do not type it twice.
- **Merge** lists that both sides hold, such as channel tags and data storages.

In the graphical interfaces all of this is one menu entry, **BrainSTEM** → **Synchronize with BrainSTEM...**: it compares both sides and proposes, field by field, to send, get, merge or skip.
- **Update BrainSTEM automatically**: once a session is linked, saving its session file also sends what you changed, from the session editor, from NeuroScope2 and when `ProcessCellMetrics` saves it at the end of a run. `ProcessCellMetrics` also takes what changed in BrainSTEM before it starts. The outcome of a run, the number of units, is sent only when the run asks for it (`'submitToBrainSTEM',true`).

CellExplorer works the same with or without BrainSTEM. Only the BrainSTEM menus and the functions whose name starts with `ce.brainstem` contact BrainSTEM; `loadSession`, `sessionTemplate`, `loadSpikes` and the other loading and preprocessing functions never do. Without the BrainSTEM MATLAB client the BrainSTEM menu is a single entry, **Set up BrainSTEM...**, which opens this page.

Every change you start from a menu or a script is shown for review before it is applied, and nothing is deleted on either side. You can work from the graphical interfaces or from a script.

The BrainSTEM menu is the same in the session editor, NeuroScope2 and CellExplorer. Its first two lines say whether you are signed in and how the session is linked, for example *This session: Linked (2026-12-26)* or *This session: Linked, 2 to review*.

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

4. Sign in. Choose **BrainSTEM** → **Sign in to BrainSTEM...**, or just synchronize: your browser opens the BrainSTEM login page. Choose **Read and write** access. The login is stored by the BrainSTEM client on your computer, so you only do this once, and the first line of the BrainSTEM menu then reads *Signed in to www.brainstem.org*. The processing pipeline uses the same stored login and never opens a login page. On a server or cluster without a browser, set a personal access token instead:
```m
setenv('BRAINSTEM_API_TOKEN','<your personal access token>')
```
The token is sent only to the server it belongs to: the one in `BRAINSTEM_API_URL`, or www.brainstem.org when that is not set. A session that is linked on another server uses a login made for that server.

## Send a recording to BrainSTEM

This creates the session in BrainSTEM from a recording folder, using the session editor.

1. Open the session editor:
```m
session = gui_session(basepath);
```

2. Check the fields BrainSTEM uses to find its records. On the **General** tab, **Projects** must hold the exact name of your BrainSTEM project, and **Repositories** the exact names of the BrainSTEM data storages that hold the data. On the **Animal subject** tab, the animal name must be the name of the subject in BrainSTEM. If you add the **probe implant** there, the probe you choose is a BrainSTEM probe design, and the probe record of a new animal is created from it.

3. Choose **BrainSTEM** → **Synchronize with BrainSTEM...** from the menu. For a session that BrainSTEM does not have yet, every field is proposed to be sent.

4. Answer the questions about what BrainSTEM requires and the session file does not say. You are asked only when it applies:

| Question | When |
|:---------|:-----|
| Which BrainSTEM session is this recording? | No BrainSTEM session has the name of the session, and the animal has other sessions there. Choose one to link it, or **Create a new session in BrainSTEM**. You are also asked when several sessions have the name |
| Which project? | The project in the session file was not found in BrainSTEM |
| Create the animal? | BrainSTEM has no subject with that name |
| Which probe did the recording use? | The animal has several probes in BrainSTEM, and none is of the probe design the session file names |
| Which type of probe to create? | The animal has no probe in BrainSTEM and the session file names no probe implant from the BrainSTEM catalog. A recording needs a probe, so you can add the implant in BrainSTEM or in the session editor first, or let a minimal probe record be created |

5. Review the plan. The window lists every field that differs, with the value in the session file, the value in BrainSTEM, a status and a proposed action. The top of the window says which records will be created. You can change the action of a row to *Send to BrainSTEM*, *Get from BrainSTEM*, *Merge* or *Skip*, within the [rules for each field](#what-is-synchronized). Select a row to read what its action adds, replaces or removes. Press **Apply** to carry out the plan, or **Cancel** to leave everything as it is. While BrainSTEM is being read, and again while your changes are sent, a small status window says what is happening.

Apply changes both sides: BrainSTEM is written and the session file is saved, with the link to BrainSTEM. In the session editor, **Cancel** after an Apply only discards what you edit after it.

The **General** tab now shows the session as linked, with the date of the synchronization, and **Open in BrainSTEM** opens it in your browser.

## Get metadata from BrainSTEM

Use this when the session, the animal or the epochs were entered in BrainSTEM first.

1. Open the session editor for the recording folder. The session is found when the folder name is the name of the session in BrainSTEM, or its *name in data storage*; otherwise you are asked which of the animal's sessions it is:
```m
session = gui_session(basepath);
```
If the folder has no session file yet and you are signed in, the editor opens with the session already filled from the BrainSTEM session of that name and linked to it, as described under [Keep a session and BrainSTEM the same while processing](#keep-a-session-and-brainstem-the-same-while-processing). Nothing is saved until you close with **Save and close**.

2. Choose **BrainSTEM** → **Synchronize with BrainSTEM...** What BrainSTEM has and the session file lacks is proposed to be taken from BrainSTEM; what only the session file has, such as the recording details, is proposed to be sent.

3. Review the plan and press **Apply**. The fields are filled in the editor and the session file is saved: date and time, notes, projects, data storages, the animal's sex, species, strain, genetic line and birth date, channel tags and epochs.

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

- In the session editor and NeuroScope2, Apply changes the open session and saves the session file.
- In CellExplorer, the session file of the selected cell is synchronized and saved, with a backup of the previous file in `revisions_session`. The number of cells of that session is compared with the number of units in BrainSTEM.

A row you leave on *Skip* still differs. The link remembers it, and the BrainSTEM menu and the General tab say how many fields wait: *Linked, 2 to review*.

## Probes, optic fibers, species and strains from the BrainSTEM catalog

The lists the session editor offers come from BrainSTEM's public catalog, so what you choose in CellExplorer is something BrainSTEM knows:

- When you add or edit a **probe implant** or an **optic fiber implant**, the designs offered are BrainSTEM's probe and optic fiber designs. A chosen probe brings its number of shanks and channels, shank spacing, vertical spacing and layout, which CellExplorer uses to generate channel coordinates, and the implant keeps the id of the design (`brainstemDesignID`).
- The **species** and **strain** lists on the Animal subject tab are BrainSTEM's.

The probe implants are also what a synchronization uses to find the probe of a new recording. If the animal has no probe in BrainSTEM, one probe record is created per implant, of its design. If it has several, the ones of that design are used. You are asked only when the session file does not settle it.

You need no BrainSTEM account, no BrainSTEM MATLAB client and no connection for the lists: a copy of the catalog comes with CellExplorer, and the session editor makes no request for it. An entry of your session that the catalog does not have, such as an older probe name, stays in the list and is never replaced.

To read the catalog from BrainSTEM now, for example after a probe design was added there (this needs the BrainSTEM MATLAB client, and no login):
```m
catalog = ce.brainstem.catalog('refresh',true);
```
The copy is saved on your computer and used from then on, until a newer one comes with CellExplorer. A design, species or strain that is missing is requested in BrainSTEM, not added from CellExplorer.

## Update BrainSTEM automatically

Once a session is linked to BrainSTEM (it has been synchronized once and saved), the two are kept the same without a separate step. The rule is one: where the session file is saved, what was changed in it is also sent.

| When | What happens |
|:-----|:-------------|
| The session editor closes with **Save and close**, or saves with **File** → **Save session file** | Sent: what you changed in the editor and BrainSTEM did not change meanwhile (notes, date and time, channel tags, epoch names), and the recording details. The session file is saved at the same moment. If the file cannot be written, the window stays open and says why, so the edits are not lost |
| NeuroScope2 saves the session metadata (**Session** → **Save metadata**, and on closing) | The same, for what you changed in NeuroScope2, such as the session notes and channel tags |
| `ProcessCellMetrics` starts | Taken from BrainSTEM: what was changed only in BrainSTEM since the last synchronization |
| `ProcessCellMetrics` saves the session file, when the run is done (`saveMat`) | Sent: the recording details (file name and format, number of channels and samples, sampling rate, least significant bit, electrode groups), the start and end of the epochs BrainSTEM already has, and what was changed only in the session. The number of units is sent only with `'submitToBrainSTEM',true` |

This happens without questions and can not stop your processing:

- Only sessions that are linked are touched. Link a session once from a BrainSTEM menu or with `ce.brainstem.sync`. The one exception is a recording folder that has no session file yet: its new session is filled from the BrainSTEM session of the same name and linked to it, by `ProcessCellMetrics` and by the session editor alike. Nothing is sent at that moment, and one line says that the session was linked.
- Only the login stored on your computer is used. If you are not signed in, one line says so and the processing goes on.
- A value is taken or sent only where one side alone changed it. What both sides changed, a value that differs and was never synchronized, a new epoch and a data storage link are named and left to a synchronization you review. They are not forgotten when the Command Window is out of sight: the link keeps them, and the BrainSTEM menu and the General tab of the session editor show *Linked, 2 to review* until you have synchronized.
- No record is created or deleted in BrainSTEM, and what the data files say (recording details, epoch times) is never taken from BrainSTEM. An epoch that was renamed in BrainSTEM keeps that name when its times are sent, and the session takes the name the next time it is loaded.
- A problem is reported as one warning. If BrainSTEM cannot be reached, it is not tried again for ten minutes, so a run does not wait for it at every step. Nothing is lost: the next update compares again and sends what differs then.

When `ProcessCellMetrics` shows the session editor before a run, the editor is a step of that run: its button reads **Run**, and nothing is saved or sent at that point. What you adjust there applies to the run, and the session file is saved, and BrainSTEM updated, when the run is done.

#### The outcome of a run

The number of units is the outcome of processing, not metadata, so it is sent only when you ask for it:
```m
cell_metrics = ProcessCellMetrics('session',session,'submitToBrainSTEM',true);
```
or with the **submitToBrainSTEM** checkbox on the CellExplorer tab of the session editor, which is offered where the BrainSTEM MATLAB client is set up. The count is the number of units `loadSpikes` loads with its default setting, the units labelled *good* after spike sorting and curation. A run on a part of the session sends no count, and says so: with a `spikes` struct of your own, with `restrictToIntervals` or `excludeIntervals`, with another `saveAs`, or with other labels (`labelsToRead`).

{: .note}
> The number of units is stored in the BrainSTEM standard field **Number of units** (`nUnits`) of the extracellular electrophysiology data acquisition. A project uses a standard field once it has been added to it: in BrainSTEM, open the project's extra fields and choose **Add standard field**. Until then the count is skipped and you are told why, before anything is sent; everything else is sent.

To switch the automatic updates off or on for your computer, use **BrainSTEM** → **Update BrainSTEM automatically**, or:
```m
ce.brainstem.autoSyncSetting(false)
```

### Keep a session and BrainSTEM the same while processing

`ProcessCellMetrics` does this itself, apart from the number of units (see [the outcome of a run](#the-outcome-of-a-run)). Around other processing steps, put two calls in your script, one where the session is loaded and one where the work is done:

```m
session = ce.brainstem.loadSession(basepath);   % before: load the session and bring it up to date with BrainSTEM
spikes = loadSpikes('session',session);
% ... your processing ...
ce.brainstem.update(basepath);                  % after: send what was measured and changed
```

`ce.brainstem.loadSession` loads the session as `loadSession` does, and then:

- For a session that is linked, it takes what was changed only in BrainSTEM since the last synchronization, and saves the session file with a backup of the previous file in `revisions_session`.
- For a folder that has no session file yet, it builds the session with `sessionTemplate` and fills it from the BrainSTEM session of that name: the animal, the projects, the date and time, the notes, the data storages, the channel tags and the epochs. Only what the new session lacks is filled; what was read from the data files stays. The session is then linked to that BrainSTEM session. The session editor does the same when you open it on such a folder.

`ce.brainstem.update` sends what the data files say and what was changed only in the session, and saves the session file when the link changed. It reads the number of units from the cell metrics file, or else from the spikes file; pass `'nUnits',[]` to send none.

Both print one line when something was taken, sent or left for a review, and both return a report as their second output:

```m
[session,report] = ce.brainstem.loadSession(basepath);
report.status    % 'unchanged', 'updated', 'filled', 'differs', 'notLinked', ...
report.differs   % what differs in BrainSTEM and waits for a review
status = ce.brainstem.linkStatus(session);
status.review    % every field that waits for a review, as the windows show it
```

Without the BrainSTEM client, without a stored login, or with the automatic updates switched off, both calls do nothing more than load the session, so a script that contains them runs on any computer.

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
plan.missing                              % what BrainSTEM still needs before anything is sent
plan.creates                              % the records that would be created
{plan.items.label; plan.items.state; plan.items.action}'
plan.items(1).action = 'skip';            % leave a field as it is
result = ce.brainstem.applyPlan(session,plan);
```

7. Ask whether a session is linked and what waits for a review, and open it in BrainSTEM:
```m
status = ce.brainstem.linkStatus(session);
status.text                               % 'Linked (2026-12-26)', 'Linked, 2 to review', ...
if status.linked, web(status.url,'-browser'); end
```

These are the functions meant for your scripts: `ce.brainstem.sync`, `push` and `pull`, `loadSession` and `update`, `planSync` and `applyPlan`, `linkStatus`, `catalog`, `connect` and `autoSyncSetting`. The other functions in `ce.brainstem` are the parts these are built from; `help ce.brainstem` lists both.

With a path as the first argument, the session file is saved after a successful synchronization, with a backup of the previous file in `revisions_session`. Use `'save',false` to prevent this. `result` holds the plan, the updated session struct (`result.session`), the list of records written in BrainSTEM (`result.written`), the saved file (`result.saved`) and the address of the session in BrainSTEM (`result.url`).

| Option | Meaning |
|:-------|:--------|
| `'dryRun'` | `true` (default) prints the plan only; `false` applies it |
| `'direction'` | `'both'` (default for `sync`), `'pull'` or `'push'` |
| `'resolve'` | For `'both'`: what to do with fields changed on both sides: `'skip'` (default), `'local'`, `'remote'` or `'merge'` (merges data storages and channel tags, skips the rest) |
| `'project'` | BrainSTEM project for records that have to be created. Defaults to `session.general.projects` |
| `'createSubject'` | `true` to create the animal when BrainSTEM has none with that name |
| `'createInterface'` | Type of a minimal probe record to create when the animal has no probe in BrainSTEM, e.g. `'SiliconProbe'`. Not needed when the session file names a probe implant from the BrainSTEM catalog: the probe is then created of that design |
| `'interfaces'` | Names of the animal's probes used by this recording, when it has several |
| `'timeZone'` | Time zone of `session.general.date` and `time`. Default: the computer's time zone |
| `'nUnits'` | Number of units of the session. The session struct does not hold it, so it is compared with BrainSTEM only when you pass it, e.g. `'nUnits',spikes.numcells` |
| `'sessionId'` | BrainSTEM session id, to link a session whose name is not the name in BrainSTEM, or when several sessions have the name |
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
| Number of units (from `ProcessCellMetrics` with `'submitToBrainSTEM',true`, `ce.brainstem.update`, CellExplorer or the `'nUnits'` option) | Standard field `nUnits` of that data acquisition | To BrainSTEM |
| `epochs{}.name` | Epoch name | Both |
| `epochs{}.startTime`, `stopTime` | Epoch start and end | To BrainSTEM. An epoch that exists only in BrainSTEM can be copied to the session |

A field that differs against its direction is still listed, so you can see it, and is skipped.

The session struct keeps its conventions: channels are one-based in CellExplorer and zero-based in BrainSTEM, and the conversion is done for you. Electrode group numbers (in channel tags) are one-based on both sides and are not converted. A recording whose channel numbers were typed into BrainSTEM counted from 1 is recognized, when a list holds the last channel or when its lists are those of the session: its numbers are then read as they are, the review shows one row for it ("Channel numbers in BrainSTEM"), and sending corrects the numbers in BrainSTEM. Epoch times are seconds from the start of the session.

After the first synchronization, `session.general.brainstem` holds the link: the server, the ids of the linked session, animal, projects and recording, the address of the session in BrainSTEM, and the values both sides held. This is how later synchronizations can tell which side changed.

Other fields on the General tab (session type, duration, location, experimenters, investigator) and the remaining tabs (probe implants, brain regions, spike sorting, time series, behavioral tracking) are not synchronized yet.

## Rules to know

- **Names identify records.** Until a session is linked, it is found by `general.name`: first as the session's *name in data storage* in BrainSTEM, then as its name. The animal is found by `animal.name`. If several sessions match, nothing is guessed, and if none does, no session is created beside one that may exist under another name: in the windows you choose among the animal's sessions, in a script you pass `'sessionId'`.
- **A link belongs to one recording.** A session template does not carry the link, and an epoch duplicated in the session editor is a new epoch, not the BrainSTEM epoch of the original.
- **A link belongs to one server.** A session linked on one BrainSTEM server is refused on another, so a session from a test server is not sent to the production server by mistake. You are asked before the link is replaced (`'relink',true` in a script).
- **No record is deleted, and nothing is erased.** An epoch removed on one side stays on the other, and an empty value never replaces a known one.
- **Notes are compared line by line.** Select the *Session notes* row to see the session file's notes and BrainSTEM's side by side, with the lines that differ highlighted. Choose *Merge* to keep every line of both; the merged text is shown and you can edit it before you apply. Merging notes is never proposed on its own.
- **Lists can be merged.** Data storages and channel tags are lists that both sides may hold. *Merge* gives each side everything the other has: tags and data storages are added, and a tag that both sides have gets the channels of both. A merge never removes anything. *Send to BrainSTEM* replaces BrainSTEM's channel tags with the session's, and *Get from BrainSTEM* replaces the session's data storages with BrainSTEM's; the review window says what would be removed before you apply.
- **Species and strains must exist in BrainSTEM.** They are matched by scientific or popular name (`Rat` matches *Rattus norvegicus*), whatever the case, spaces and punctuation (`Long Evans` matches *Long-Evans*). New taxonomy entries are requested in BrainSTEM, not created from CellExplorer.
- **Projects and data storages must exist in BrainSTEM.** They are matched by exact name and never created from CellExplorer. A data storage named in the session file is linked to the session when BrainSTEM has one of that name; a name that is not found is reported and left out. To remove a data storage from a session, or to change the projects of an existing session, do it in BrainSTEM.
- **A recording needs a probe in BrainSTEM.** If the animal has one electrophysiology probe, it is used. With several, the ones of the probe design the session file names are used, else you choose. With none, the probe is created of the design of the session file's probe implant; without such an implant you can add it in BrainSTEM or let a minimal probe record be created.
- **Dates must be ISO dates** (`yyyy-mm-dd`), with a time as `HH:mm` or `HH:mm:ss`. Other spellings are reported and not sent, and BrainSTEM's date does not take their place unless you choose *Get from BrainSTEM* in a review.
- **Records you cannot read are left out.** A session can belong to a project, be linked to a data storage or have an animal that your login may not read. That field is then not compared, a note says so, and the rest is synchronized.
- **Changed on both sides** means the field is skipped unless you choose a side, or merge it where it can be merged.
- **Differences in the animal are not sent.** BrainSTEM holds the animal record, so where the session file differs, BrainSTEM's value is proposed for the session. If the session file is right, skip the row and correct the animal in BrainSTEM.

## If something goes wrong

| Message | What to do |
|:--------|:-----------|
| The BrainSTEM MATLAB client is not on the path | Add the folder of the BrainSTEM MATLAB client to the MATLAB path; see [Before you start](#before-you-start) |
| Nothing was sent. Still needed: ... | BrainSTEM requires something the session file does not say. Answer the question in the interface, pass the option it names (for example `'project'` or `'createSubject'`), or skip the fields that need it |
| ... BrainSTEM sessions have the name or storage name ... | Several sessions match the folder name. From a menu you are asked which one it is. In a script, pass `'sessionId'` with the id of the right one; the message lists them |
| BrainSTEM has no data storage named ... | The name in **Repositories** is not the name of a data storage you can read in BrainSTEM. The message lists the ones you can; correct the name in the session editor |
| This session is linked to another BrainSTEM server | You are connected to a different server than the one the session was linked on. Connect to that server, or relink the session |
| The session file cannot be synchronized (...) | A value in the session file has a form that cannot be sent or stored, for example a channel number outside the recording. The message names the field; correct it in the session editor |
| The BrainSTEM project does not use the standard field "Number of units" | The count is skipped until the field is added to the project in BrainSTEM; see [Update BrainSTEM automatically](#update-brainstem-automatically). In the review window the row is shown as skipped with this reason |
| BrainSTEM was not updated: ... you are not signed in | The processing pipeline found a linked session and no stored login. Sign in once from a BrainSTEM menu |
| BrainSTEM was not updated: ... could not be reached a moment ago | BrainSTEM did not answer, and is left alone for ten minutes so that processing does not wait for it. Nothing is lost: the next update sends what differs then |
| Not sent, because they need a review: ... | The values differ from BrainSTEM's and either both sides changed them or they were never synchronized. Choose **BrainSTEM** → **Synchronize with BrainSTEM...** once; after that they are kept up to date automatically |
| The session was not saved: ... | The session editor could not write the session file (a read-only or disconnected folder). Opened from CellExplorer, the window stays open: make the folder writable and press **Save and close** again, or save a copy elsewhere from the **File** menu |
| The session file changed while it was being synchronized | Another program saved the session file after it was read. Nothing was overwritten; synchronize again |
| A BrainSTEM write failed ... Already written, and not undone | Part of the plan was sent before the error. The message lists what was written. Correct the cause and synchronize again; the records are found by name and not created twice |

To sign in or out on a computer, choose **BrainSTEM** → **Sign in to BrainSTEM...** or **Sign out of BrainSTEM**; the menu offers the one that applies.
