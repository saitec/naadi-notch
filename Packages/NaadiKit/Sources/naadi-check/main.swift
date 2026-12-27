//
//  naadi-check
//
//  swift run -c release naadi-check          runs every accuracy check
//  swift run -c release naadi-check print    prints today's panchang for New Delhi
//

import Foundation
import NaadiKit

var failures = 0, checks = 0
func check(_ ok: Bool, _ message: @autoclosure () -> String) {
    checks += 1
    if !ok { failures += 1; print("FAIL  \(message())") }
}

let delhi = Place(name: "New Delhi", latitude: 28.6358, longitude: 77.2245, timeZoneID: "Asia/Kolkata")
let bengaluru = Place(name: "Bengaluru", latitude: 12.9719, longitude: 77.5937, timeZoneID: "Asia/Kolkata")
let newYork = Place(name: "New York", latitude: 40.7143, longitude: -74.0060, timeZoneID: "America/New_York")
let london = Place(name: "London", latitude: 51.5085, longitude: -0.1257, timeZoneID: "Europe/London")
let places = [delhi, bengaluru, newYork, london]

func at(_ place: Place, _ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0) -> Date {
    place.calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
}
func clock(_ date: Date?, _ place: Place) -> String {
    guard let date else { return "none" }
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.timeZone = place.timeZone
    f.dateFormat = "d MMM HH:mm:ss"
    return f.string(from: date)
}

if CommandLine.arguments.contains("print") {
    let p = try Panchang.containing(Date(), at: delhi)
    print(clock(p.sunrise, delhi), clock(p.sunset, delhi), p.lunar.amantaName, p.lunar.purnimantaName, p.lunar.samvatsara, p.lunar.vikram)
    for s in p.tithis { print("tithi", Names.paksha(s.index), Names.tithi(s.index), clock(s.end, delhi)) }
    for s in p.nakshatras { print("nakshatra", Names.nakshatras[s.index], clock(s.end, delhi)) }
    for m in p.muhurtas { print(m.kind.name, clock(m.window.start, delhi), clock(m.window.end, delhi)) }
    print(p.observances)
    exit(0)
}

// MARK: 1. Against JPL DE421, computed by Skyfield (no shared code or data)
// Each pair is a limb's index and the UTC second at which it begins. The Lahiri
// offset in the reference was rebuilt from its 1956 definition. Times are UT1,
// because UTC leap seconds do not exist before 1972.

let jplTithi: [(Int, Double)] = [
    (4, -2045290825), (6, -2045103980), (8, -2044925623), (23, -706723952), (25, -706564918), (27, -706413542), (29, -706266546),
    (20, 474309913), (22, 474467217), (24, 474626403), (10, 960734856), (12, 960914352), (14, 961099928), (10, 1731331025),
    (12, 1731483113), (14, 1731631774), (1, 1796872592), (3, 1797064607), (5, 1797255993), (24, 2378053297), (26, 2378236411), (28, 2378409056),
]
let jplNakshatra: [(Int, Double)] = [
    (1, -2045302042), (3, -2045111274), (5, -2044928484), (2, -706743347), (4, -706577906), (6, -706420314), (8, -706267330),
    (11, 474303202), (13, 474465415), (15, 474629470), (13, 960709314), (15, 960892636), (17, 961082060), (24, 1731298223),
    (26, 1731456625), (1, 1731610978), (19, 1796927301), (21, 1797122548), (23, 1797315791), (24, 2378096192), (26, 2378281402), (1, 2378456262),
]
let jplYoga: [(Int, Double)] = [
    (26, -2045258089), (1, -2045082901), (3, -2044914465), (11, -706704925), (13, -706551629), (15, -706404510), (17, -706260862),
    (4, 474297388), (6, 474448663), (8, 474601358), (16, 960605045), (18, 960771425), (20, 960943583), (12, 1731269505),
    (14, 1731418749), (16, 1731563990), (18, 1731708189), (10, 1796964506), (12, 1797144292), (14, 1797322079), (26, 2378097392),
    (1, 2378269522), (3, 2378433327),
]
var worst: [String: Double] = [:]
for (name, table, limb) in [("tithi", jplTithi, \Panchang.tithis), ("nakshatra", jplNakshatra, \Panchang.nakshatras), ("yoga", jplYoga, \Panchang.yogas)] {
    for (index, second) in table {
        let expected = Date(timeIntervalSince1970: second)
        let spans = try Panchang.containing(expected + 5400, at: delhi)[keyPath: limb]
        guard let span = spans.first(where: { $0.index == index }) else { check(false, "\(name) \(index) missing near \(expected)"); continue }
        let off = abs(span.start.timeIntervalSince(expected))
        worst[name] = max(worst[name] ?? 0, off)
        check(off < 20, "\(name) \(index) off by \(off)s near \(expected)")
    }
}

