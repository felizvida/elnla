# BenchVault Public Beta

```{raw} html
<div class="bv-landing">
  <section class="bv-hero">
    <div class="bv-hero__copy">
      <p class="bv-kicker">Public beta · macOS first</p>
      <h1>BenchVault</h1>
      <p class="bv-lede">A local-first LabArchives backup and read-only notebook viewer for research teams that need working copies they can inspect, search, and verify offline.</p>
      <ul class="bv-hero-facts" aria-label="BenchVault trust summary">
        <li>Full-size backup archives</li>
        <li>Original attachments preserved</li>
        <li>Integrity warnings after file changes</li>
      </ul>
      <div class="bv-actions" aria-label="Primary documentation links">
        <a class="bv-button bv-button--primary" href="https://github.com/felizvida/elnla/releases/latest">Download beta</a>
        <a class="bv-button" href="quickstart.html">Quickstart</a>
        <a class="bv-button" href="_static/BenchVault_Quickstart.pdf">Printable PDF</a>
        <a class="bv-button" href="https://github.com/felizvida/elnla">GitHub</a>
      </div>
    </div>
    <figure class="screenshot-frame screenshot-frame--hero">
      <img src="_static/screenshots/benchvault-viewer.png" alt="BenchVault read-only viewer showing a verified local notebook backup">
      <figcaption>Read backed-up notebook pages, check the copy status, and copy preserved originals without writing to LabArchives.</figcaption>
    </figure>
  </section>

  <section class="bv-note">
    <strong>Beta note:</strong> macOS prerelease builds are unsigned and not notarized yet. Download only from the GitHub release page and compare the checksum when possible. This project is built for the FedRAMP-authorized LabArchives environment used at NIH, but the app uses the shorter name LabArchives.
  </section>

  <section class="bv-note bv-note--quiet">
    <strong>Software archive:</strong> BenchVault releases are archived on Zenodo. Stable DOI: <a href="https://doi.org/10.5281/zenodo.20329338">10.5281/zenodo.20329338</a>.
  </section>

  <section class="bv-proof-bar" aria-label="BenchVault operating model">
    <div>
      <span>Access model</span>
      <strong>Read-only LabArchives calls</strong>
    </div>
    <div>
      <span>Storage model</span>
      <strong>Backups stay in folders you choose</strong>
    </div>
    <div>
      <span>Search model</span>
      <strong>Local first, AI optional</strong>
    </div>
    <div>
      <span>Evidence model</span>
      <strong>Verified copies can be witnessed</strong>
    </div>
  </section>

  <section class="bv-beta-strip" aria-label="Public beta path">
    <div>
      <span class="bv-beta-strip__number">1</span>
      <strong>Open the demo</strong>
      <p>Try the bundled synthetic notebook before entering credentials.</p>
    </div>
    <div>
      <span class="bv-beta-strip__number">2</span>
      <strong>Choose a backup folder</strong>
      <p>Keep local backups outside the source repository.</p>
    </div>
    <div>
      <span class="bv-beta-strip__number">3</span>
      <strong>Back up owned notebooks</strong>
      <p>Full-size backup is generally owner-only at NIH.</p>
    </div>
  </section>

  <section class="bv-feature-grid" aria-label="BenchVault feature summary">
    <article class="doc-card">
      <span class="doc-card__label">Backup</span>
      <h2>Full-size local copies</h2>
      <p>Download eligible LabArchives backup archives and preserve original attachment files.</p>
    </article>
    <article class="doc-card">
      <span class="doc-card__label">Review</span>
      <h2>Read-only viewer</h2>
      <p>Read pages, comments, and attachment records offline during outages, travel, or low-connectivity review without offering LabArchives write-back.</p>
    </article>
    <article class="doc-card">
      <span class="doc-card__label">Preview</span>
      <h2>Lab file previews</h2>
      <p>Inspect CSV, FASTA, Sanger traces, chemistry files, PDFs, Office files, notebooks, images, archives, and media from the local copy.</p>
    </article>
    <article class="doc-card">
      <span class="doc-card__label">Search</span>
      <h2>Local plus AI-assisted</h2>
      <p>Search locally by default. Add an AI API key locally for answers that link back to source pages.</p>
    </article>
    <article class="doc-card">
      <span class="doc-card__label">Evidence</span>
      <h2>Tamper-evident copy</h2>
      <p>Seal protected local backup files and warn if the copy changes after backup.</p>
    </article>
  </section>

  <section class="bv-paths">
    <div>
      <p class="bv-kicker">For notebook owners</p>
      <h2>Start with the backup workflow.</h2>
      <ul class="bv-link-list">
        <li><a href="quickstart.html">Quickstart</a></li>
        <li><a href="features.html">Product features</a></li>
        <li><a href="limitations.html">Implementation limitations</a></li>
      </ul>
    </div>
    <div>
      <p class="bv-kicker">For reviewers and maintainers</p>
      <h2>Review the verification model.</h2>
      <ul class="bv-link-list">
        <li><a href="trust_model.html">Trust and safety model</a></li>
        <li><a href="evidence_witness.html">Evidence witness architecture</a></li>
        <li><a href="developer_notes.html">Developer notes</a></li>
      </ul>
    </div>
  </section>

  <section class="bv-screenshot-row">
    <figure class="screenshot-frame">
      <img src="_static/screenshots/benchvault-ai-search.png" alt="BenchVault notebook search with AI-assisted option and local fallback controls">
      <figcaption>Search uses the local readable backup first. AI-assisted search is optional and links back to source pages.</figcaption>
    </figure>
    <figure class="screenshot-frame">
      <img src="_static/screenshots/benchvault-schedule.png" alt="BenchVault automatic backup schedule settings">
      <figcaption>Routine backups can run daily or weekly while the app is open.</figcaption>
    </figure>
  </section>
</div>
```

```{toctree}
:maxdepth: 2
:caption: User Guide
:hidden:

quickstart
certified_copies
features
labarchives_backup
offline_lab_notebook_viewer
labarchives_export_comparison
tamper_evident_backups
limitations
```

```{toctree}
:maxdepth: 2
:caption: Design And Trust
:hidden:

trust_model
evidence_witness
roadmap
```

```{toctree}
:maxdepth: 2
:caption: Maintainers
:hidden:

developer_notes
release_notes
```
