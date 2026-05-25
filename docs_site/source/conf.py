from __future__ import annotations

from datetime import date
from html import escape
from pathlib import Path

project = "BenchVault"
author = "BenchVault contributors"
copyright = "2026, BenchVault contributors"
release = "1.0.18"
version = release

site_url = "https://felizvida.github.io/elnla/"
repo_url = "https://github.com/felizvida/elnla"
release_url = f"{repo_url}/releases/latest"
zenodo_doi = "10.5281/zenodo.20329338"
zenodo_doi_url = f"https://doi.org/{zenodo_doi}"
site_description = (
    "BenchVault is a public-beta desktop app for full-size LabArchives backup, "
    "offline read-only notebook review, attachment previews, local integrity "
    "checks, and optional AI-assisted search over backed-up content."
)
site_keywords = [
    "LabArchives backup",
    "electronic lab notebook",
    "ELN backup",
    "offline notebook viewer",
    "research data preservation",
    "tamper-evident backup",
    "lab notebook archive",
    "BenchVault",
]
seo_pages = [
    ("", "1.0", "weekly"),
    ("quickstart.html", "0.9", "monthly"),
    ("features.html", "0.9", "monthly"),
    ("labarchives_backup.html", "0.9", "monthly"),
    ("offline_lab_notebook_viewer.html", "0.9", "monthly"),
    ("labarchives_export_comparison.html", "0.8", "monthly"),
    ("tamper_evident_backups.html", "0.8", "monthly"),
    ("certified_copies.html", "0.7", "monthly"),
    ("trust_model.html", "0.7", "monthly"),
    ("evidence_witness.html", "0.6", "monthly"),
    ("limitations.html", "0.6", "monthly"),
    ("release_notes.html", "0.5", "weekly"),
]

extensions = ["myst_parser"]

source_suffix = {
    ".rst": "restructuredtext",
    ".md": "markdown",
}
master_doc = "index"

html_theme = "pydata_sphinx_theme"
html_title = "BenchVault Documentation"
html_short_title = "BenchVault"
html_baseurl = ""
html_static_path = ["_static"]
html_css_files = ["benchvault.css"]
html_logo = "_static/benchvault-mark.svg"
html_favicon = "_static/benchvault-mark.svg"
html_show_sourcelink = False
html_show_sphinx = False
templates_path = ["_templates"]
html_context = {
    "site_url": site_url,
    "repo_url": repo_url,
    "release_url": release_url,
    "site_description": site_description,
    "site_keywords": ", ".join(site_keywords),
    "software_version": release,
    "zenodo_doi": zenodo_doi,
    "zenodo_doi_url": zenodo_doi_url,
}
html_meta = {
    "description": site_description,
    "keywords": ", ".join(site_keywords),
}
html_theme_options = {
    "logo": {
        "text": "BenchVault",
        "image_light": "_static/benchvault-mark.svg",
        "image_dark": "_static/benchvault-mark.svg",
    },
    "navbar_align": "left",
    "navbar_start": ["navbar-logo"],
    "navbar_center": [],
    "navbar_end": ["theme-switcher", "navbar-icon-links"],
    "icon_links": [
        {
            "name": "GitHub",
            "url": "https://github.com/felizvida/elnla",
            "icon": "fa-brands fa-github",
        }
    ],
    "show_toc_level": 2,
    "navigation_with_keys": False,
    "use_edit_page_button": False,
    "show_prev_next": False,
    "footer_start": ["copyright"],
    "footer_center": [],
    "footer_end": [],
}
html_sidebars = {
    "index": [],
}

myst_enable_extensions = ["colon_fence", "deflist", "substitution"]
myst_heading_anchors = 3
suppress_warnings = ["myst.header"]

exclude_patterns = ["_build", "Thumbs.db", ".DS_Store"]


def _absolute_url(page: str) -> str:
    return site_url if not page else f"{site_url}{page}"


def _write_seo_files(app, exception) -> None:
    if exception is not None or app.builder.name != "html":
        return

    today = date.today().isoformat()
    sitemap_lines = [
        '<?xml version="1.0" encoding="UTF-8"?>',
        '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">',
    ]
    for page, priority, changefreq in seo_pages:
        sitemap_lines.extend(
            [
                "  <url>",
                f"    <loc>{escape(_absolute_url(page))}</loc>",
                f"    <lastmod>{today}</lastmod>",
                f"    <changefreq>{changefreq}</changefreq>",
                f"    <priority>{priority}</priority>",
                "  </url>",
            ]
        )
    sitemap_lines.append("</urlset>")

    outdir = Path(app.outdir)
    (outdir / "sitemap.xml").write_text("\n".join(sitemap_lines) + "\n", encoding="utf-8")
    (outdir / "robots.txt").write_text(
        "\n".join(
            [
                "User-agent: *",
                "Allow: /elnla/",
                "",
                f"Sitemap: {site_url}sitemap.xml",
            ]
        )
        + "\n",
        encoding="utf-8",
    )


def setup(app) -> None:
    app.connect("build-finished", _write_seo_files)
