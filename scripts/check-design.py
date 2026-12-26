#!/usr/bin/env python3
"""Fails when a screen stops using the design scale in Scale.swift, Ink.swift and Glass.swift.

Space is a multiple of 8, with 4 for the inside of a control. Type, corners, shadows, motion and the
whites come from their tokens. Files that draw pictures (planets, medals, charts) are measured in their
own units and left out. A single line that is part of a drawing can say so with `// drawn`.
"""
import pathlib
import re
import sys

UI = pathlib.Path(__file__).resolve().parent.parent / "Packages/NaadiKit/Sources/NaadiUI"
HOST = [UI.parents[3] / "boringNotch/components" / p for p in ("Settings/NaadiWindows.swift", "Onboarding/MusicControllerSelectionView.swift", "Notch/BoringHeader.swift", "Tabs/TabSelectionView.swift")]
TOKENS = {"Scale.swift", "Ink.swift", "Glass.swift"}
DRAWN = {"Cosmos.swift", "Shaders.swift", "Shaded.swift", "Sphere.swift", "Medal.swift", "Instrument.swift", "ChartDrawing.swift", "PetalWheel.swift", "Board.swift"}
WHITES = {0.08, 0.16, 0.24, 0.32, 0.48, 0.64, 0.8, 0.96, 0, 1}
N = r"(-?\d+(?:\.\d+)?)"


def grid(n):
    return n % 8 == 0 or abs(n) == 4


RULES = [
    (re.compile(rf"\.padding\((?:\.\w+, |\[[^\]]*\], )?{N}\)"), grid, "padding {} is off the 8-point grid"),
    (re.compile(rf"\b(?:spacing|minLength|horizontalSpacing|verticalSpacing): {N}"), grid, "space {} is off the 8-point grid"),
    (re.compile(rf"\.(?:pane|panel)\({N}"), grid, "inset {} is off the 8-point grid"),
    (re.compile(rf"\bframe\([^()]*?\b(?:width|height): {N}"), lambda n: n < 12 or grid(n), "size {} is off the 8-point grid"),
    (re.compile(rf"\bcornerRadius: {N}"), lambda n: n in (4, 8, 16, 24, 32), "corner {} is not in Corner"),
    (re.compile(rf"\.system\(size: {N}"), lambda n: False, "type size {}: use .type(…) or .font(.step(…))"),
    (re.compile(r"(\.shadow)\("), lambda s: False, "{}: use .lifts(), .floats() or .bloom(…)"),
    (re.compile(r"(\.(?:smooth|snappy|bouncy|easeOut|easeIn|easeInOut|linear|spring|interpolatingSpring))\("), lambda s: False, "{}: motion comes from Glide"),
    (re.compile(r"white\.opacity\((0?\.\d+)\)"), lambda n: n in WHITES, "white at {}: use Ink, or a step of the whites"),
    (re.compile(r"(Color\(white: [\d.]+\))"), lambda s: False, "{}: use Ink"),
    (re.compile(r"(buttonStyle\(\.(?:plain|borderless|bordered)\))"), lambda s: False, "{}: use Press, Quiet, BigButton or RoundButton, so it answers the pointer"),
    (re.compile(r"(isPressed \?)"), lambda s: False, "{}: use .gives(…)"),
    (re.compile(r"(Color\.accentColor|SystemFill|AnyShapeStyle\(\.(?:quaternary|tertiary)\)|(?:ultraThin|thin|regular|thick)Material)\b"), lambda s: False, "{}: surfaces come from Ink and .glass(…)"),
]


def faults(name, text):
    for number, line in enumerate(text.splitlines(), 1):
        if line.lstrip().startswith("//") or "// drawn" in line:
            continue
        for pattern, fits, message in RULES:
            for found in pattern.findall(line):
                try:
                    value = float(found)
                except ValueError:
                    value = found
                if not fits(value):
                    yield f"{name}:{number}: {message.format(found)}"


found = [f for path in sorted(UI.glob("*.swift")) + HOST if path.name not in TOKENS | DRAWN for f in faults(path.name, path.read_text())]
print("\n".join(found) if found else "Every screen is on the scale.")
sys.exit(bool(found))
