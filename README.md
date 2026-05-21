![BenchVault banner](docs/assets/benchvault-banner.svg)

# BenchVault

BenchVault is a macOS-first LabArchives backup and read-only viewer for
electronic lab notebooks. Eligible users can use it to preserve the
full-size LabArchives archive, verify original attachment files, and browse
backed-up notebooks without writing anything back to LabArchives.

This build is for the FedRAMP-authorized LabArchives environment used at NIH.
BenchVault uses the shorter name `LabArchives` in the app and user documents.

## Why It Exists

LabArchives is the working notebook system, but there is no trivial way to make
a complete, local, inspectable backup of the LabArchives notebooks that already
exist. Vendor assurance that online notebooks are protected is useful, but it
does not solve the backup problem. A hosted copy is not the same as an
independent preservation copy: accounts and permissions can change, exports can
fail, services can be unavailable, and a lab transition or review may need files
that are already under local or institutional control.

There are also ordinary moments when an offline viewer is the difference between
having the record and waiting for access: the LabArchives site may be down, the
Internet may be down, a traveler may be somewhere with no reliable Wi-Fi, or a
review may happen in a room where network access is limited.

LabArchives' web UI does offer `Create Offline Notebook`, which generates a
read-only HTML ZIP for offline viewing. That is useful, but it is not the same
as a full-size preservation backup: LabArchives documents that files larger than
250 MB are not included in that offline export, and local testing has also found
attachment edge cases where export behavior matters.

BenchVault fills that gap. It downloads the full-size LabArchives archive when
the signed-in account is allowed to do so, checks that reported original
attachments came through, records local file fingerprints, and gives the lab a
read-only offline viewer for the backed-up copy.

## For Notebook Owners

Use BenchVault when you need a local, read-only preservation copy of LabArchives
notebooks you own. The app helps you:

- Choose where backups should be stored.
- Back up eligible notebooks.
- See which notebooks were backed up, skipped, or need owner action.
- Confirm expected original attachment files were preserved.
- Read and search backed-up notebooks offline.
- Get a warning if a protected local backup file changes later.

Start with the [Quickstart PDF](docs/user/BenchVault_Quickstart.pdf).

## macOS Beta Warning

Current macOS beta builds are unsigned and not notarized yet. macOS may say it
cannot verify `BenchVault.app` and may offer to move it to the Trash. Only
bypass that warning for a release you intentionally downloaded from this GitHub
repository. When the release includes `SHA256SUMS-macOS.txt`, compare the
downloaded zip checksum before opening it.

To launch an unsigned beta on macOS: unzip the release, move `BenchVault.app` to
`Applications` or another folder you control, then use `System Settings` >
`Privacy & Security` > `Open Anyway`. If that button is not visible,
Control-click `BenchVault.app`, choose `Open`, then confirm.

## Try The Demo Backup

BenchVault includes a synthetic NICHD-style notebook copy that can be opened
before LabArchives setup. The demo is designed to show the product at full
strength:

- A preview gallery with CSV, FASTA, Sanger trace, SnapGene-style DNA, SDF
  chemistry, PDF, Excel, Jupyter, TIFF, PNG, ZIP, and media attachments.
- A verified local integrity seal so `Certify Copy` can prepare the same
  witness-email draft used for real backup copies.
- An AI-assisted search showcase with links back to source pages, plus the local
  fallback search path that works without an AI key.

## Screenshots

![BenchVault notebook search with AI-assisted option](docs/assets/screenshots/benchvault-ai-search.png)

![BenchVault read-only viewer](docs/assets/screenshots/benchvault-viewer.png)

![BenchVault automatic backup schedule](docs/assets/screenshots/benchvault-schedule.png)

## Technical Capabilities

- Prompts for LabArchives credentials on first launch.
- Lets the user choose the local folder for routine backup copies.
- Checks credentials, notebook access, backup folder access, storage space,
  archive extraction, read-only LabArchives access, search settings, and
  schedule state before backup starts.
- Shows the result for each notebook: backed up, skipped, or needs review.
- Backs up every notebook the authenticated user owns and can back up through
  the LabArchives API.
- Uses LabArchives only for sign-in, notebook access lookup, and notebook backup
  download; it does not add, update, delete, upload, or write content back to
  LabArchives.
- Keeps the original LabArchives `.7z` archive for preservation.
- Extracts and indexes notebook pages for local read-only viewing.
- Shows page breadcrumbs, page counts, comment counts, attachment counts, and a
  compact page outline in the offline reader.
- Writes a separate easy-to-read copy and search data for every successful
  backup.
- Provides notebook search with local matching by default and optional
  AI-assisted answers when the user saves an AI API key locally,
  including filters for text, attachments, comments, exact phrase, and verified
  backups.
- Recognizes LabArchives attachment families in the viewer, including browser
  images, text/tabular files, PDFs, Office documents, Jupyter notebooks,
  SnapGene/sequence files, chemical structure files, media, archives, and
  unknown custom formats.
- Previews LabArchives-viewable attachment families with visual or
  domain-specific views where possible: image previews, table previews,
  sequence viewers, Sanger trace chromatograms, molecule sketches, Jupyter cell
  cards, spreadsheet table previews, Quick Look thumbnails, format-specific
  PDF/Office/TIFF/media fallback cards, and structured file lists for packages.
- Shows attachment preservation evidence in the viewer, including original file
  preservation, LabArchives-viewable status, BenchVault preview status, byte
  size, and a Copy Original action.
