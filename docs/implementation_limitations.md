# BenchVault Implementation Limitations

Last reviewed: May 25, 2026.

This document lists what BenchVault does today and where it still has limits.
It is meant to help notebook owners, records staff, IT/security reviewers, and
maintainers decide how to use the app responsibly.

## Scope

- BenchVault is a backup and offline-viewing app. It is not a LabArchives
  editor, synchronization client, migration tool, or disaster-recovery restore
  system.
- The production app does not write copied data back to LabArchives. `Copy
  Original` means copying a backed-up original file to a local folder.
- The app currently targets the FedRAMP-authorized LabArchives environment used
  at NIH, hosted at `api.labarchives-gov.com`. It is not configured for other
  LabArchives regions or deployments.
- The app does not implement LabArchives Scheduler or Inventory backup.
- The app does not back up external systems referenced by links inside a
  notebook, such as cloud storage folders, institutional data repositories, LIMS
  records, imaging databases, or sequence archives. It preserves the link text
  and URL when those appear in backed-up notebook content.

## Read-Only Safety

- Production LabArchives access is limited to browser login, notebook access
  lookup, and full notebook backup download. This reduces accidental-write risk,
  but it should still be protected by review, testing, and institutional
  controls.
- The repository includes one intentionally write-capable helper,
  `scripts/labarchives_seed_bio_test_notebook.py`, for synthetic integration
  notebooks. It is locked behind an environment guard and an explicit
  acknowledgement flag. It is maintainer-only and is not part of the production
  app.
- The app cannot prevent a user from taking unrelated actions in the LabArchives
  web UI after the browser login page opens.
- The read-only promise is enforced by code review, tests, allowed LabArchives
  operations, and documentation. It does not replace network-level controls,
  institutional policy, or LabArchives-side permissions.

## Permissions And Notebook Eligibility

- Full-size LabArchives notebook backup is owner-only in the NIH context.
  A notebook that is visible to an account may still fail backup if the account
  is not the owner.
- BenchVault can report skipped notebooks, but it cannot grant backup rights or
  determine institutional ownership beyond what LabArchives returns.
- The notebook list is captured during setup from the LabArchives user-access
  response. If ownership or access changes later, setup must be run again before
  the local list reflects the change.

## Backup Coverage

- Backup depends on LabArchives `notebook_backup` with `json=true`. If
  LabArchives changes the archive layout or omits data from that export,
  BenchVault can only process what the archive contains.
- BenchVault does not currently import LabArchives web UI `Create Offline
  Notebook` ZIP/HTML exports. That export is useful for LabArchives' own
  offline viewing, but it is a different format from the API backup archive and
  is not full-size preservation: LabArchives documents that files larger than
  250 MB are not included.
- BenchVault keeps the `.7z` archive and derived local files. It does not
  currently create a second offsite copy, write-once copy, cloud-object-lock
  copy, or institutional records-management deposit.
- The app verifies original attachment files that are listed in
  `entry_parts.json` with attachment metadata. It cannot verify files that
  LabArchives does not list or does not include in the backup archive.
- A known LabArchives behavior observed during testing is that no-extension
  attachment names were accepted by LabArchives but omitted from the backup
  archive. BenchVault treats missing originals as a backup failure.
- Failed per-notebook backup attempts are removed from the backup folder after
  failure. The user sees the skip reason in the log, but partial failed files
  are not kept for later forensic review.
- Downloads are streamed into a temporary `.part` archive and moved into place
  only after the HTTP response completes, reducing the chance that an interrupted
  download is mistaken for a finished archive.
- Backups are full-run copies, not incremental or resumable downloads. Large
  notebooks may take time and storage, and an interrupted backup must be run
  again.
- Backup downloads use a longer server-preparation window than setup/login
  requests, but extremely large notebooks can still fail if the network stalls
  or LabArchives does not complete the archive response.
- The latest run can retry eligible skipped notebooks. Owner-permission failures
  are not treated as retryable because only notebook owners can download
  full-size backups.
- The app does not yet implement retention rules, deduplication, quota warnings,
  checksum export to external media, or automatic offsite replication.

## Archive Extraction

- The implementation relies on local command-line extractors and tries `bsdtar`,
  `tar`, then `7z`. If none of those can read the LabArchives `.7z` archive on
  the current platform, backup parsing will fail after download.
- iPadOS backup creation is blocked in this beta because iPad apps cannot rely
  on desktop command-line archive tools. iPad work should use read-only backups
  already prepared and verified by the macOS or Windows app until a pure app
  extraction path is implemented.
- JSON backup tables are the primary parser path. If JSON tables are absent but
  `notebook/db.sqlite3` is present, BenchVault can parse a SQLite layout through
  the local `sqlite3` command on desktop platforms. If `sqlite3` is unavailable,
  if the schema differs materially, or if the archive is opened on iPadOS,
  SQLite parsing will fail with a compatibility message.
