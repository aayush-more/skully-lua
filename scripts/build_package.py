"""Build a clean, flat Vehicle Collector ZIP using only the Python standard library."""

from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile


VERSION = "0.3.0"
REPOSITORY = Path(__file__).resolve().parents[1]
SOURCE = REPOSITORY / "VehicleCollector"
# Explicit allowlist: never include personal state, diagnostics, or downloaded images.
FILES = ("VehicleCollector_v1.lua", "DownloadPreviewImages.cmd", "README.md", "README.txt")


def main():
    for name in FILES:
        if not (SOURCE / name).is_file():
            raise FileNotFoundError(f"Missing release file: {SOURCE / name}")
    script = (SOURCE / FILES[0]).read_text(encoding="utf-8")
    if f'local VERSION, TITLE = "{VERSION}"' not in script:
        raise ValueError("Release version does not match the Lua script")

    destination = REPOSITORY / "dist"
    destination.mkdir(exist_ok=True)
    archive = destination / f"VehicleCollector-{VERSION}.zip"
    temporary = archive.with_suffix(".zip.tmp")
    with ZipFile(temporary, "w", compression=ZIP_DEFLATED) as bundle:
        for name in FILES:
            bundle.write(SOURCE / name, arcname=name)
    temporary.replace(archive)
    print(f"Created {archive}")


if __name__ == "__main__":
    main()
