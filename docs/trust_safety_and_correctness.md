# BenchVault Trust, Safety, And Correctness Model

Last reviewed: May 20, 2026.

This document explains how BenchVault works, what evidence it creates, how it
checks backup correctness, and how it avoids changing the original LabArchives
notebooks. It is written for maintainers, lab leadership, IT/security review,
and anyone deciding how much confidence to place in a BenchVault backup.

## Plain-English Summary

BenchVault is a local backup and read-only viewer for LabArchives notebooks.
It downloads the full LabArchives backup archive, checks the original attachment
files that LabArchives reports, creates local reading/search copies, and records
digital fingerprints so later file changes are visible before review.

The app is designed to answer three questions:

- Did LabArchives return a full backup archive for this notebook?
- Did the archive contain the original attachment files that LabArchives
  reported?
- Has any protected local backup file changed since BenchVault sealed it?

BenchVault can warn when a local backup file changes after backup. It does not
make files impossible to change. A person or system with enough access to the
computer or storage location could still change local files. Stronger evidence
requires storing the exported fingerprint record, or the backup itself, in a
separate controlled or write-once records system.

For misconduct-resistant evidence against the notebook owner, a local seal alone
is not enough. BenchVault needs a witness record the notebook owner cannot edit
or delete. The first implementation is a skippable `Certify Copy` action that
opens a prepared email draft for a colleague, supervisor, SD, records staff, or
shared institutional mailbox. Stronger future routes include retained
institution mailbox, trusted timestamp authority, institution API, immutable file
server, object-lock storage, retention library, append-only log, or write-once
media under separate custody.

## What This Means For Notebook Owners And Reviewers

- Use BenchVault to create and read local backup copies of notebooks you own.
- Check the Notebook Protection status before relying on a local copy.
- If BenchVault says a notebook needs owner action, the notebook owner should
  run the backup.
- If BenchVault says `Local copy not verified`, review the details before using
  that copy as a trusted backup.
- For stronger records evidence, export the audit packet and store the hash
  record or backup copy in an approved system outside the backup folder.

## Implementation Components For Maintainers

- `lib/src/labarchives_client.dart`: typed LabArchives client. Production
  code is limited to read-only operations.
- `lib/src/backup_service.dart`: setup, readiness checks, download, extraction,
  verification, readable copy generation, integrity sealing, audit export,
  and Copy Original attachment copying.
- `lib/src/backup_parser.dart`: parses LabArchives JSON backup tables, or a
  SQLite backup layout when JSON tables are absent and `sqlite3` is available.
- `lib/src/readable_notebook_exporter.dart`: creates Markdown and search data
  from the parsed backup.
- `lib/main.dart`: macOS-first Flutter interface for setup, backup, offline
  viewing, integrity warnings, Copy Original, audit export, and search.
- `test/read_only_contract_test.dart`: regression tests that fail if production
  LabArchives code introduces mutable endpoints.
- `test/backup_service_settings_test.dart` and `test/backup_parser_test.dart`:
  regression tests for settings, parsing, search, Copy Original, audit export, and
  integrity behavior.

## Backup Flow

For each selected notebook, BenchVault follows this sequence:

1. Run readiness checks for local credentials, notebook list, backup folder
   access, disk/storage availability, archive extraction tools, read-only
   LabArchives access, search settings, and schedule state.
2. Request the LabArchives notebook backup with `json=true`.
3. Download the archive into a temporary `.part` file and move it to
   `notebook.7z` only after the HTTP response completes.
4. Extract the archive into an `extracted/` folder.
5. Parse notebook structure from LabArchives JSON tables, or from
   `notebook/db.sqlite3` when compatible.
6. Locate each reported original attachment file and compare its actual byte
   count to the LabArchives-reported attachment size.
7. Write `original_files_manifest.json` with relative paths, byte counts, and
   digital fingerprints for verified original files.
8. Write `render_notebook.json`, the safe local representation used by the
   read-only viewer.
9. Write readable/search copies under `readable/`.
10. Write `backup_record.json`.
11. Seal the backup with `integrity_manifest.json`.
12. Append the backup fingerprint to the local seal record.
13. Write a run manifest under `runs/` with per-notebook status, timing, log
    lines, skip reasons, retry metadata, and links to successful backup records.

If original attachment verification fails, BenchVault treats the notebook backup
as failed and removes that failed per-notebook run folder. This avoids presenting
an incomplete archive as a successful preservation copy.

## How Backup Correctness Is Checked

BenchVault checks correctness in several layers.

### Full-Size Archive Request

The production backup request uses LabArchives `notebook_backup` with
`json=true`. It deliberately does not pass `no_attachments=true`, because that
would create a lighter archive but break the preservation requirement for
full-size original files.

### Atomic Download Completion

The archive is streamed to `notebook.7z.part` first. Only after the response
stream finishes successfully does BenchVault move it to `notebook.7z`. This
reduces the risk that an interrupted download is mistaken for a complete backup.

