# Naadi Notch

Your day from the Hindu panchang, in the MacBook notch. Add your birth date, time and place once. At every sunrise you get a new reading: what the day is like, your colours and numbers, what to keep out for, and the exact timings.

It is a fork of [Boring Notch](https://github.com/TheBoredTeam/boring.notch), so music, shelf, calendar and the rest still work.

![Today](docs/today.png)

## Run it

On a Mac with the Xcode Command Line Tools (macOS 14 or later):

```bash
scripts/build-app.sh install
```

This builds the app, puts it in `~/Applications` and opens it. With full Xcode, open `boringNotch.xcodeproj` and press Run.

## What you see

| Page | What it holds |
| --- | --- |
| Today | Tonight's Moon, your day's score, colours and numbers |
| Birth chart | Your kundli, star, Moon sign, rising sign and dasha, with today's sky one click away |
| Timings | How long the current window lasts, the day's good and bad times, and what to skip |

Hover over anything for the detail and the rule behind it.

When the notch is closed it shows tonight's Moon and the day's number on its colour. During Rahu Kaal the number turns into a red ring that drains.

Point at a planet in the birth chart to see it up close.

![Birth chart](docs/chart.png)
![A planet up close](docs/planet.png)
![Timings](docs/tactical.png)

Setup shows what you get on a mock notch, then asks for your birthday, birth time and birthplace, one per screen. For the place, pick from the list, paste a latitude and longitude, or click the map.

![Setup](docs/onboarding.png)
![The nine grahas](docs/planets.png)

The controls are native SwiftUI with Liquid Glass on macOS 26, and frosted material before that. The Moon is a small Metal shader that stops drawing when it stops moving.

## How accurate is it

Positions come from Swiss Ephemeris, built on NASA JPL data, with the Lahiri ayanamsa. You can switch to True Chitra, Krishnamurti or Raman.

```bash
swift run -c release --package-path Packages/NaadiKit naadi-check
```

That suite compares the engine with:

- JPL DE421 through Skyfield, a separate library, for dates from 1905 to 2045. Tithi, nakshatra and yoga changes agree within about 5 seconds, sunrise and sunset within about 7.
- Drik Panchang's published times for New Delhi on 24 December 2026, to the minute.
- 28 festival dates from 2023 to 2026, and India's 1947 independence chart.

Things to know:

- **Traditions differ.** Regions and families follow different rules for festivals, dur muhurta and varjyam. This uses the common drik rules. Check with your own priest or almanac for ceremonies.
- **The timings are astronomy, the meanings are tradition.** Each reading comes from fixed classical rules such as tara bala, chandra bala and gochar. Hover over a line to see its rule. No AI writes any of it.
- **Birth time matters.** Without it the rising sign is left out. If the Moon changed star that day, the app says so.
- **Your city matters.** The day starts at local sunrise. Update your city when you travel.

## Privacy

Birth details stay on your Mac. The only thing sent is the place you type or pin, which goes to Apple Maps to find its name, coordinates and time zone.

## Where things are

| Path | What |
| --- | --- |
| `Packages/NaadiKit/Sources/NaadiKit` | The engine: ephemeris, panchang, birth chart, daily reading |
| `Packages/NaadiKit/Sources/NaadiUI` | The notch pages and settings |
| `Packages/NaadiKit/Sources/naadi-check` | The accuracy suite |
| `boringNotch` | The Boring Notch app, with small edits to host the Naadi tabs |

To change the wording, edit `Phrases` in `DayReading.swift`. To see every page as an image, run `swift run --package-path Packages/NaadiKit naadi-snapshots out`.

## Licence

GPL-3.0, like Boring Notch. Swiss Ephemeris is AGPL-3.0, so if you share the app you must share its source too. The Devanagari typeface is Rozha One, under the SIL Open Font License. See `THIRD_PARTY_LICENSES`.
