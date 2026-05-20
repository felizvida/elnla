# BenchVault Documentation

```{raw} html
<div class="hero">
  <img src="_static/benchvault-banner.svg" alt="BenchVault banner">
</div>
```

BenchVault is a macOS-first desktop app for LabArchives GOV notebook backup,
offline viewing, local search, attachment preservation, and certified-copy
witnessing. It is designed for notebook owners and records-focused reviewers who
need a calm, read-only way to protect and inspect backed-up notebooks.

```{raw} html
<div class="card-grid">
  <div class="doc-card"><strong>Backup</strong>Download full-size LabArchives backup archives and preserve original attachment files.</div>
  <div class="doc-card"><strong>Offline Review</strong>Read backed-up notebooks without writing to LabArchives or executing active attachment content.</div>
  <div class="doc-card"><strong>Search</strong>Use local search first, with optional AI-assisted answers when a local OpenAI key is configured.</div>
  <div class="doc-card"><strong>Certified Copy</strong>Prepare a witness email for a verified local backup-copy fingerprint.</div>
</div>
```

```{note}
BenchVault certifies the **local backup copy**, not the live LabArchives
notebook. Later edits made online are outside the scope of a backup-copy
certification.
```

## Start Here

- {doc}`quickstart`
- {download}`Printable Quickstart PDF <_static/BenchVault_Quickstart.pdf>`
- {doc}`certified_copies`
- {doc}`trust_model`

## Screenshots

![BenchVault backup viewer](_static/screenshots/benchvault-viewer.png)

![BenchVault AI search](_static/screenshots/benchvault-ai-search.png)

```{toctree}
:maxdepth: 2
:caption: User Guide

quickstart
certified_copies
features
limitations
```

```{toctree}
:maxdepth: 2
:caption: Design And Trust

trust_model
evidence_witness
roadmap
```

```{toctree}
:maxdepth: 2
:caption: Maintainers

developer_notes
release_notes
```
