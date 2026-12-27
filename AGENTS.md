# Working on Naadi Notch

A native macOS app: Boring Notch (GPL-3.0) with three panchang pages added. Read this before changing anything.

## Commands

```bash
scripts/build-app.sh                                              # build into build/
scripts/build-app.sh install                                      # also copy to ~/Applications and open
scripts/make-dmg.sh                                               # build, then pack build/Naadi Notch.dmg
swift run -c release --package-path Packages/NaadiKit naadi-check # accuracy suite, must print PASS
swift run --package-path Packages/NaadiKit naadi-snapshots out    # draw every page to PNG
swift run --package-path Packages/NaadiKit naadi-snapshots places pune   # try the place search
```

## Where things are

- `Packages/NaadiKit/Sources/NaadiKit`: the engine. No UI. Panchang, birth chart, daily reading, all wording.
- `Packages/NaadiKit/Sources/NaadiKit/Resources/library`: the lines from the books, each with its verse.
- `Packages/NaadiKit/Sources/NaadiUI`: the notch pages, setup, the window, the board and the planet shaders.
- `Packages/NaadiKit/Sources/CSwissEph`: Swiss Ephemeris. Third-party, do not edit.
- `boringNotch/components/Settings/NaadiWindows.swift`: the window, the hello, and the list of extras.
- `design/icon.py`: draws the app icon, and `design/finish_icon.swift` cuts it to size. `design/installer_wall.py`: the installer's wall, a 3D scene rendered with Blender.
- `Configuration/dmg`: the installer window's layout, and the words on its wall in `background.swift`.
- `boringNotch/`: the host app. Keep edits here small so upstream changes still merge.

## Never

- Never change a calculation without running `naadi-check`. If a test fails, the code is wrong, not the test.
- Never let AI, or anything random, write a reading. Every line comes from a fixed rule, and its hover text names the rule.
- Never send birth details anywhere. Only the place someone looks up goes to Apple Maps.
- Never add paragraphs to the notch. A row, its picture and one line, with the detail on hover. Everything is on black, with no colour behind it.
- Never add a line from a book without its source. Update `docs/sources.md` too.
- Never turn an extra on by default, or let one do work while it is off.
- Never write the name Naadi in any script but Tamil: நாடி.
- Never commit real people's birth details. The samples are a made-up person and India's 1947 chart.

## Look

