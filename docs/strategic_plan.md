# BenchVault Strategic Implementation Plan

Last reviewed: May 20, 2026.

BenchVault should provide reliable backup, verification, search, and offline
reading for LabArchives notebook backups. It should not try to become a
second LabArchives editor. The product advantage is focus: full-size backup,
read-only review, fast search, and clear integrity warnings.

## North Star

BenchVault should answer three user questions within seconds:

- What notebooks are protected?
- Can I trust that this local copy has not changed since backup?
- Can I find and read the exact record, attachment, sample, protocol, or
  observation I need while offline?

The app should feel quieter, faster, and more trustworthy than the original
LabArchives interface for the backup-and-review job.

## Product Principles

- Preservation first: keep the original LabArchives archive and full-size
  attachments as the evidence reference.
- Read-only by design: production code must never create, edit, upload, delete,
  or write content back to LabArchives.
- Explain before failing: every skip, warning, and failure should name the
  likely cause and the next useful action.
- Progressive disclosure: show a simple status first, then detailed backup
  records, fingerprints, paths, and logs when needed.
- Local operation: backup, browse, local search, integrity checks, and Copy
  Original should work without AI-assisted search or continuous network access after backup.
- Sensitive by default: never expose local absolute paths, notebook IDs,
  credentials, notebook access files, source PDFs, or raw backup archives in
  public assets.
- NIH-appropriate tone: restrained visual design, clear status language, no
  consumer-app drama, and no jargon where plain language works.

## Strategic Pillars

### 1. Backup Center

Goal: make backup status obvious before, during, and after a run.

Deliverables:

- Readiness checklist for credentials, notebook list age, backup folder write
  access, available disk space, archive extractor availability, optional AI
  status, and read-only LabArchives access status.
- Per-notebook backup cards with owner/backup eligibility status when known,
  last successful backup, last failure, protected bytes, attachment count, and
  integrity state.
- Backup run timeline with phases: authenticate, download, extract, parse,
  verify originals, write readable copy, seal integrity, finish.
- Failure messages for common cases: not owner, API credentials missing,
  authorization expired, extractor missing, disk full, attachment verification
  failed, network interrupted, unknown API error.
- A single primary action: `Back Up Selected`.

Definition of done:

- A user can tell whether they are ready to back up without reading logs.
- A failed notebook leaves a clear reason and a suggested next action.
- The app never hides successful notebooks because a separate notebook failed.

### 2. Offline Evidence Viewer

Goal: make backed-up notebooks easier to read than the original interface when
the task is review, audit, or retrieval.

Deliverables:

- Three-pane desktop layout: backup list, notebook tree/search results, reading
  pane.
- Page breadcrumbs, page outline, part counts, comment counts, attachment
  counts, and local backup provenance.
- Polished rendering for headings, rich text, plain text, comments, simple
  tables, and links converted to readable text with URLs.
- Attachment cards showing file family, original filename, size, checksum
  status, Copy Original action, preview status, and recommended external viewer
  when full visual inspection needs the native application.
- Integrity banner that stays visible and changes tone for verified, changed,
  legacy, missing seal, or active verification states.
- Keyboard navigation and accessible labels for common review actions.

Definition of done:

- A reviewer can move from backup run to notebook page to original attachment
  without needing to understand the archive layout.
- Viewer warnings are impossible to miss when a backup has changed.
- The viewer remains read-only and never offers a LabArchives write action.

### 3. Search And Retrieval

Goal: make finding a record dramatically faster than browsing notebook pages
manually.

Deliverables:

- Unified search across notebook names, page paths, titles, rendered text,
  comments, attachment names, attachment metadata, instrument names, sample IDs,
  and backup dates.
- Local search with filters for notebook, date, attachment family,
  verified/unverified backup state, page/comment/attachment scope, and exact
  phrase mode.
- Optional AI-assisted answer mode with clear consent language, visible
  model state, source-page links, and automatic local fallback.
- Result landing that jumps to the matching page and visually highlights the
  relevant part or attachment.
- Search index versioning so older backups can be upgraded or regenerated.

