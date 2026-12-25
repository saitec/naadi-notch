"""Makes copied sources compile without Xcode. Used by build-app.sh.

    prepare_sources.py <repo> <app sources> <package sources>...

1. Drops files that are in the folder but not in the Xcode target.
2. Removes #Preview blocks, whose compiler plugin ships only with Xcode.
3. Writes the image symbols Xcode would generate from the asset catalog, and
   loads named images as plain files, since there is no compiled catalog.
4. Points KeyboardShortcuts at its strings inside Contents/Resources: the lookup
   SwiftPM generates only works next to the build folder.
"""
import os
import pathlib
import re
import sys

BUNDLE = ('bundle: Bundle(url: Bundle.main.resourceURL!'
          '.appendingPathComponent("KeyboardShortcuts_KeyboardShortcuts.bundle")) ?? .main')


def strip(text: str) -> str:
    out, i = [], 0
    for match in re.finditer(r"^[ \t]*(@available\([^\n]*\)\n[ \t]*)?#Preview\b", text, re.M):
        if match.start() < i:
            continue
        out.append(text[i:match.start()])
        depth, i = 0, text.index("{", match.end())
        while True:
            depth += {"{": 1, "}": -1}.get(text[i], 0)
            i += 1
            if depth == 0:
                break
    return "".join(out) + text[i:]


repo, app = map(pathlib.Path, sys.argv[1:3])
members = set(re.findall(r"/\* (.+?\.swift) in Sources \*/", (repo / "boringNotch.xcodeproj/project.pbxproj").read_text()))
for path in app.rglob("*.swift"):
    # "private" is a synchronized folder: Xcode takes all of it.
    if path.name not in members and path.parent.name != "private":
        path.unlink()

symbols = [f.stem for f in (repo / "boringNotch/Assets.xcassets").glob("*.imageset")]
(app / "ImageSymbols.swift").write_text(
    "import DeveloperToolsSupport\nimport Foundation\n\nextension ImageResource {\n"
    + "".join(f'    static let {n[0].lower() + n[1:]} = ImageResource(name: "{n}", bundle: .main)\n' for n in symbols)
    + "}\n")

for folder in sys.argv[2:]:
    for path in pathlib.Path(folder).rglob("*.swift"):
        text = path.read_text()
        new = re.sub(r'\bImage\("(\w+)"\)', r'Image(nsImage: NSImage(named: "\1") ?? NSImage())', strip(text))
        if "KeyboardShortcuts/Sources" in str(path):
            new = new.replace("bundle: .module", BUNDLE)
        if new != text:
            os.chmod(path, 0o644)
            path.write_text(new)