// place index, window start, rise, set
let jplSun: [(Int, Double, Double, Double)] = [
    (0, 473712666, 473737489, 473774896), (1, 473712578, 473735594, 473776610), (2, 473748961, 473775620, 473809382), (3, 473731230, 473760328, 473789204),
    (0, 1730400666, 1730422996, 1730462743), (1, 1730400578, 1730421801, 1730463772), (2, 1730436961, 1730460420, 1730497898), (3, 1730419230, 1730444086, 1730478758),
    (0, 1781981466, 1781999627, 1782049918), (1, 1781981378, 1782001480, 1782047887), (2, 1782017761, 1782033901, 1782088245), (3, 1782000030, 1782013385, 1782073293),
    (0, 1798051866, 1798076455, 1798113611), (1, 1798051778, 1798074487, 1798115401), (2, 1798088161, 1798114677, 1798148006), (3, 1798070430, 1798099504, 1798127705),
]
for (i, _, rise, set) in jplSun {
    let p = try Panchang(on: Date(timeIntervalSince1970: rise + 7200), at: places[i])
    let off = max(abs(p.sunrise.timeIntervalSince1970 - rise), abs(p.sunset.timeIntervalSince1970 - set))
    worst["sunrise and sunset"] = max(worst["sunrise and sunset"] ?? 0, off)
    // Refraction models differ slightly, hence the looser limit.
    check(off < 45, "sun at \(places[i].name) off by \(off)s near \(p.sunrise)")
}

// MARK: 2. Against Drik Panchang's published page for New Delhi, 24 December 2026

do {
    let p = try Panchang(on: at(delhi, 2026, 12, 24), at: delhi)
    func near(_ name: String, _ got: Date?, _ d: Int, _ h: Int, _ m: Int) {
        let expected = at(delhi, 2026, 12, d, h, m)
        check(got.map { abs($0.timeIntervalSince(expected)) <= 90 } ?? false, "\(name): got \(clock(got, delhi)), published \(clock(expected, delhi))")
    }
    func muhurta(_ kind: Muhurta.Kind) -> TimeWindow? { p.muhurtas.first { $0.kind == kind }?.window }
    near("sunrise", p.sunrise, 24, 7, 11)
    check(Names.tithi(p.tithis[0].index) == "Pratipada" && !p.lunar.isShukla, "tithi name")
    near("tithi end", p.tithis[0].end, 25, 3, 7)
    check(Names.nakshatras[p.nakshatras[0].index] == "Ardra", "nakshatra name")
    near("nakshatra end", p.nakshatras[0].end, 25, 1, 47)
    check(Names.yogas[p.yogas[0].index] == "Shukla", "yoga name")
    near("yoga end", p.yogas[0].end, 24, 12, 51)
    check(p.karanas.prefix(2).map { Names.karana($0.index) } == ["Balava", "Kaulava"], "karana names")
    near("karana end", p.karanas[0].end, 24, 17, 1)
    near("Rahu start", muhurta(.rahu)?.start, 24, 13, 38)
    near("Rahu end", muhurta(.rahu)?.end, 24, 14, 56)
    let clear = p.clearHours, avoid = clear.filter { [.rahu, .bhadra].contains($0.kind) }
    check(clear.filter(\.kind.isGood).allSatisfy { good in avoid.allSatisfy { good.window.end <= $0.window.start || good.window.start >= $0.window.end } }, "a good hour shown never overlaps one to avoid")
    near("Gulika start", muhurta(.gulika)?.start, 24, 9, 46)
    near("Gulika end", muhurta(.gulika)?.end, 24, 11, 3)
    near("Abhijit start", muhurta(.abhijit)?.start, 24, 12, 0)
    near("Abhijit end", muhurta(.abhijit)?.end, 24, 12, 41)
}

// MARK: 3. Festival dates as observed in New Delhi

