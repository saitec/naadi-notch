# Changing Naadi Notch

You need a Mac on macOS 14 or later and the Xcode Command Line Tools (`xcode-select --install`). Full Xcode is optional.

## The usual way

1. Make a branch.
2. Change one thing.
3. Run the accuracy suite and build the app:

   ```bash
   swift run -c release --package-path Packages/NaadiKit naadi-check
   scripts/build-app.sh install
   ```

4. Open a pull request. Say what changed, and add a picture if you can see it on screen.

## Common jobs

| I want to change | Go to |
| --- | --- |
| The words in a reading | `Phrases` in `Packages/NaadiKit/Sources/NaadiKit/DayReading.swift` |
| How a page looks | `NaadiNotchView.swift` in `Packages/NaadiKit/Sources/NaadiUI` |
| Setup | `NaadiOnboarding.swift`, `NotchTour.swift` and `Cosmos.swift` in the same folder |
| Colours and type | `Ink.swift` in the same folder |
| How a planet looks | `Shaders.swift` in the same folder |
| A festival or a rule | The engine folder, plus a published date for it in `naadi-check` |

## When something goes wrong

| You see | Do this |
| --- | --- |
| The build says "missing inputs" | Delete `scripts/clt/.build/release.yaml` and build again |
| Planets are flat circles | A shader has a mistake. Look for "shaders failed" in Console |
| macOS won't open the app | Build it on your own Mac. This project does not ship a signed download |
| A timing differs from your almanac | Check the city and ayanamsa in settings first, then open an issue with the date, city and source |

## Being kind about tradition

Almanacs disagree, and families follow different ones. If you think a rule is wrong, name the source you follow. Please don't post your own or anyone else's birth details in an issue. Use a made-up date that shows the same problem.

Bugs in music, the shelf or the calendar usually come from [Boring Notch](https://github.com/TheBoredTeam/boring.notch), so check there too.