- Extraction errors are reported as backup failures. BenchVault does not repair
  corrupt archives.
- The original `.7z` archive is retained for successful backups, so unsupported
  viewer parsing does not necessarily mean the preservation archive is missing.

## Read-Only Viewer

- The viewer is optimized for offline review, not pixel-perfect reproduction of
  the LabArchives web UI.
- Rich text is converted to safe readable text. Formatting such as complex
  tables, colors, embedded styling, layout, and some special characters may be
  simplified.
- HTML anchors are preserved as `label (URL)` text, but active HTML behavior is
  not run.
- HTML and SVG attachments use a rendered platform preview when available. The
  viewer does not run embedded scripts or remote resources.
- The parser currently labels known part types for headings, rich text, plain
  text, and attachments. Unknown entry-part types are preserved as generic entry
  parts when possible, but they may not receive specialized rendering.
- Empty pages or unusual LabArchives tree structures may not appear exactly as
  they do in LabArchives because the viewer infers readable pages from backed-up
  entry parts.
- The viewer does not currently expose every possible LabArchives audit trail,
  revision history, page-signature state, widget behavior, or permission detail
  that may exist in the source system.
- Page breadcrumbs, counts, and outlines are generated from the backed-up tree
  and entry-part order. They are navigation aids, not a replacement for
  LabArchives' complete provenance model.

## Attachments

- BenchVault preserves original files when the full-size backup archive includes
  them, and records attachment version and thumbnail paths when the backup
  exposes them. It previews LabArchives-viewable attachment families with visual
  or domain-specific renderers where possible, and can save originals to a
  chosen local folder.
- Current specialized previews include images, CSV/TSV-style tables,
  FASTA/FASTQ/GenBank sequence viewers, Sanger trace chromatogram previews,
  MOL/SDF molecule sketches, Jupyter cell cards, XLSX worksheet tables,
  archive/package file lists, macOS Quick Look thumbnails for supported PDF,
  Office, TIFF, media, HTML, SVG, and similar files, and format-specific visual
  fallback cards when Quick Look cannot render a thumbnail. SnapGene/Geneious
  binaries, binary chemical files, archives, and custom instrument exports still
  use metadata views when a safe full renderer is not available.
- The app does not parse text out of Office documents, PDFs, images, SnapGene
  binaries, media, compressed archives, or proprietary instrument files for
  search.
- Jupyter notebooks receive a lightweight cell-card preview, not a full notebook
  execution environment.
- The viewer does not execute scripts, macros, embedded HTML, remote resources,
  notebooks, or instrument workflows from backed-up attachments.
- Generated thumbnail previews are macOS-first through the system Quick Look
  service. Windows and iPad keep the domain-specific preview or metadata
  fallback until platform-native thumbnail generation is implemented.
- Saved original filenames are sanitized and made unique in the selected
  destination folder, so the local filename may differ slightly from the
  original path when needed to avoid overwriting.

## Search

- Local search uses word matching, phrase matching, and typo-tolerant matching.
  It is not a full semantic search system.
- AI-assisted search uses selected notebook excerpts and attachment metadata
  when an API key is configured. Users should not enable it for content that
  policy forbids using with external AI services.
- The AI-assisted answer is an aid for finding relevant backed-up pages.
  It is not a scientific, legal, or records-management determination.
- Search is built from the readable backup copy. Attachment contents that are
  not converted into text are not searched beyond their names, paths, sizes, and
  metadata.
- Search filters narrow the local corpus by page text, attachment metadata,
  comment-bearing pages, exact phrase, or verified backup state. Comment search
  currently narrows to pages with comments, then searches the page excerpt.
- Search results depend on the quality of the extracted text. Any text lost
  during LabArchives export or safe rendering will not be searchable.

## Integrity And Evidence

- Integrity checks can warn when protected files change after backup, but they
  cannot prevent file changes on a writable filesystem.
- The local seal record is also a local file. If someone can alter both the
  backup folder and the local seal record, BenchVault cannot prove originality
  by itself.
- BenchVault is not a legal certification system and does not replace formal
  chain-of-custody, records retention, e-signature, litigation-hold, or
  institutional evidence procedures.
- The current seal uses SHA-256 digital fingerprints and local record chaining.
  It does not timestamp with an external trusted timestamp authority, notarize
  records, or anchor hashes in an external append-only log.
- Evidence witnessing currently supports a manual email draft only. The user must
  review and send the message. BenchVault does not connect to an email server,
  confirm delivery, or retrieve mailbox retention/audit records.
- Automated external witness routes are planned but not configured. The code
  reserves route metadata for institution-owned mailbox, trusted timestamp
  authority, institution API, immutable file-server drop, object-lock storage,
  retention library, append-only transparency log, and offline write-once media.
  None of those automated routes submit data today.