let festivals: [(Int, Int, Int, String)] = [
    (2023, 9, 6, "Krishna Janmashtami"), (2023, 11, 12, "Diwali"),
    (2025, 2, 26, "Maha Shivaratri"), (2025, 3, 13, "Holika Dahan"), (2025, 3, 30, "Ugadi"), (2025, 4, 6, "Rama Navami"), (2025, 4, 30, "Akshaya Tritiya"),
    (2025, 8, 9, "Raksha Bandhan"), (2025, 8, 27, "Ganesh Chaturthi"), (2025, 10, 2, "Vijayadashami"), (2025, 10, 10, "Karwa Chauth"),
    (2025, 10, 18, "Dhanteras"), (2025, 10, 20, "Diwali"),
    (2026, 1, 14, "Makar Sankranti"), (2026, 1, 23, "Vasant Panchami"), (2026, 2, 15, "Maha Shivaratri"), (2026, 3, 3, "Holika Dahan"), (2026, 3, 19, "Ugadi"), (2026, 4, 19, "Akshaya Tritiya"),
    (2026, 7, 29, "Guru Purnima"), (2026, 8, 28, "Raksha Bandhan"), (2026, 9, 4, "Krishna Janmashtami"), (2026, 9, 14, "Ganesh Chaturthi"),
    (2026, 10, 11, "Sharad Navratri"), (2026, 10, 20, "Vijayadashami"), (2026, 10, 29, "Karwa Chauth"), (2026, 11, 6, "Dhanteras"), (2026, 11, 8, "Diwali"),
]
for (y, m, d, name) in festivals {
    let day = at(delhi, y, m, d)
    let hits = try (-3...3).filter { offset in
        try Panchang(on: delhi.calendar.date(byAdding: .day, value: offset, to: day)!, at: delhi).observances.contains { $0.hasPrefix(name) }
    }
    check(hits == [0], "\(name) \(y)-\(m)-\(d): found at day offsets \(hits)")
}

// MARK: 4. Calendar

do {
    check(try Panchang(on: at(delhi, 2025, 3, 14), at: delhi).observances.contains("Holi"), "Holi 2025")
    check(try Panchang(on: at(delhi, 2026, 3, 4), at: delhi).observances.contains("Holi"), "Holi 2026")
    let adhika = try Panchang(on: at(delhi, 2026, 6, 1), at: delhi).lunar
    check(adhika.amantaName == "Adhika Jyeshtha", "2026 has an extra Jyeshtha, got \(adhika.amantaName)")
    check(try Panchang(on: at(delhi, 2023, 8, 1), at: delhi).lunar.amantaName == "Adhika Shravana", "2023 has an extra Shravana")
    check(adhika.shaka == 1948 && adhika.vikram == 2083 && adhika.samvatsara == "Parabhava", "year names")
    let january = try Panchang(on: at(delhi, 2026, 1, 10), at: delhi).lunar
    // Pasted coordinates.
    for text in ["12.9716, 77.5946", "12.9716 77.5946", "(12.9716, 77.5946)", "12.9716° N, 77.5946° E", "77.5946 E, 12.9716 N", "12°58'17.76\"N 77°35'40.56\"E",
                 "https://www.google.com/maps/place/Bengaluru/@12.9716,77.5946,11z/data=!3m1", "https://maps.google.com/?q=12.9716,77.5946"] {
        let spot = Coordinate.parse(text)
        check(spot.map { abs($0.latitude - 12.9716) < 1e-4 && abs($0.longitude - 77.5946) < 1e-4 } ?? false, "coordinates in \(text): \(String(describing: spot))")
    }
    check(Coordinate.parse("33.87 S, 151.21 E").map { $0.latitude < 0 && $0.longitude > 0 } ?? false, "southern latitude")
    for text in ["Bangalore", "560001", "95, 200", "Ward 12, 5", "12.9716"] { check(Coordinate.parse(text) == nil, "\(text) is not a coordinate") }
    check(january.shaka == 1947 && january.samvatsara == "Vishvavasu", "year before Chaitra")
    let p = try Panchang(on: at(delhi, 2026, 12, 24), at: delhi).lunar
    check(p.amantaName == "Margashirsha" && p.purnimantaName == "Pausha", "month names \(p.amantaName) \(p.purnimantaName)")
}

// MARK: 5. Birth chart: India, 15 August 1947, 00:00 New Delhi
// Widely published: Taurus 7°46' rising, Moon in Cancer, Pushya, Saturn dasha.