- Verifies reported original attachment files by byte size before marking a
  notebook backup successful.
- Retries eligible skipped notebooks from the latest run while leaving
  owner-permission skips as clear owner guidance.
- Records digital fingerprints for each successful backup and warns in the
  viewer if any protected backup file changes later.
- Exports local audit summaries for backup runs as Markdown, JSON, CSV, and a
  short external hash record without exposing credentials.
- Offers a skippable `Certify Copy` action that opens a prepared witness email
  for a verified local backup-copy fingerprint.
- Ships with a synthetic demo backup so users can try read-only review,
  attachment previews, Certify Copy, and AI-assisted search with source
  references before connecting LabArchives.
- Stores credentials, notebook access records, notebook IDs, schedules, and
  backups locally or in the user-selected backup folder.
- Supports manual backup plus daily or weekly scheduled backup while the app is
  open.

## Platform Strategy

- macOS is the first target and primary development environment.
- Windows support is started through Flutter and now has GitHub Actions build
  and prerelease packaging validation.
- iPad support is started through Flutter iOS and now has GitHub Actions
  unsigned build validation for Apple signing review.
- Shared LabArchives, backup, parsing, and verification logic stays in Dart so
  platform-specific code remains small.
- Visual styling uses an NIH/HHS-aligned palette: federal blue as the primary
  action color, gold as a restrained secondary accent, and cool grays for
  dense notebook review surfaces.

Current status:

| Platform | Status |
| --- | --- |
| macOS | Native Flutter `.app` builds, runs, and is packaged by the tag release workflow. |
| Windows | CI builds and packages a prerelease zip on `windows-latest`; real workstation validation and installer signing are still pending. |
| iPad | CI builds an unsigned iPadOS validation app; real device/TestFlight release still requires Apple signing and entitlement review. |

## Repository Layout

```text
docs/
  strategic_plan.md
  implementation_limitations.md
  assets/
    benchvault-banner.svg
    screenshots/
  developer/
    labarchives_gov_api_reference.md
  user/
    BenchVault_Quickstart.pdf
    quickstart.md
lib/
  main.dart
  src/
scripts/
test/
tool/
```

## Documentation

- [Quickstart PDF](docs/user/BenchVault_Quickstart.pdf)
- [Quickstart source](docs/user/quickstart.md)
- [GitHub Pages documentation site](https://felizvida.github.io/elnla/)
- [Trust, safety, and correctness model](docs/trust_safety_and_correctness.md)
- [Strategic implementation plan](docs/strategic_plan.md)
- [Implementation limitations](docs/implementation_limitations.md)
- [Platform release checklist](docs/platform_release_checklist.md)
- [LabArchives API working reference](docs/developer/labarchives_gov_api_reference.md)
- [Release notes](docs/releases)
- [Documentation index](docs/README.md)

The original LabArchives API source PDF is intentionally kept local under
`local_docs/` and is ignored by Git. The compact developer reference is the
tracked substitute used during implementation.

## Current Limitations

BenchVault is macOS-first and focused on LabArchives backup/offline viewing.
It is not a LabArchives editor, legal certification system, write-once storage
system, or background service. Auto backups currently run only while the
app is open, readable views simplify some LabArchives formatting, and Windows
and iPad support still need real-device/platform validation beyond CI builds. See the
[implementation limitations](docs/implementation_limitations.md) for the full
list.

## License

Apache-2.0. See [LICENSE](LICENSE).

## Local-Only Data Rules

- Use paths relative to the project root in tracked files.
- Never commit machine-specific absolute paths.
- Never commit real credentials, tokens, access keys, local auth XML, notebook
  IDs, downloaded source PDFs, or raw notebook backups.
- Keep local setup files under ignored paths such as `local_credentials/`,
  `local_docs/`, `.env.local`, or a user-selected backup folder outside the
  repository.
- Commit placeholder templates only when examples are needed.

## Development

```sh
flutter analyze
flutter test
flutter build macos
scripts/run_macos_app.sh
```

Useful helper commands:

```sh
python3 scripts/labarchives_auth_flow.py --email your.email@example.gov --open-browser
dart run tool/backup_once.dart
python3 tool/build_quickstart_pdf.py
scripts/release_smoke_check.sh
scripts/package_macos_release.sh <version>
pwsh scripts/package_windows_release.ps1 <version>
scripts/package_ipados_validation.sh <version>
```

Release automation:

- `.github/workflows/ci.yml` runs tests, analyzer, safety scans, seeder dry-run,
  macOS build, Windows build, and unsigned iPadOS build validation on push and
  pull request.
- `.github/workflows/release.yml` runs on `v*` tags, creates or updates the
  GitHub prerelease, then uploads macOS, Windows, and unsigned iPadOS validation
  assets with platform-specific checksum files.
- The iPadOS validation zip is a build artifact for signing review. It is not an
  installable iPad release without Apple Developer signing, provisioning, and
  distribution through an approved channel.

The synthetic test-notebook seeder is intentionally write-capable and is locked
behind a double opt-in so it cannot be run accidentally:

```sh
BENCHVAULT_ALLOW_LABARCHIVES_TEST_WRITES=YES_WRITE_SYNTHETIC_TEST_NOTEBOOK \
  python3 scripts/labarchives_seed_bio_test_notebook.py \
  --i-understand-this-writes-to-labarchives-test-notebook
```

For clean public screenshots, use **Open Demo Backup** on the setup screen or
run the app with demo data:

```sh
scripts/run_macos_app.sh --demo
```