This does not make downloads resumable. If the connection fails, the notebook
must be backed up again.

### Archive Extraction And Layout Parsing

BenchVault keeps the original `.7z` archive as the preservation reference and
extracts a local copy for parsing. JSON backup tables are the primary parser
path. If JSON tables are absent but a compatible `notebook/db.sqlite3` exists,
BenchVault can reconstruct tree nodes, entry parts, attachment version metadata,
and originals from SQLite.

The viewer and search files are derived from the backup. They are convenient
local reading/search formats, not replacements for the original archive.

### Original Attachment Verification

For each LabArchives entry part with attachment metadata, BenchVault tries to
find the corresponding original file under the extracted attachment tree. It
uses attachment version metadata when available and falls back to searching
inside the part's attachment directory.

For every expected original file, BenchVault records:

- relative path from the backup root,
- expected byte count,
- actual byte count,
- digital fingerprint,
- attachment part identifier,
- attachment name,
- original version when known.

A successful notebook backup requires expected originals to be present and byte
counts to match.

### Run Manifests And Failure Classification

Each run records a per-notebook outcome. Successful notebooks and skipped
notebooks can coexist in the same run. A skipped notebook does not hide prior
successful copies.

Common failures are grouped into user-visible categories such as owner
permission, authorization, storage, extraction, verification, network, setup,
and unknown.
Eligible skipped notebooks can be retried from the latest run. Owner-permission
skips are not treated as retryable because retrying cannot make a non-owner
account eligible for full-size backup.

## How Tamper-Evidence Works

After a successful backup has been downloaded, extracted, parsed, verified, and
indexed, BenchVault creates `integrity_manifest.json`.

The integrity manifest records:

- the backup identifier,
- notebook name,
- backup creation time,
- protected file count,
- protected byte count,
- digital fingerprints for protected files,
- relative paths for protected files,
- a note explaining that this is change detection, not legal certification.

Protected files include the original archive, extracted original files, render
JSON, readable/search copies, original attachment manifest, and backup record.
BenchVault excludes `integrity_manifest.json` itself and excludes `audit/`
exports so that creating an audit packet later does not make a sealed backup
appear modified.

BenchVault then appends the backup fingerprint to an ignored local seal record.
When a user opens a backup later, BenchVault verifies:

- the integrity manifest still exists,
- the current backup fingerprint matches the local seal record,
- the local seal record has not been broken through that entry,
- every protected file still exists,
- every protected file still has the expected digital fingerprint,
- no unexpected protected-file additions are present.

If a file is changed, missing, or unexpectedly added, the viewer blocks the
normal reader and shows `Local copy not verified` before the user relies on the
backup. The integrity details show the affected relative file paths.

Backup metadata paths are treated as untrusted input. Before opening or copying
attachments, BenchVault rejects paths that point outside the selected backup
folder. This helps prevent malformed local backup metadata from tricking the
viewer into opening unrelated files.

The current integrity manifest also records an `evidenceWitnessPlan` field. It is
marked `manual_email_available` today. It documents the implemented manual email
witness route and the supported future automated witness routes.

## What This Does And Does Not Guarantee

BenchVault can detect later changes to protected backup files as long as the
backup check record and local seal record have not both been rewritten. This is
useful for catching accidental changes and for preparing local audit review.

BenchVault cannot, by itself, prove originality against an attacker who can
modify all local files, alter the local seal record, replace the app, or control
the operating system. For stronger evidence, users should export the hash anchor
or audit packet and store it outside the backup folder in an institutional
records system, write-once storage location, trusted timestamp service, or other
append-only system.

The strongest current local practice is:

1. Back up with BenchVault.
2. Open the backup and confirm integrity is verified.
3. Export the audit packet.
4. Store `external_hash_anchor.txt`, or at minimum the backup fingerprint, in a
   controlled record outside the backup folder.
5. Protect the backup folder with operating-system permissions, full-disk
   encryption, institutional storage controls, and access logging where
   available.

## Future Evidence Witness Mode

BenchVault should leave room for a later Evidence Witness Mode. The mode should
create a canonical evidence seal from the integrity manifest, then send only the
seal hash or seal JSON to a destination controlled outside the notebook owner's
account. Notebook contents should stay local unless an institution explicitly
configures full-backup custody storage.

The current implemented route is manual email witnessing. The app opens an email
draft with the backup-copy fingerprint and clear scope language. Sending the
email creates a practical outside timestamped record, but BenchVault cannot prove
that the user actually sent the message unless a future route returns a receipt.

Future automated witness routes should include:

- institution-owned mailbox with retention or compliance controls,
- trusted timestamp authority,
- institution-controlled API with institutional signing key,
- immutable file-server drop folder,
- object-lock or WORM storage,
- records-managed retention library,
- append-only transparency log,
- offline write-once media under separate custody.