do {
    let chart = try BirthChart(BirthDetails(year: 1947, month: 8, day: 15, hour: 0, minute: 0, place: delhi))
    check(chart.lagnaSign == 1 && abs(chart.ascendant! - 37.77) < 0.3, "lagna \(chart.ascendant!)")
    check(chart.moonSign == 3 && Names.nakshatras[chart.nakshatra] == "Pushya", "Moon \(chart.longitudes[.moon]!)")
    check(chart.dashas(at: at(delhi, 1948, 1, 1)).first?.lord == .saturn, "first dasha")
    check(chart.dashas(at: at(delhi, 2026, 1, 1)).count == 3, "dasha today")
    // Clocks in India ran an hour ahead during the war; the offset must follow.
    let war = BirthDetails(year: 1943, month: 6, day: 1, hour: 12, minute: 0, place: delhi)
    check(delhi.timeZone.secondsFromGMT(for: war.instant()) == 23400, "1943 India offset")
    let unknown = try BirthChart(BirthDetails(year: 2026, month: 12, day: 25, timeKnown: false, place: delhi))
    check(unknown.ascendant == nil && !unknown.isMoonCertain && unknown.possibleNakshatras.starts(with: [5, 6]), "unknown birth time \(unknown.possibleNakshatras)")
}

// MARK: 6. Sweep: every day for a year in four cities

let clockStart = Date()
var strengths: [DayStrength: Int] = [:]
var readings = 0
let births = try [(1990, 1, 1, 6, 15), (1998, 7, 26, 23, 40), (1975, 11, 9, 14, 5)].map {
    try BirthChart(BirthDetails(year: $0.0, month: $0.1, day: $0.2, hour: $0.3, minute: $0.4, place: bengaluru))
}
for place in places {
    for offset in 0..<366 {
        let day = place.calendar.date(byAdding: .day, value: offset, to: at(place, 2026, 1, 1))!
        let p = try Panchang(on: day, at: place)
        let label = "\(place.name) \(clock(day, place))"
        check(place.calendar.component(.weekday, from: day) - 1 == p.weekday, "weekday \(label)")
        check(p.muhurtas.allSatisfy { $0.window.end > $0.window.start }, "empty muhurta \(label)")
        check(p.choghadiyas.count == 16 && p.horas.count == 24 && abs(p.horas[23].window.end.timeIntervalSince(p.nextSunrise)) < 1, "day parts \(label)")
        for spans in [p.tithis, p.nakshatras, p.yogas, p.karanas, p.moonSigns] {
            check(spans.first!.start <= p.sunrise && spans.last!.end >= p.nextSunrise, "coverage \(label)")
            check(zip(spans, spans.dropFirst()).allSatisfy { abs($0.end.timeIntervalSince($1.start)) < 1 }, "gap \(label)")
        }
        // The next hora lord after 24 must be the next weekday's lord.
        check(p.horas[0].lord == p.lord, "hora \(label)")
        for chart in births {
            let r = try DayReading(panchang: p, chart: chart)
            readings += 1
            strengths[r.strength, default: 0] += 1
            check(!r.headline.isEmpty && !r.meaning.isEmpty && r.goodFor.count >= 2, "words \(label)")
            check((1...3).contains(r.numbers.count) && r.numbers.allSatisfy { (1...9).contains($0) }, "numbers \(label)")
            check((1...2).contains(r.colours.count) && !r.colours.contains { $0 == r.avoidColour }, "colours \(label)")
            check(abs(r.phases.first!.window.start.timeIntervalSince(p.sunrise)) < 1 && abs(r.phases.last!.window.end.timeIntervalSince(p.nextSunrise)) < 2, "phases \(label)")
            check((0...100).contains(r.score) && r.cautions.allSatisfy { $0.short.count <= 16 }, "score \(label)")
            if r.main.isChandrashtama { check(r.strength.rawValue <= 1, "chandrashtama cap \(label)") }
        }
    }
}
// Far north in midwinter there is no sunrise: say so, don't invent one.
do {
    _ = try Panchang(on: at(london, 2026, 12, 21), at: Place(name: "Tromso", latitude: 69.65, longitude: 18.96, timeZoneID: "Europe/Oslo"))
    check(false, "polar night should throw")
} catch { check(error as? NaadiError == .noSunrise, "polar error \(error)") }

