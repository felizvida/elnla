# Product Features

## Backup Center

BenchVault checks credentials, notebook index, backup folder access, disk space,
archive tools, read-only LabArchives access, search settings, and schedule state
before backup. The backup run keeps per-notebook outcomes so one skipped notebook
does not hide successful copies.

## Read-Only Viewer

The viewer is built for offline review. It shows notebook structure, readable
page content, comments, attachment cards, preservation evidence, and Copy
Original actions without offering LabArchives write-back.

## Attachment Preservation

BenchVault keeps the original LabArchives archive and verifies reported original
attachments by byte size. The viewer recognizes LabArchives-viewable attachment
families and adds local summaries for additional research formats such as
archives, Sanger traces, TIFFs, media, molecular biology files, chemical files,
and instrument-style exports.

## Search

Local search covers notebook names, page paths, rendered text, comments,
attachment names, metadata, and backup dates. Optional AI-assisted search can
answer questions with citations when the user saves an OpenAI key locally.

## Integrity And Audit

Each successful backup receives an `integrity_manifest.json` with SHA-256
fingerprints for protected files. Audit export writes Markdown, JSON, CSV, and a
portable hash-anchor text file.

## Scheduling

BenchVault supports manual backup plus daily or weekly automatic backup while
the app is open. A packaged background helper remains future work.
