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

html_theme = "pydata_sphinx_theme"
html_title = "BenchVault Documentation"
html_short_title = "BenchVault"
html_baseurl = "https://felizvida.github.io/elnla/"
html_static_path = ["_static"]
html_css_files = ["benchvault.css"]
html_logo = "_static/benchvault-mark.svg"
html_favicon = "_static/benchvault-mark.svg"
html_show_sourcelink = False
html_show_sphinx = False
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
