# BenchVault Documentation

This folder holds the project documentation and public visual assets. Everything
here uses paths relative to the project root. Source PDFs, credentials, notebook
IDs, and raw backup files stay local and are not committed.

Most notebook owners should start with the Quickstart PDF. The rest of this
folder is mainly for records staff, IT/security review, release review, and
maintainers.

The public Sphinx documentation site is deployed through GitHub Pages at
`https://felizvida.github.io/elnla/`. Its source lives in `docs_site/`.

## Start Here

- `user/BenchVault_Quickstart.pdf`: printable quickstart for notebook owners and
  records staff.
- `user/quickstart.md`: source for the quickstart PDF.

## Records, IT, And Support Review

- `implementation_limitations.md`: current limits, including what BenchVault
  backs up, what the viewer can show, search limits, local security,
  scheduling, and platform support.
- `trust_safety_and_correctness.md`: how BenchVault checks backups, warns about
  changed local files, and avoids writing to LabArchives.
- `evidence_witness_architecture.md`: future design for institution-controlled
  witness routes such as retained mailbox, trusted timestamping, immutable file
  servers, object-lock storage, retention libraries, append-only logs, and
  write-once media.

## Product And Release Planning

- `strategic_plan.md`: phased product and engineering roadmap for making
  BenchVault a first-class backup, verification, search, and offline-review
  experience.
- `visual_identity.md`: visual identity rules for the product mark, color use,
  icon grammar, and public screenshot hygiene.
- `platform_release_checklist.md`: macOS release checklist plus Windows and iPad
  validation steps, including packaging and signing limits.

## Maintainer References

- `developer/labarchives_gov_api_reference.md`: compact implementation
  reference distilled from the LabArchives GOV API notebook PDF.
- `developer/reference_project_lessons.md`: reference-project lessons and the
  rules BenchVault follows before borrowing those ideas.
- `releases/`: tracked release notes used for GitHub release entries.
  Latest local notes: `releases/v1.0.9.md`.
- Backup reading/search files are generated locally under each backup run in
  `readable/`; they are not tracked repository documents.

## Assets

- `assets/benchvault-banner.svg`: project banner for the README and GitHub preview
  contexts that render repository images.
- `assets/benchvault-mark.svg`: source product mark for app, docs, and platform
  icon work.
- `assets/screenshots/`: demo-mode app screenshots used by the README and
  quickstart, including the AI notebook search surface.

## Maintenance Notes

- Regenerate the quickstart PDF after editing its Markdown source with
  `python3 tool/build_quickstart_pdf.py`.
- Refresh screenshots with `scripts/run_macos_app.sh --demo` so no local paths
  or credentials appear in public assets.
- Add implementation discoveries to the developer reference instead of reopening
  the long source PDF for routine coding work.
