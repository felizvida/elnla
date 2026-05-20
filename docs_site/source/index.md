# BenchVault Documentation

```{raw} html
<div class="bv-landing">
  <section class="bv-hero">
    <div class="bv-hero__copy">
      <p class="bv-kicker">LabArchives GOV backup and offline review</p>
      <h1>LabArchives GOV backups, offline and verifiable.</h1>
      <p class="bv-lede">A macOS-first desktop app for full-size LabArchives GOV backups, offline review when the site or network is unavailable, broad attachment previews, original-file checks, OpenAI search with citations, and certified-copy witness emails.</p>
      <div class="bv-actions" aria-label="Primary documentation links">
        <a class="bv-button bv-button--primary" href="quickstart.html">Quickstart</a>
        <a class="bv-button" href="_static/BenchVault_Quickstart.pdf">Printable PDF</a>
        <a class="bv-button" href="certified_copies.html">Certified Copies</a>
        <a class="bv-button" href="https://github.com/felizvida/elnla">GitHub</a>
      </div>
    </div>
    <figure class="screenshot-frame screenshot-frame--hero">
      <img src="_static/screenshots/benchvault-viewer.png" alt="BenchVault read-only viewer showing a verified local notebook backup">
      <figcaption>Read backed-up notebook pages, check the copy status, and copy preserved originals without writing to LabArchives.</figcaption>
    </figure>
  </section>

  <section class="bv-note">
    <strong>Scope:</strong> BenchVault certifies the local backup copy, not the live LabArchives notebook. Later online edits are outside the scope of a backup-copy certification.
  </section>

  <section class="bv-feature-grid" aria-label="BenchVault feature summary">
    <article class="doc-card">
      <span class="doc-card__label">Backup</span>
      <h2>Full-size archives</h2>
      <p>Download eligible LabArchives backup archives and keep the original attachment files.</p>
    </article>
    <article class="doc-card">
      <span class="doc-card__label">Review</span>
      <h2>Read-only viewer</h2>
      <p>Read pages, comments, and attachment records offline during outages, travel, or low-connectivity review without offering LabArchives write-back.</p>
    </article>
    <article class="doc-card">
      <span class="doc-card__label">Search</span>
      <h2>OpenAI Search</h2>
      <p>Search readable backups locally, then use optional OpenAI answers with citations when a key is saved locally.</p>
    </article>
    <article class="doc-card">
      <span class="doc-card__label">Evidence</span>
      <h2>Certified copy email</h2>
      <p>Prepare a witness email for a verified local backup-copy fingerprint.</p>
    </article>
    <article class="doc-card">
      <span class="doc-card__label">Demo</span>
      <h2>Try it first</h2>
      <p>Open the bundled synthetic notebook to see preview breadth, Certify Copy, and cited search before setup.</p>
    </article>
  </section>

  <section class="bv-paths">
    <div>
      <p class="bv-kicker">For notebook owners</p>
      <h2>Start with the backup workflow.</h2>
      <ul class="bv-link-list">
        <li><a href="quickstart.html">Quickstart</a></li>
        <li><a href="features.html">Product Features</a></li>
        <li><a href="limitations.html">Implementation Limitations</a></li>
      </ul>
    </div>
    <div>
      <p class="bv-kicker">For reviewers and maintainers</p>
      <h2>Review the verification model.</h2>
      <ul class="bv-link-list">
        <li><a href="trust_model.html">Trust And Safety Model</a></li>
        <li><a href="evidence_witness.html">Evidence Witness Architecture</a></li>
        <li><a href="developer_notes.html">Developer Notes</a></li>
      </ul>
    </div>
  </section>

  <section class="bv-screenshot-row">
    <figure class="screenshot-frame">
      <img src="_static/screenshots/benchvault-ai-search.png" alt="BenchVault notebook search with OpenAI option and local fallback controls">
      <figcaption>Search uses the local readable backup first. OpenAI search is optional and shows cited results.</figcaption>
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