- A local-only seal cannot prevent or disprove tampering by a notebook owner who
  controls the computer, app installation, backup folder, local clock, and local
  seal ledger. Misconduct-resistant evidence requires at least one witness record
  outside that owner's control.
- Backup metadata paths are treated as untrusted. BenchVault rejects absolute
  paths, drive-letter paths, UNC-style paths, `..` traversal, and symlink targets
  that resolve outside configured backup folders. This protects the viewer and
  Copy Original flow from malformed local metadata, but it does not protect
  against a fully compromised operating system or malicious replacement of the
  application itself.
- Derived files such as `render_notebook.json`, readable Markdown, and search
  data are convenience views. The LabArchives `.7z` archive and manifests
  should remain the preservation reference.
- Audit exports are generated report files under `audit/` and are excluded from
  the protected-file set so exporting a report does not make a sealed backup
  appear changed. The external hash anchor is a portable text record, but
  BenchVault does not itself submit it to an external timestamp authority or
  institutional system.

## Credentials And Local Security

- App launches use platform secret storage where this build provides a native
  channel: macOS Keychain, iPadOS Keychain, and Windows Credential Manager.
  BenchVault keeps non-secret setup metadata, UID files, notebook access files,
  schedules, and integrity records in ignored local files. They are not pushed
  to GitHub by design.
- Existing local or legacy secret records are migrated to the current platform
  secret label on a best-effort basis when read. If migration is not possible,
  BenchVault still uses the existing readable secret instead of blocking setup
  or backup.
- On macOS and Linux-like systems, BenchVault attempts owner-only file
  permissions for local credential files. On Windows this permission-hardening
  path is not currently implemented.
- Hardware-backed secure storage details depend on the operating system and
  device policy. BenchVault does not provide its own encrypted vault.
- Backup archives and readable copies are not encrypted by BenchVault. The
  selected backup folder must be protected by the operating system, disk
  encryption, institutional storage controls, or other local security measures.
- The app does not currently implement automatic credential rotation,
  revocation, secret scanning, remote wipe, or multi-user local account
  separation.

## Scheduling

- Auto backups run only while the BenchVault app is open. There is no
  production macOS LaunchAgent, Windows Task Scheduler integration, iPad
  background task, or server-side scheduler. The repository includes an
  experimental macOS LaunchAgent installer that runs the local backup tool, but
  it is not a signed packaged helper.
- Missed scheduled runs are not currently replayed as a separate catch-up
  queue. The next run is scheduled when the app is active and setup is ready.
- Scheduled backup frequency is currently daily or weekly. There is no monthly,
  hourly, custom cron, blackout-window, or retention-policy UI.

## Platform Support

- macOS is the only platform currently built and exercised as the primary
  target.
- Windows support now has GitHub Actions build validation and prerelease zip
  packaging on `windows-latest`; Credential Manager and disk-space preflight are
  wired, but extractor availability, file-picker behavior, installer packaging,
  signing, and real workstation testing still need validation on Windows.
- iPad support now has GitHub Actions unsigned build validation and an unsigned
  validation zip. Credential storage is wired to iPadOS Keychain, but full
  backup creation is intentionally blocked until LabArchives `.7z` extraction
  and SQLite parsing no longer depend on desktop commands. Files app access,
  document picking, background scheduling, Apple signing, provisioning, and
  real-device testing must be completed before it can be considered supported.
- The app is not currently distributed as a signed, notarized, managed, or
  institutionally packaged installer. macOS may block the unsigned beta copy
  until the user explicitly allows it in `System Settings` > `Privacy &
  Security` or opens it with Control-click > `Open`. Users should only bypass
  that warning for a release they intentionally downloaded from the project
  GitHub release page, and should verify `SHA256SUMS-macOS.txt` when a checksum
  file is provided.

## Testing Limits

- The synthetic integration notebook is large and varied, but it is still
  generated test data. It cannot cover every LabArchives widget, institutional
  configuration, legacy notebook, or proprietary instrument file.
- Automated tests cover parsing, settings, local search, integrity checks,
  Copy Original behavior, and read-only LabArchives access rules. They do not
  exercise every real LabArchives server behavior on every run.
- Screenshots use demo data and should not be treated as evidence that a real
  notebook backup was complete.
- The current project does not include performance benchmarks for very large
  notebook archives, thousands of attachments, low-disk conditions, network
  interruption, or simultaneous multi-user operation.

## Developer Tooling

- The quickstart PDF builder uses Python ReportLab from the available local
  Python environment. The repository does not yet pin a Python virtual
  environment or requirements file for documentation builds.
- Flutter dependencies are managed by `pubspec.yaml`. GitHub release automation
  packages macOS, Windows, and unsigned iPadOS validation artifacts on `v*`
  tags, but code signing, notarization, installer packaging, and managed
  distribution are not complete.
- The local auth helper and synthetic seeder are scripts for development and
  testing. They are not end-user interfaces.
