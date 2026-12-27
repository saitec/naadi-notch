# Where the readings come from

Everything the app says follows a fixed rule from a named source. This page lists the sources, what was checked, and what was not.

## The sky

Swiss Ephemeris 2.10.04, by Astrodienst, gives the positions. The default ayanamsa is Lahiri, set by India's Calendar Reform Committee in 1955. `naadi-check` compares the results with a second library and with published almanac days.

## The books behind Life

All were read in English translation, from scans on archive.org. The lines in the app are our own short paraphrases.

| Book | Edition | Used for |
| --- | --- | --- |
| [Phaladeepika](https://archive.org/details/Phaladeepika2ndEd.1950ByVSubrahmanyaSastri), Mantreswara | V. Subrahmanya Sastri, 1950 | Planets in houses, rising signs, yogas, transits |
| [Brihat Parashara Hora Shastra](https://archive.org/details/ParasharaHoraSastra) | English e-text following R. Santhanam | House lords, dashas, dignities, yogas |
| [Brihat Jataka](https://archive.org/details/BrihatJataka2ndEd.ByVSubrahmanyaSastri), Varahamihira | V. Subrahmanya Sastri, and [N. Chidambaram Iyer, 1885](https://archive.org/details/brihatjatakavar00iyergoog) | Birth stars, the Moon in signs |
| [Jataka Parijata](https://archive.org/details/JatakaParijataVolIOfIIByVSubrahmanyaSastri), vol. 1 | V. Subrahmanya Sastri | Yogas, combustion |
| [Brihat Samhita](https://archive.org/details/b29353130), Varahamihira | N. Chidambaram Iyer, 1884 | Star deities |
| [Surya Siddhanta](https://archive.org/details/dli.bengal.10689.17955) | E. Burgess | Combustion limits |
| [Lal Kitab](https://en.wikipedia.org/wiki/Lal_Kitab), 1939 to 1952 | [AstroSage's English pages](https://www.astrosage.com/lalkitab/LKSun.asp), plus [part of a 1952 transcription](https://archive.org/details/lal-kitab-1952-grammer-portion-page-1-to-234) | 108 placements and everyday remedies |

### Lal Kitab

The books are in Urdu, and who wrote them is disputed. Pt. Roop Chand Joshi is usually credited, with Pt. Girdhari Lal Sharma as the published name. Our lines follow AstroSage's English and were not compared with any Urdu edition.

## Day tables

Publishers' own pages could not be opened, so these were read through open projects that copy them.

| What | Read through |
| --- | --- |
| Names in Tamil and Hindi, yogams, Choghadiya, Siddhi yogas | [PyJHora](https://pypi.org/project/PyJHora/5.0.8.5/) |
| Tamil months, stars and 60 years, from the Tamil Virtual Academy | [tamil-toolkit](https://github.com/abishtakan/tamil-toolkit/blob/cdefe11/lexicon/calendar-tamil-display.toml) |
| Yogam table, nokku and karinaal, from the TTD Tirukanitha Panchangam 2022-23 | [SM Vastro](https://github.com/smvastrorajaram-hub/smvastroservices/blob/cb3a290/public/horoscope/tamil-day-classifications.mjs) |
| Gowri, from Drik Panchang and the Pambu Panchangam | [family-tv-calendar-engine](https://github.com/theafoundry/family-tv-calendar-engine/blob/d76695d/calendar-service/panchangam_tv.py) |
| 730 daily Tamil sheets for 2026 and 2027 | [nammatamilcalendar](https://github.com/pradeepraj24081998/nammatamilcalendar/blob/2ad127d/frontend/src/data/calendar/2026.json) |
| Published days used as tests | [vpv-panchangam](https://github.com/reflexdemon/vpv-panchangam/blob/84d1729/test/fixtures/drik/manifest.json), [hindu-panchang](https://github.com/arpitagarwala/hindu-panchang/blob/5a71b8f/research/drik-reference-fixtures.json) |

## Where almanacs disagree

- **Tamil dates.** Printed Vakya sheets start 6 of the 24 months in 2026 and 2027 one day later than the calculation used here. Pongal 2026 is 14 January by calculation and 15 January on those sheets.
- **Nalla Neram.** No agreed formula was found, so the app leaves it out.
- **Amirtha yogam.** The TTD and Sringeri tables differ in 7 of 189 cells. The app follows TTD.
- **Sarvartha Siddhi.** Lists differ. The app follows the Muhurta Chintamani list, read through copies.

## Not checked against a book

- Each star's symbol, gana, yoni and nadi. These are the usual almanac lists.
- Mula's deity. The app shows Nirriti, the usual name. The Brihat Samhita read here gives Prajapati.
- The name Sade Sati. The books read describe the same Saturn transits without it.
- Kala Sarpa. A search of the scanned books did not find it.
- Saravali was not read, so nothing cites it.
- Some Tamil and Hindi labels are our wording. Corrections from native readers are welcome.
- **The yearly chart.** The Sun's return, the muntha and the year's split among the nine planets follow common Tajika practice.
- **The number square.** It is the Chinese Lo Shu square, used in modern numerology. The birth and destiny numbers are modern too.

## The medals

- **Chapters of life.** The nine planet periods, from Brihat Parashara Hora Shastra. Saturn beside the Moon is Phaladeepika 26.22 to 26.23, and Saturn in the eighth from the Moon is 26.2-8.
- **What you were born with.** The same house, dignity and combination rules as the Life pages, each with its verse. The friendly names, like "The comeback", are ours. The old name is in the text.
- **Planets coming home.** Worked out from Swiss Ephemeris positions. A visit counts when the planet is back in its birth sign, with its steps backwards joined into one.
- **Moons and sunrises.** Counted from the birth date, using the average month of 29.53 days, so a round number can be a day out.
- **Best of the month.** The highest score this app gave a day so far this month. It is our score, not a verse.

## Left out on purpose

Lines about death, lifespan, illness, caste, sex, crime and a partner's character. Where part of a verse was dropped, the source line says "shortened". "From memory" marks a line written from general knowledge of a book, not checked against its page.

## The science page

Settings, then "Why this exists", lists its studies with links. Several were read as abstracts or through summaries: [Carlson 1985](https://en.wikipedia.org/wiki/Astrology_and_science), [Frattaroli 2006](https://europepmc.org/article/MED/17073523), [Wang 2021](https://europepmc.org/article/MED/34054628), [Burns 2021](https://europepmc.org/article/MED/34488088) and [Haba-Rubio 2015](https://europepmc.org/article/MED/26498230). In controlled tests, astrology has not predicted better than chance. The page says so.
