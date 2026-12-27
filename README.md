<img src="docs/icon.png" width="128" alt="">

# Naadi Notch

Your day from the Hindu panchang, in the MacBook notch. Add your birth date, time and place once. At every sunrise you get a new reading: what the day is like, your colours and numbers, what to keep out for, and the exact timings.

It is a fork of [Boring Notch](https://github.com/TheBoredTeam/boring.notch), so music, AirPlay, shelf, calendar and the rest are there too. They start switched off. You'll find them in You, under Extras.

[![Watch the film](docs/film.jpg)](docs/naadi-notch.mp4)

**[Watch the 29-second film](docs/naadi-notch.mp4)** (it shows the design before the board)

## Run it

On a Mac with the Xcode Command Line Tools (macOS 14 or later):

```bash
scripts/build-app.sh install
```

This builds the app, puts it in `~/Applications` and opens it. With full Xcode, open `boringNotch.xcodeproj` and press Run.

### Make an installer

```bash
scripts/make-dmg.sh
```

This makes `build/Naadi Notch.dmg`. Open it and drag the app into Applications.

<img src="docs/installer.jpg" width="640" alt="The installer window">

If you send the file to someone, their Mac will block the app the first time, because it isn't signed with an Apple developer account. They can allow it in System Settings, under Privacy & Security, with **Open Anyway**. It needs an Apple silicon Mac.

There is no ready-made download yet, so you build it on your own Mac. The first build fetches a few packages and takes some minutes.

To remove it, quit the app and delete it from `~/Applications`, or from `/Applications` if you used the installer.

## What you see

| Page | What it holds |
| --- | --- |
| Today | Tonight's Moon, your day's score, colours and numbers |
| Birth chart | Your chart in the South or North Indian style, star, Moon sign, rising sign and dasha, with today's sky one click away |
| Timings | How long the current window lasts, the day's good and bad times, and what to skip |

![Today](docs/today.png)

Hover over anything for the detail and the rule behind it.

When the notch is closed it shows tonight's Moon and the day's number on its colour. During Rahu Kaal the number turns into a red ring that drains.

Press a house in the birth chart to raise it.

![Birth chart](docs/chart.png)
![Timings](docs/tactical.png)

### English, Tamil or Hindi

Everything is in plain English to begin with. In You you can switch the names to Tamil or Hindi. That changes the names, the months and the day's rules together: yogams for Tamil, Choghadiya for Hindi. The chart keeps the style you chose.

### One window: Today, Life and You

![Life](docs/life.jpg)

Your chart is a board, North or South Indian, whichever you chose in setup. Press a house and it rises. Press a planet and you fly down to it. The words are beside it, white on black. Arrow keys turn the board, Escape goes back, and ⌘1 to ⌘3 change place.

- **Today:** where the planets stand today, on your own houses. The day in one line, what the next hours are good for, what to wear and skip, the week ahead, and your numbers.
- **Life:** everything your chart says. The years you are in, your rising sign, Moon sign and star, twelve parts of life, nine planets, how they work together, named patterns, sixteen divided charts and your medals.
- **You:** birth details, your city, how the chart is drawn, English, Tamil or Hindi names, the notch, the extras and the sources.

There is no separate report. Each part of life shows how well supported it is, every point that was counted, what the books say and the years it is loudest. Each planet shows where it stands, what that means and what it runs. "Why we say this" opens the book and verse.

![A planet](docs/life-planet.jpg)

The medals are worked out from your chart and your dates, never from how much you use the app. Each one shows its rule and its source. If your chart doesn't have one, it isn't shown as missing.

"Why this exists", under You, has the astronomy that holds up, the tests astrology failed, and why a daily pause may still help.

### Setup

The first launch is a full-screen hello. It shows what you get, then asks for your birthday, birth time and birthplace, one per screen, and whether your chart is drawn the North or South Indian way. For the place, pick from the list, paste a latitude and longitude, or click the map.

![Setup](docs/onboarding.jpg)
![The nine grahas](docs/planets.jpg)

The controls are native SwiftUI, with Liquid Glass on macOS 26 and frosted material before that. The planets and the board are small Metal shaders. They rest when nothing moves.

## How accurate is it

Positions come from Swiss Ephemeris, built on NASA JPL data, with the Lahiri ayanamsa. You can switch to True Chitra, Krishnamurti or Raman.

```bash
swift run -c release --package-path Packages/NaadiKit naadi-check
```

That suite compares the engine with:

- JPL DE421 through Skyfield, a separate library, for dates from 1905 to 2045. Tithi, nakshatra and yoga changes agree within about 5 seconds, sunrise and sunset within about 7.
- Drik Panchang's published times for New Delhi on 24 December 2026, to the minute.
- 21 more published days from Drik Panchang and Tamil almanacs.
- 28 festival dates from 2023 to 2026, and India's 1947 independence chart.

Things to know:

- **Traditions differ.** Regions and families follow different rules for festivals, dur muhurta and varjyam. This uses the common drik rules. Check with your own priest or almanac for ceremonies.
- **Tamil dates can be a day off a printed sheet.** Some printed almanacs use older Vakya tables.
- **The timings are astronomy, the meanings are tradition.** Each reading comes from fixed classical rules such as tara bala, chandra bala and gochar. Hover over a line to see its rule. No AI writes your reading. [docs/sources.md](docs/sources.md) lists the books and what is still unchecked.
- **Birth time matters.** Without it the rising sign is left out. If the Moon changed star that day, the app says so.
- **Your city matters.** The day starts at local sunrise. Update your city when you travel.

## Privacy

Birth details stay on your Mac. There is no account and no server. The only thing sent is the place you type or pin, which goes to Apple Maps to find its name, coordinates and time zone.

## Where things are

| Path | What |
| --- | --- |
| `Packages/NaadiKit/Sources/NaadiKit` | The engine: ephemeris, panchang, birth chart, daily reading |
| `Packages/NaadiKit/Sources/NaadiUI` | The notch pages, setup and the window |
| `Packages/NaadiKit/Sources/naadi-check` | The accuracy suite |
| `boringNotch` | The Boring Notch app, with small edits to host the Naadi tabs |

## I want to change something

- **The words.** Edit `Phrases` in `DayReading.swift`. The lines from the books are in `Resources/library`.
- **The look.** The pages are in `NaadiNotchView.swift`, the planets in `Shaders.swift`.
- **The icon.** The diamond at the heart of a birth chart, one planet inside, an orbit around it. Drawn by `design/icon.py`.
- **Setup and the window.** Start with `NaadiOnboarding.swift`, `Home.swift` and `Words.swift`.

[CONTRIBUTING.md](CONTRIBUTING.md) has the steps, and a table for when something goes wrong. To see every page as a picture without opening the app:

```bash
swift run --package-path Packages/NaadiKit naadi-snapshots out
```

Working with a coding agent? It should read [AGENTS.md](AGENTS.md) first. That page has the commands, the odd behaviours and the things it must never do.

## What the checks protect

Every push runs the accuracy suite and builds the app on a clean Mac. If a change moves a tithi or a sunrise, the suite fails and says which one.

## Keeping it healthy

- **Now and then:** pull in new work from Boring Notch (`git pull --no-rebase https://github.com/TheBoredTeam/boring.notch main`), then run the suite and open the app.
- **After a macOS update:** build once and open the notch. Glass, maps and the media controls are the parts most likely to change.
- **To undo a change:** `git revert` it and build again. Birth details live in the app's settings, not in the code, so they are safe.

## Not perfect yet

- No signed download, so macOS will only trust a copy you built yourself.
- With Tamil or Hindi names on, the sentences are still English.
- The yearly chart follows general practice and wasn't checked against a book.
- The Lal Kitab lines follow an English version, not the Urdu books.
- The place search needs the internet. Everything after setup works offline.
- Festivals follow the common rules, not every regional calendar.

## Licence

GPL-3.0, like [Boring Notch](https://github.com/TheBoredTeam/boring.notch), whose team made the notch, music, shelf and calendar this app is built on. Swiss Ephemeris is AGPL-3.0, so if you share the app you must share its source too. The typefaces are Rozha One and one made from Noto Serif Tamil, both under the SIL Open Font License. See `THIRD_PARTY_LICENSES`.
