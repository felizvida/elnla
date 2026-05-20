from __future__ import annotations

project = "BenchVault"
author = "BenchVault contributors"
copyright = "2026, BenchVault contributors"

extensions = ["myst_parser"]

source_suffix = {
    ".rst": "restructuredtext",
    ".md": "markdown",
}
master_doc = "index"

html_theme = "alabaster"
html_title = "BenchVault Documentation"
html_short_title = "BenchVault"
html_baseurl = "https://felizvida.github.io/elnla/"
html_static_path = ["_static"]
html_css_files = ["benchvault.css"]
html_logo = "_static/benchvault-mark.svg"
html_favicon = "_static/benchvault-mark.svg"
html_show_sourcelink = False
html_theme_options = {
    "description": "Local-first LabArchives GOV backup, offline viewing, search, and certified-copy witnessing.",
    "github_user": "felizvida",
    "github_repo": "elnla",
    "github_button": True,
    "fixed_sidebar": True,
    "show_powered_by": False,
    "page_width": "1180px",
    "sidebar_width": "260px",
    "font_family": "-apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif",
    "head_font_family": "-apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif",
    "code_font_family": "'SFMono-Regular', Consolas, 'Liberation Mono', monospace",
}

myst_enable_extensions = ["colon_fence", "deflist", "substitution"]
myst_heading_anchors = 3
suppress_warnings = ["myst.header"]

exclude_patterns = ["_build", "Thumbs.db", ".DS_Store"]