// MARK: 6. Against published pages
// Days read from open copies of Drik Panchang pages: sunrise, sunset, then when
// the tithi, star, yoga and karana in force at sunrise end. See docs/sources.md.
// 14 April 2025 in Chennai is a Prokerala page. It counts sunrise from the middle of
// the Sun, not its upper edge as Drik and this app do, so its sunrise is left out.

let chennai = Place(name: "Chennai", latitude: 13.08784, longitude: 80.27847, timeZoneID: "Asia/Kolkata")
let ujjain = Place(name: "Ujjain", latitude: 23.18239, longitude: 75.77643, timeZoneID: "Asia/Kolkata")
let published = """
D 2024-03-08 06:38 18:25 08T21:57 08T10:41 09T00:46 08T11:41
D 2025-01-14 07:15 17:46 15T03:21 14T10:17 15T02:59 14T15:34
D 2025-03-30 06:13 18:38 30T12:49 30T16:35 30T17:54 30T12:49
C 2025-04-14 - - 14T08:25 - 14T22:38 14T08:25
D 2025-04-14 05:57 18:46 14T08:25 15T00:13 14T22:39 14T08:25
C 2025-07-17 05:51 18:39 17T19:08 18T03:39 17T09:29 17T08:07
C 2025-10-21 06:00 17:47 21T17:54 21T22:59 22T03:17 21T17:54
D 2025-10-25 06:28 17:42 26T03:48 25T07:51 - 25T14:34
C 2026-01-15 06:35 18:02 15T20:16 16T05:47 15T20:38 15T07:06
D 2026-01-15 07:15 17:46 15T20:16 16T05:47 15T20:38 15T20:16
D 2026-03-18 06:28 18:31 18T08:25 19T05:21 19T04:01 18T08:25
C 2026-03-19 06:14 18:20 19T06:52 20T04:05 20T01:17 19T06:52
C 2026-04-14 05:57 18:22 15T00:12 14T16:06 14T15:40 14T12:46
D 2026-04-14 05:57 18:46 15T00:12 14T16:06 14T15:40 14T12:46
D 2026-05-17 05:29 19:06 17T21:40 17T14:32 17T06:15 17T11:36
U 2026-08-15 06:03 18:59 15T17:28 16T03:25 - -
C 2026-10-16 05:59 17:49 17T05:54 16T06:47 16T22:06 16T16:38
D 2026-10-16 06:22 17:51 17T05:54 16T06:47 16T22:06 16T16:38
D 2026-10-31 06:32 17:37 31T16:57 31T07:12 31T17:31 31T16:57
C 2026-11-09 06:05 17:40 09T12:31 09T07:24 10T02:57 09T12:31
D 2026-11-09 06:39 17:31 09T12:31 09T07:24 10T02:57 09T12:31
"""
var furthest = 0.0
for line in published.split(separator: "\n") {
    let part = line.split(separator: " ").map(String.init)
    let place = ["D": delhi, "C": chennai, "U": ujjain][part[0]]!
    let ymd = part[1].split(separator: "-").map { Int($0)! }
    func moment(_ text: String) -> Date? {
        guard text != "-" else { return nil }
        let bits = text.split(whereSeparator: { "T:".contains($0) }).map { Int($0)! }
        return bits.count == 2 ? at(place, ymd[0], ymd[1], ymd[2], bits[0], bits[1]) : at(place, ymd[0], ymd[1], bits[0], bits[1], bits[2])
    }
    let p = try Panchang(on: at(place, ymd[0], ymd[1], ymd[2]), at: place)
    let mine: [(String, Date)] = [("sunrise", p.sunrise), ("sunset", p.sunset)] + zip(["tithi", "star", "yoga", "karana"], [p.tithis, p.nakshatras, p.yogas, p.karanas]).map { ($0, Panchang.current($1, at: p.sunrise).end) }
    for ((name, date), text) in zip(mine, part[2...]) {
        guard let printed = moment(text) else { continue }
        // Pages show whole minutes, some rounded and some cut.
        let gap = date.timeIntervalSince(printed)
        furthest = max(furthest, abs(gap - 30))
        check(gap > -90 && gap < 150, "\(name) \(line.prefix(12)): \(clock(date, place)), printed \(text)")
    }
}

