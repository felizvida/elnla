from __future__ import annotations

import shutil
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "docs_site" / "source"
STATIC = SOURCE / "_static"


def copy_file(source: Path, destination: Path) -> None:
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(source, destination)


def main() -> None:
    STATIC.mkdir(parents=True, exist_ok=True)
    copy_file(
        ROOT / "docs" / "assets" / "benchvault-banner.svg",
        STATIC / "benchvault-banner.svg",
    )
    copy_file(
        ROOT / "docs" / "assets" / "benchvault-mark.svg",
        STATIC / "benchvault-mark.svg",
    )
    copy_file(
        ROOT / "docs" / "user" / "BenchVault_Quickstart.pdf",
        STATIC / "BenchVault_Quickstart.pdf",
    )
    screenshot_dir = STATIC / "screenshots"
    screenshot_dir.mkdir(parents=True, exist_ok=True)
    for source in sorted((ROOT / "docs" / "assets" / "screenshots").glob("*.png")):
        copy_file(source, screenshot_dir / source.name)


if __name__ == "__main__":
    main()
