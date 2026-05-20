# BenchVault Sphinx Site

This folder contains the Sphinx source for the GitHub Pages documentation site.
It is separate from `docs/`, which remains the canonical project-document folder
used by maintainers and the app.

## Local Build

```bash
python3 -m pip install -r docs_site/requirements.txt
python3 docs_site/prepare_assets.py
sphinx-build -b html -W --keep-going docs_site/source docs_site/_build/html
```

The generated site is written to `docs_site/_build/html` and is ignored by Git.