The viewer should eventually distinguish `Local seal`, `Certification email
prepared`, `Witness pending`, `Witnessed`, `Institution archived`, and `Warning`.
When the app says `certified backup copy`, the copy must explain that the
certification applies to the local backup copy, not the live LabArchives
notebook.

## How BenchVault Avoids Writing To Original Notebooks

BenchVault's production LabArchives access is intentionally narrow.

The production client permits only:

- browser login URL generation,
- user-access lookup,
- notebook backup download.

The LabArchives client rejects operation names with write-like prefixes such as
`add_`, `create_`, `delete_`, `insert_`, `move_`, `patch_`, `post_`, `put_`,
`remove_`, `replace_`, `restore_`, `share_`, `update_`, and `upload_`.

The backup operation also rejects unexpected options that could weaken the
backup, such as options that omit attachments.

The app never writes data back into LabArchives. In BenchVault, `Copy Original`
means copying a backed-up original file to a user-selected local folder. The
destination filename is sanitized and made unique to avoid overwriting an
existing local file.

The repository contains one write-capable script:

- `scripts/labarchives_seed_bio_test_notebook.py`

That script is only for synthetic testing notebooks. It is not part of the
production app and is locked behind explicit opt-in environment guards. The
production read-only tests are intended to catch any
accidental write capability added to the app or production client.

Important remaining boundary: BenchVault cannot stop a user from manually
editing notebooks in the LabArchives web UI after a browser login page opens.
The guarantee here is about BenchVault production code, not every possible user
action in a browser.

## Local Data And Secret Handling

BenchVault keeps sensitive operational files local. Credentials, notebook access
files, notebook indexes, backup archives, local seal records, AI keys,
source PDFs, and local backups belong in ignored local paths or platform secret
storage.

App launches prefer platform-native secret storage for LabArchives access
ID/access key and AI API keys: macOS Keychain, Windows Credential Manager, and
iPadOS Keychain. Non-secret setup details, schedules, notebook indexes, and
integrity records remain local.

Public repository docs and code should use project-relative paths only. They
must not include local absolute paths, credentials, notebook IDs, raw backup
archives, or source PDFs.

## Audit Export

The integrity banner can export a local audit packet under the selected backup
run's `audit/` folder:

- `backup_audit_summary.md`,
- `backup_audit_summary.json`,
- `integrity_files.csv`,
- `external_hash_anchor.txt`.

The audit JSON and Markdown include compact archive details such as page counts,
attachment counts, and attachment-version counts. These details help support
review without requiring users to inspect raw backup tables.

Audit exports are report files. They are useful for review and for moving the
backup fingerprint into an external record, but they are not themselves a legal
certification.

## User-Facing Safety Signals

BenchVault surfaces safety status in the UI:

- Notebook Protection status bar,
- readiness details before backup,
- read-only LabArchives access status,
- latest run summary and Notebook Protection cards,
- per-notebook skipped/success outcomes,
- owner-permission explanations for NIH context,
- integrity status before viewing a selected backup,
- integrity details for changed, missing, or unexpected files,
- audit export action,
- attachment cards showing preservation evidence and Copy Original behavior.

The goal is that a reviewer should not need to inspect raw logs to know whether
a backup is usable.

## Operational Recommendations

For routine use:

- Run BenchVault only from a trusted local account.
- Choose a backup folder outside the repository.
- Protect the backup folder with disk encryption and institutional access
  controls.
- Keep the original `.7z`, `original_files_manifest.json`,
  `integrity_manifest.json`, and `backup_record.json` together.
- Export an audit packet for important backups.
- Store the external hash anchor in a system outside the writable backup folder.
- Re-run setup when notebook ownership or access changes.
- Treat owner-permission failures as ownership/permission issues, not app
  failures.
- Keep raw backup archives and credentials out of Git.

For release review:

- Run automated tests.
- Run the read-only LabArchives access tests.
- Run secret and local-path scans.
- Verify demo screenshots use synthetic data only.
- Verify `ref/` and any source PDFs remain ignored and untracked.
- Keep limitations documentation current.

## Current Limitations Worth Remembering

- Local file-change warnings are not the same as making files impossible to
  change.
- Local integrity evidence is weaker than evidence stored in a separate
  controlled system.
- Windows and iPad work is started but not validated as release targets.
  Windows now has CI build validation plus Credential Manager and disk-space
  preflight wiring. iPad can build for signing review, but full backup creation
  is blocked in this beta until archive extraction no longer depends on desktop
  command-line tools.
- The macOS release is not yet signed or notarized.
- SQLite backup parsing depends on a local `sqlite3` command and compatible
  LabArchives schema on desktop platforms; it is not enabled for iPadOS backup
  creation in this beta.
- Binary attachment contents are preserved but not generally text-indexed.
- BenchVault does not back up external systems linked from notebook pages.
- BenchVault is not a LabArchives editor, migration tool, legal certification
  system, or institutional records-management replacement.