Definition of done:

- Common lab queries return useful local results without an AI key.
- AI-assisted answers always show source-page links back to backed-up
  pages.
- Search makes clear when binary attachment contents were not text-indexed.

### 4. Integrity, Provenance, And Audit Export

Goal: make originality checks understandable and exportable.

Deliverables:

- Integrity detail view with archive fingerprint, seal fingerprint, local seal status,
  protected file count, protected bytes, checked time, changed files, missing
  files, and added files.
- Exportable audit summary for a backup run in PDF, JSON, or CSV.
- Optional external hash export that users can place in institutional records,
  write-once storage, or another append-only system.
- Skippable `Certify Copy` action that opens a prepared witness email for a
  verified local backup copy.
- Future Evidence Witness Mode that can submit only a seal hash or seal JSON to a
  route controlled outside the notebook owner account.
- Clear distinction among original archive, derived render JSON, readable
  Markdown, search chunks, original attachment manifest, and integrity manifest.
- Future routes for institution mailbox, trusted timestamp authority,
  institution API, immutable file-server drop, object-lock storage, retention
  library, append-only transparency log, and write-once media.

Definition of done:

- A changed byte produces a prominent warning and an exact changed-file list.
- A reviewer can export a compact report without exposing credentials.
- Documentation explains file-change warnings without overstating them as legal
  proof.

### 5. Setup, Secrets, And Trust

Goal: make first launch safe and unsurprising.

Deliverables:

- Guided setup wizard: credentials, authorization, backup folder,
  owner-permission explanation, schedule, optional AI key, readiness check,
  ready state.
- Credential validation that does not require writing to any notebook.
- Platform-native secret storage plan: macOS Keychain first, then Windows
  Credential Manager and iPad Keychain.
- Backup-folder safety checks for writable folder, non-repository location,
  disk space, and warning when folder appears to be synced to an unsuitable
  location.
- Local-only data explainer that is concise and visible before credentials are
  saved.

Definition of done:

- First-time setup can be completed without reading developer docs.
- Secrets are protected by platform-native storage or a documented local fallback.
- Users know what is local, what uses LabArchives, and what uses AI-assisted search.

### 6. Platform And Packaging

Goal: ship a reliable app on macOS first, then expand deliberately.

Deliverables:

- macOS signed and notarized app bundle.
- Built-in or bundled archive extraction path so users do not need to install
  command-line tools manually.
- Windows build validation for archive extraction, folder picker, credential
  storage, scheduled backup behavior, and installer packaging.
- iPad feasibility pass for archive extraction, Files integration, background
  scheduling limits, secure storage, and offline viewer performance.
- Release checklist covering screenshots, docs, smoke tests, secret scans,
  read-only LabArchives access tests, and demo-mode screenshots.

Definition of done:

- macOS users can install and run without developer tooling.
- Windows/iPad are not advertised as supported until end-to-end validation
  passes on those platforms.

### 7. Documentation And Adoption

Goal: make the app understandable to records-focused lab users and maintainers.

Deliverables:

- Quickstart kept short and printable.
- Limitations document kept blunt and current.
- Developer reference kept compact and relative-path only.
- Visual demo with synthetic data only.
- Troubleshooting guide organized by symptoms, not by internal code modules.
- A one-page PI/lab-chief explanation of owner-only backup rights.

Definition of done:

- Users understand owner-only backup rights before their first failure.
- Docs never contain real credentials, raw notebook IDs, local absolute paths, or
  source PDF contents.

## Sequenced Roadmap

### Phase 0: Safety Baseline

Status: implemented for the current repo. Production read-only access rules,
seeder opt-ins, local credential rules, limitations docs, and regression tests
are in place.

- Enforce production read-only LabArchives operation rules.
- Gate synthetic test-notebook writer behind explicit opt-ins.
- Keep credentials, source PDFs, notebook IDs, and raw backups out of Git.
- Document implementation limitations.
- Add regression tests for read-only behavior.

Exit criteria:

- Tests fail if production LabArchives code introduces write operations.
- Public docs explain read-only behavior and current limitations.

