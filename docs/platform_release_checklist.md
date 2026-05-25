# BenchVault Platform And Release Checklist

BenchVault is macOS-first. Windows and iPad work has started, but those
platforms should not be described as supported until they pass this checklist on
real devices or platform hosts.

## Release Gate

A release candidate should not be published until all local-file and safety
checks pass:

- `flutter test`
- `flutter analyze`
- `git diff --check`
- secret and absolute-path scan across tracked public files
- synthetic notebook seeder dry run confirms write lock
- `flutter build macos`
- `scripts/package_macos_release.sh <version>`
- GitHub Actions Windows job passes `flutter build windows`
- GitHub Actions iPadOS job passes unsigned iOS build validation
- `scripts/package_windows_release.ps1 <version>` on a Windows host
- `scripts/package_ipados_validation.sh <version>` on a macOS host
- demo-mode app launch
- quickstart PDF regenerated from `docs/user/quickstart.md`
- GitHub Actions CI passes on `main`

## macOS

Required before a public macOS build:

- Build `BenchVault.app` with `flutter build macos`.
- Launch with `scripts/run_macos_app.sh --demo`.
- Confirm first-launch credential setup does not contact LabArchives until the
  user chooses a connection action.
- Confirm manual backup readiness checks block missing credentials.
- Confirm backup folder picker works.
- Confirm Copy Original copies a file without overwriting an existing file.
- Confirm integrity warnings appear when a protected file changes.
- Confirm audit export writes Markdown, JSON, CSV, and hash-record files under
  the backup run's `audit/` folder.
- If testing closed-app scheduling, install the experimental LaunchAgent with
  `scripts/install_macos_launch_agent.sh --hour 2 --minute 0`, confirm
  `tool/backup_once.dart` writes logs under ignored local credentials, then
  remove it with `scripts/uninstall_macos_launch_agent.sh`.
- Sign and notarize the app before distributing outside local development.
- The tag workflow builds and uploads an unsigned prerelease zip. Signed and
  notarized distribution still requires Apple Developer credentials.
- Until signing and notarization are in place, public macOS release notes and
  the Quick Start must explain the Gatekeeper warning, checksum verification,
  and the `System Settings` > `Privacy & Security` > `Open Anyway` path.

## Windows

Windows now has automated build validation and prerelease zip packaging on
`windows-latest`. It should stay documented as a prerelease validation target
until this checklist is completed on real NIH Windows workstations:

- Build with `flutter build windows`.
- Package with `pwsh scripts/package_windows_release.ps1 <version>`.
- Confirm the GitHub release includes `BenchVault-Windows-v<version>-prerelease.zip`
  and `SHA256SUMS-Windows.txt`.
- Confirm folder picker paths, path separators, and relative backup paths.
- Confirm archive extraction finds `7z`, `tar`, or another supported extractor.
- Confirm LabArchives and AI keys save, load, update, and delete through
  Windows Credential Manager.
- Confirm backup-folder and disk-space preflight work on a normal user account,
  on external drives, and on common institutional storage locations.
- Confirm scheduled backup behavior while the app is open.
- Confirm Copy Original and audit export work with Windows paths.
- Add installer packaging, Authenticode signing, and endpoint/security review
  before broad Windows distribution.

## iPad

iPadOS now has unsigned build validation. The GitHub release uploads an unsigned
validation zip for signing review only; it is not an installable iPad release.
iPad should stay documented as a prerelease validation target until this is
performed on a real iPad or simulator with Files access:

- Build and launch the Flutter iOS target.
- Package the unsigned validation bundle with
  `scripts/package_ipados_validation.sh <version>`.
- If the build reports no eligible iOS destination, install the required iOS
  platform/runtime in Xcode Settings > Components and rerun the validation.
- Confirm the GitHub release includes
  `BenchVault-iPadOS-v<version>-unsigned-validation.zip` and
  `SHA256SUMS-iPadOS-validation.txt`.
- Confirm local file access through the Files app works for user-selected backup
  folders.
- Confirm read-only viewing works for backups already prepared by the desktop
  app.
- Do not enable full backup creation on iPad until LabArchives `.7z` extraction
  and SQLite parsing work without desktop command-line tools.
- Confirm LabArchives and AI keys save, load, update, and delete through iPadOS
  Keychain.
- Confirm background scheduling limits are accurately reflected in the UI and
  docs.
- Confirm large notebook rendering and search remain responsive.
- Add Apple Developer signing, provisioning profile management, entitlement
  review, and TestFlight or managed-app distribution before calling this an iPad
  release.

## Secure Storage Direction

Current app launches prefer platform-native storage for LabArchives and AI
secrets: macOS Keychain, Windows Credential Manager, and iPadOS Keychain.
Ignored local files are still used for non-secret setup metadata and test/tooling
fallback paths. Production packaging should validate secure storage behavior on
each real target before broad distribution.