// The Tamil month turns on the day the Sun changes sign before sunset.
for (y, m, d, month, day, year) in [(2024, 4, 14, 0, 1, "Krodhi"), (2025, 4, 14, 0, 1, "Vishvavasu"), (2026, 1, 14, 9, 1, "Vishvavasu"), (2026, 4, 14, 0, 1, "Parabhava"), (2027, 1, 15, 9, 1, "Parabhava")] {
    let t = try Panchang(on: at(chennai, y, m, d), at: chennai).tamil
    check(t?.month == month && t?.day == day, "Tamil date \(y)-\(m)-\(d): \(String(describing: t))")
    check(t?.yearLatin.lowercased().prefix(4) == year.lowercased().prefix(4), "Tamil year \(y): \(t?.yearLatin ?? "none")")
}

// MARK: 7. The report always has words, and only for what is in the chart

for graha in Graha.allCases {
    for house in 1...12 {
        check(Library.shared.planet(graha, in: house) != nil, "no passage for \(graha) in \(house)")
        check(Library.shared.lalKitab(graha, in: house) != nil, "no Lal Kitab for \(graha) in \(house)")
    }
}
for lord in 1...12 { for house in 1...12 { check(Library.shared.ruler(of: lord, in: house) != nil, "no passage for lord \(lord) in \(house)") } }
for chart in births {
    let a = ChartAnalysis(chart)
    check(a.houses.count == 12 && a.placements.count == 9, "analysis size")
    for c in a.combinations { check(Library.shared.combination(c.key) != nil, "no words for \(c.key)") }
    check(zip(a.periods, a.periods.dropFirst()).allSatisfy { abs($0.window.end.timeIntervalSince($1.window.start)) < 1 }, "life periods gap")
}
for offset in 0..<366 {
    let day = chennai.calendar.date(byAdding: .day, value: offset, to: at(chennai, 2026, 1, 1))!
    let p = try Panchang(on: day, at: chennai)
    check(p.gowri.count == 16 && abs(p.gowri[15].window.end.timeIntervalSince(p.nextSunrise)) < 1, "gowri \(clock(day, chennai))")
    for t in Tradition.allCases { check(!p.notes(t, at: day).isEmpty, "notes \(clock(day, chennai))") }
    check(p.tamil != nil, "Tamil date \(clock(day, chennai))")
}

// MARK: 8. The deep half of Life