### Phase 1: Backup Center Upgrade

Target outcome: a user can understand backup readiness and failures without
opening logs.

Status: started. The Backup Center now checks local credentials, notebook list,
backup folder access, disk space, archive extraction, read-only LabArchives
access, AI-assisted search configuration, and schedule state before backup starts.
Backup runs also preserve per-notebook outcomes, skip reasons, successful backup
records, and run logs. The backup pane shows the latest run summary,
per-notebook outcome rows, and a detail dialog with suggested next actions. It
also shows notebook status cards that combine latest outcome, prior local
copies, and original-attachment verification state. Run records now include
queue position and per-notebook timing so a future cancellation UI can be added
without changing the record shape. The latest-run summary can retry eligible
skipped notebooks, while owner-permission failures remain informational because
a retry cannot make a non-owner account eligible for full-size backup.

Implementation tasks:

- Expand the `PreflightCheck` model and service as new readiness checks become
  useful.
- Continue refining the backup dashboard summary strip as more metadata becomes
  available.
- Continue enriching persistent per-notebook backup status cards with integrity
  recheck state and attachment counts.
- Continue expanding stable user-facing failure categories.
- Continue preserving run-level logs in local backup metadata without storing
  credentials.
- Add cancellation and resumability research after the current atomic download
  path has been tested against very large notebooks.

Exit criteria:

- Manual backup shows readiness, progress, per-notebook outcome, and next action
  for each failure.

### Phase 2: Evidence Viewer Upgrade

Target outcome: backed-up notebooks are easy to read and verify offline.

Status: implemented for the first production slice. Attachment cards expose
original-file preservation, LabArchives-viewable status, reported byte size,
BenchVault preview status, reported byte size, relative original file path, and
a Copy Original action. The reader shows page breadcrumbs,
part/comment/attachment counts, and a compact page outline. The viewer also
exposes an integrity detail dialog. The parser now records attachment
uploaded/original version metadata and preserved thumbnail paths when those are
present in the backup. BenchVault now previews LabArchives-viewable attachment
families with visual or domain-specific renderers where possible, including
tables, sequence viewers, molecule sketches, Jupyter cell cards, spreadsheet
tables, Quick Look thumbnails, and structured package/file views.

Implementation tasks:

- Refine the wide and narrow layouts around backup list, notebook tree, and
  reading pane.
- Continue refining page breadcrumbs and local page outline.
- Improve rich-text/table rendering without executing active content.
- Continue redesigning attachment cards around preview, preservation, Copy
  Original, and provenance.
- Add a richer integrity drawer or export flow after the current detail dialog.

Exit criteria:

- A demo notebook page with text, comments, links, and attachments is easier to
  review in BenchVault than in the raw LabArchives export.

### Phase 3: Search Upgrade

Target outcome: search becomes the fastest way to retrieve evidence.

Status: implemented for the first production slice. Local search and
AI-assisted answer mode is available, with filters for all content, page
text, attachments, comments, exact phrase, and verified backups only. Search
result selection lands on the matching backed-up page and highlights likely
matching entry parts.

Implementation tasks:

- Continue improving result grouping.
- Add result-to-page highlighting.
- Improve index metadata for sample IDs, instruments, attachment families, and
  dates.
- Continue refining AI-assisted search consent/status UI.
- Add search-index migration/version checks.

Exit criteria:

- Local search finds expected records in the synthetic notebook across titles,
  comments, attachment names, and rendered text.

### Phase 4: Audit Export And Provenance

Target outcome: integrity evidence can leave the app cleanly.

Status: implemented for the first production slice. The viewer exposes an
integrity detail dialog with backup-record path, local seal state, checked file
count, checked bytes, backup fingerprints, and changed, missing, or unexpected
files. It can export a local audit packet with Markdown, JSON, CSV, and a
portable external hash-anchor text file under the backup run's `audit/` folder.
The audit packet now includes compact archive details for support review: source
layout, tree counts, entry-part counts, attachment counts, thumbnail counts, and
part-type counts.

Implementation tasks:

- Continue improving backup-run audit report generation.
- Continue improving JSON/CSV export for manifests and verification summaries.
- Add `evidence_seal.json`, witness receipts, and route-specific external
  submission workflows for exported hashes or seal packages.
- Add changed-file comparison view.

Exit criteria:

- A verified backup can produce a concise audit packet without exposing secrets.

### Phase 5: Secure Storage And Packaging

Target outcome: macOS installation and credential handling feel professional.

Implementation tasks:

- Move credentials to macOS Keychain with migration from local env files.
- Bundle or validate archive extraction dependencies.
- Sign and notarize macOS app.
- Keep the release smoke-test checklist current.

Status: partially implemented. The app has first-launch credential setup,
macOS Keychain-backed secret storage with local fallback, owner-permission
explanation, backup folder selection, schedule setup, and a release smoke-test
script. Signing, notarization, installer work, and non-macOS secure stores
remain external release tasks. JSON LabArchives archives remain the primary
path, with SQLite archive parsing now available through the local `sqlite3`
command when JSON tables are absent. The app now has a skippable `Certify Copy`
action that prepares an email draft for witnessing a verified local backup-copy
fingerprint.

Exit criteria:

- A non-developer macOS user can install, set up, back up, and view offline with
  no command-line work.

### Phase 6: Windows And iPad Validation

Target outcome: platform claims match reality.

Implementation tasks:

- Keep Windows CI build/package validation green, then validate archive
  extraction, file paths, credential storage, folder picker, signing, installer
  packaging, and workstation behavior on real Windows hosts.
- Keep iPadOS unsigned CI build/package validation green, then validate Files
  access, secure storage, archive extraction feasibility, UI ergonomics,
  background limits, Apple signing, and TestFlight or managed-app distribution.
- Update docs and limitations based on real platform behavior.

Status: CI validation and release packaging are in place for Windows and
unsigned iPadOS validation builds. These platforms remain prerelease validation
targets until tested on their respective hosts/devices with signing and storage
workflows complete.

Exit criteria:

- Each platform has a documented support level backed by a working smoke test.

## Immediate Next Sprint

Recommended next implementation order:

- Enrich notebook status cards with per-card integrity recheck state once that
  can be computed cheaply.
- Harden the experimental LaunchAgent path with signed helper packaging, better
  missed-run handling, and user-facing failure notifications.
- Add richer search result grouping and search-index version migration.
- Expand Evidence Witness Mode beyond manual email drafts, starting with
  seal-package export and receipt storage before any automated network submitter
  is enabled.
- Continue platform-native secure storage beyond macOS Keychain.
- Decide whether the experimental LaunchAgent should become a packaged helper or
  remain a developer/support tool.

This sprint gives the largest UX improvement while preserving the read-only
backup core.

## Success Metrics

- Time from first launch to first successful backup is under 5 minutes for a
  prepared notebook owner.
- A skipped non-owned notebook produces an understandable owner-permission
  message.
- A changed protected file produces a visible warning before the user reads the
  backup.
- Local search returns useful results for sample IDs, instruments,
  protocols, page titles, comments, and attachment names.
- Demo screenshots contain only synthetic data.
- Repository scans find no local absolute paths, credentials, raw backups,
  source PDFs, or notebook IDs.
- Production tests fail on LabArchives write-operation introduction.

## Risks To Manage

- LabArchives archive layout may change. Keep parser tests and fixture archives
  current.
- Large notebooks may expose performance and storage issues. Add benchmarks
  before broad deployment.
- Credential storage needs platform-specific care. Do not overstate security
  until Keychain or equivalent storage is implemented.
- Integrity warnings can be misunderstood as legal proof. Keep change-warning
  language precise.
- AI-assisted search can create policy concerns. Keep it optional,
  source-referenced, limited to selected excerpts, and easy to disable.

## Non-Goals

- Editing LabArchives notebooks.
- Replaying or restoring records back into LabArchives.
- Replacing institutional records-management systems.
- Running active content from backed-up attachments.
- Guaranteeing legal admissibility by itself.
- Advertising Windows or iPad as fully supported before validation.