- **The scale** is in `Scale.swift`. Gaps, insets and sizes are multiples of 8, with 4 inside a control. Words use `.type(.body, .semibold)` (ten sizes, tracking built in). Corners are 8, 16, 24 and 32: a control, a tile, a pane, a sheet. Shadows are `.lifts()` and `.floats()`.
- `python3 scripts/check-design.py` fails when a screen leaves the scale, and GitHub runs it on every push. Planets, medals and charts are drawn in their own units and left out. End a line with `// drawn` only when it really is part of a picture.
- **Surfaces.** `.glass(shape, weight)` is the only glass, in four weights: `.control`, `.pane`, `.bar` and `.sheet`. Solid surfaces are `Ink.wash` (a panel), `Ink.raised` (something to press, or a track) and `Ink.card` (when it must hide what's behind).
- Glass is lit from inside with `lights`, never with `.brightness`: glass in a group ignores it. Tabs and buttons sitting on glass use `Press(onGlass: true)`. `naadi-snapshots <folder> glass` measures real glass under the pointer, and only works on GitHub's Mac.
- Everything that can be pressed uses `Press`, `Quiet`, `BigButton` or `RoundButton`: brighter under the pointer, smaller under the finger. `naadi-snapshots <folder> feel` tries every button and names any that doesn't answer. It also clicks or drags the board, the map, the notch preview, a sphere and a medal; give anything new that isn't a button a `Touchable` and a line in `touch`. The Mac must be unlocked, or the pointer half fails.
- Panels side by side go in a `Level`, so they end on the same line.
- Plain English by default. Only the name நாடி stays in Tamil. Other scripts appear only when chosen in Settings.
- Apple's system colours, from `Ink.swift`. Nothing to read lies on colour: white on black, 14 points or more in the window. No gradients behind words.
- System controls first (`Form`, `Toggle`, `Picker`), and glass from `Glass.swift` for what floats. Never glass on glass.
- **One window** (`Home.swift`): Today, Life and You across the top, on the same left edge as the words. The board or a picture is on the left, the words scroll on the right. The tabs, and Back beside them on a deeper page, are the window's only glass, level with its own buttons. Which page shows is a `Spot`; the pages that led there wait in `trail`, so Back finds them as they were, and its label comes from the trail, never from the page. Each page raises the tile it is about (`house(_:)` in `Home.swift`). To open the window somewhere, set `store.spot`, or call `SettingsWindowController.shared.show(_:)`.
- **The board** (`Board.swift`, shader `board` in `Shaders.swift`) is the chart as an object. It draws only while something moves. Today and The sky today show today's sky on it, the birthday year shows the sky that year opened under, every other page the birth sky, and the planets hop between them (`chart(_:)` in `Home.swift`). It follows the style picked in setup, which only You changes: use `store.pick`, never `chartStyle` directly.
- **The words** are in `Words.swift` (Today, Life, a part, a planet, Time, the birthday year, the sky today, the nine together, patterns, the sixteen cuts) and `YouWords.swift`. Build them from `Pieces.swift`: `Top`, `Block`, `Way` (leads to a page), `RoomWay` (opens a sheet), `Fold`, `Facts` and `PassageView`. Long things go in a `Fold` (its arrow points down; an arrow to the right always leads to another page), and every claim ends in its source. A figure for a piece of the chart goes in `AnatomyFigures.swift`, other charts in `ReportCharts.swift`.
- **The notch's menu** (`CrossBar.swift`): the rows slide beneath one still piece of glass. Moving changes only positions, sizes and opacities: no blur, glass or drawing on anything that moves, and one live `Sphere` at a time. A row is a `BarItem`.
- Anything larger opens as the one sheet in `Studio.swift` (`Room`). On a sheet, buttons are solid (`Quiet`).
- Show what a preference changes instead of describing it. A switch is a `Flip`; a choice is a `Pick` with its picture.
- Motion comes from `Glide`. Switches and pages are near instant; only sheets, the tour and the Moon take their time. Everything has a Reduce Motion version.
- An `Offer` appears in You only, with its price in full. The app has none today. Never add a made-up one.
- A medal is an `Award` (`NaadiKit/Awards.swift`) with a rule and a source, drawn by `MedalDesign` in `Medal.swift`. A new look is an outline and wires; every gap becomes enamel. Never award using the app, and never show what a chart lacks.

## Things that behave oddly

- To draw one row of the notch's menu, set `.environment(\.menuRow, 3)`. `naadi-snapshots out home- words- row-` draws every page of the window, its words at full length, and every row of the notch.
- The build must work with only the Command Line Tools, so no `#Preview` and no `.metal` files. Shaders are a string in `Shaders.swift`, compiled when the app starts. A mistake there shows as flat circles and a "shaders failed" line in the log.
- Hours on a screen come from `clearHours`, not `muhurtas`: a good hour that runs into Rahu Kaal or Bhadra is cut short, so the two never overlap.
- A Hindu day runs from sunrise to sunrise, in the time zone of the place, not of the Mac.
- `naadi-snapshots` draws glass as plain grey, and cannot draw the globe behind the birthplace screen. Check those in the app.
- A new file in `boringNotch/` must also be in `boringNotch.xcodeproj`, or the build script leaves it out.
- On a screen with no camera housing the notch is a pill, a drawn notch or hidden (`noNotchLook`). Check all three.
- "Missing inputs" after adding or removing a file: delete `scripts/clt/.build/release.yaml` and build again.

## Done means

`naadi-check` and `scripts/check-design.py` pass, the app builds and opens, and you looked at the snapshots of every page you touched.