if CommandLine.arguments.contains("divisions") {
    // One line per division, for comparing with other software.
    for v in Varga.all.dropFirst() { print(v.parts, stride(from: 0, to: 3600, by: 3).map { String(Varga.sign(Double($0) / 10 + 0.013, v.parts), radix: 16) }.joined()) }
    exit(0)
}
let deepNow = at(delhi, 2026, 6, 1)
var medalCounts: [Int] = [], medalTime = 0.0
extension Award.State { func short(_ now: Date) -> String { switch self { case .earned(let d): return "earned \(d.formatted(.dateTime.year()))"; case .now(let w): return "now to \(w.end.formatted(.dateTime.year()))"; case .ahead(let d): return "ahead \(d.formatted(.dateTime.year()))" } } }
var wordCounts: [Int] = []
for chart in births {
    let a = ChartAnalysis(chart), d = try Depth(a, now: deepNow)
    if chart.lagnaSign != nil {
        // The totals the old tables must give, whatever the chart.
        for (g, n) in zip(Graha.allCases, [48, 49, 39, 54, 56, 52, 39]) { check(d.points[g]!.reduce(0, +) == n, "ashtakavarga of \(g)") }
        check(d.total.reduce(0, +) == 337, "ashtakavarga total \(d.total)")
    }
    for p in a.placements { check(Varga.sign(p.longitude, 9) == p.navamsa, "navamsa of \(p.graha)") }
    for (g, list) in d.measures { check(list.allSatisfy { (0...1).contains($0.value) }, "measures of \(g)") }
    check(d.year.window.contains(deepNow) || deepNow < chart.details.instant(), "birthday year of \(chart.details.year)")
    check(abs(d.year.window.end.timeIntervalSince(d.year.window.start) / 86400 - 365.256) < 0.03, "length of the birthday year")
    check(abs(d.year.parts.last!.window.end.timeIntervalSince(d.year.window.end)) < 1, "year parts")
    for v in d.saturn { check(v.window.end.timeIntervalSince(v.window.start) / 86400 / 365.25 < (v.kind == .sadeSati ? 8.9 : 4), "Saturn visit \(v.kind) \(v.window)") }
    for (x, y) in zip(d.next, d.next.dropFirst()) where x.graha == y.graha { check(abs(x.window.end.timeIntervalSince(y.window.start)) < 1 && x.sign != y.sign, "stays of \(x.graha)") }
    // The chart taken apart: long enough to explain, short enough to read, and nothing without a source.
    let anatomy = Anatomy(a, d, now: deepNow), count = anatomy.pieces.map(\.words).reduce(0, +)
    wordCounts.append(count)
    check((1000...2000).contains(count), "anatomy is \(count) words for \(chart.details.year)")
    check(anatomy.pieces.count == 15 && Set(anatomy.pieces.map(\.id)).count == 15, "anatomy pieces")
    for piece in anatomy.pieces {
        check(!piece.reasons.isEmpty && piece.reasons.allSatisfy { !$0.source.isEmpty && !$0.text.isEmpty }, "no source for \(piece.title)")
        check((piece.text + [piece.title, piece.life]).allSatisfy { $0.unicodeScalars.allSatisfy { $0.value < 0x250 || $0.value == 0x202F } && !$0.contains("  ") && !$0.contains("..") }, "words of \(piece.title)")
    }
    // Medals: enough of them, none without a reason, none that claims what has not happened.
    let medalStart = Date(), medals = try Award.found(a, d, today: chart.details.place, now: deepNow)
    medalTime = max(medalTime, Date().timeIntervalSince(medalStart)); medalCounts.append(medals.count)
    if ProcessInfo.processInfo.environment["MEDALS"] != nil { print("\n\(chart.details.year)"); for m in medals { print(" ", m.family, "|", m.title, "|", m.line, "|", m.state.short(deepNow), "| x\(m.times) |", m.reasons.map(\.source).joined(separator: "; ")) } }
    check(Set(medals.map(\.id)).count == medals.count && Set(medals.map(\.title)).count == medals.count, "medals twice: \(medals.map(\.title))")
    for m in medals {
        check(!m.reasons.isEmpty && m.reasons.allSatisfy { !$0.source.isEmpty && !$0.text.isEmpty }, "no reason for \(m.id)")
        check((m.title + m.line).unicodeScalars.allSatisfy { $0.value < 0x250 || $0.value == 0x202F } && !m.line.contains("  ") && !m.line.contains(".."), "words of \(m.id)")
        switch m.state {
        case .earned(let day): check(day <= deepNow, "\(m.id) earned in the future")
        case .now(let w): check(w.contains(deepNow) && m.family == .now, "\(m.id) is not running")
        case .ahead(let day): check(day > deepNow, "\(m.id) is not ahead")
        }
    }
    for look in anatomy.looks { check((a[look.to].sign - a[look.from].sign + 12) % 12 + 1 == look.across, "look \(look)") }
    check(d.roles.count == 7 && d.elements.map(\.count).reduce(0, +) == 9, "roles")
}
for t in Tradition.allCases {
    for g in Graha.allCases { check(!t.graha(g).isEmpty && !t.letter(g).isEmpty, "names") }
    for i in 0..<27 { check(!t.star(i).isEmpty && !t.yoga(i).isEmpty, "names") }
}
// Plain English means plain English: no Tamil or Devanagari anywhere in it.
let plain = (0..<30).map(Tradition.english.tithi) + (0..<27).map(Tradition.english.star) + (0..<12).map(Tradition.english.sign) + (0..<60).map(Tradition.english.karana) + (0..<7).map(Tradition.english.weekday) + Graha.allCases.map(Tradition.english.graha)
check(plain.allSatisfy { $0.unicodeScalars.allSatisfy { $0.value < 0x250 } }, "English words")
print("Furthest from a printed page: \(Int(furthest)) s")

print("Largest difference from JPL DE421:")
for (name, seconds) in worst.sorted(by: { $0.key < $1.key }) { print("  \(name): \(String(format: "%.1f", seconds)) s") }
print("Strength spread over \(readings) readings:", DayStrength.allCases.map { "\($0.label) \(100 * (strengths[$0] ?? 0) / readings)%" }.joined(separator: ", "))
print("Sweep took \(String(format: "%.1f", Date().timeIntervalSince(clockStart))) s")
print("Medals: \(medalCounts.min()!) to \(medalCounts.max()!) a chart, slowest \(Int(medalTime * 1000)) ms")
print("The chart taken apart is \(wordCounts.min()!) to \(wordCounts.max()!) words")
print(failures == 0 ? "PASS  \(checks) checks" : "\(failures) of \(checks) checks failed")
exit(failures == 0 ? 0 : 1)
