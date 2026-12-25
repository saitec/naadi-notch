"""Copies asset-catalog images out as plain files, for builds without actool."""
import json
import pathlib
import shutil
import subprocess
import sys
import tempfile

catalog, out = map(pathlib.Path, sys.argv[1:])

for folder in catalog.glob("*.imageset"):
    images = [i for i in json.loads((folder / "Contents.json").read_text())["images"] if "filename" in i]
    if images:
        source = folder / max(images, key=lambda i: i.get("scale", "1x"))["filename"]
        shutil.copy(source, out / f"{folder.name.removesuffix('.imageset')}{source.suffix}")

icons = catalog / "AppIcon.appiconset"
with tempfile.TemporaryDirectory(suffix=".iconset") as iconset:
    for image in json.loads((icons / "Contents.json").read_text())["images"]:
        suffix = "@2x" if image["scale"] == "2x" else ""
        shutil.copy(icons / image["filename"], pathlib.Path(iconset) / f"icon_{image['size']}{suffix}.png")
    subprocess.run(["iconutil", "-c", "icns", iconset, "-o", out / "AppIcon.icns"], check=True)
