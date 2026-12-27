//
//  Depth.swift
//  NaadiKit
//
//  The slower half of the in-depth report: the sixteen divided charts, the
//  ashtakavarga, how planets regard each other, Saturn's visits through a whole
//  life, the birthday year, and what changes sign next. Worked out once, away
//  from the main thread. Facts and named rules only.
//

import Foundation

// MARK: - Divided charts

/// One of the sixteen divisions in chapter 6 of the Brihat Parashara Hora Shastra.
public struct Varga: Hashable, Sendable, Identifiable {
    public let parts: Int
    public let name: String
    /// What the book reads from it.
    public let about: String
    public var id: Int { parts }

    public static let all: [Varga] = [
        .init(parts: 1, name: "Rasi", about: "The body, and everything at once"), .init(parts: 2, name: "Hora", about: "Wealth"),
        .init(parts: 3, name: "Drekkana", about: "Brothers and sisters"), .init(parts: 4, name: "Chaturthamsa", about: "Home and fortune"),
        .init(parts: 7, name: "Saptamsa", about: "Children"), .init(parts: 9, name: "Navamsa", about: "Marriage, and a planet's real strength"),
        .init(parts: 10, name: "Dasamsa", about: "Work and standing"), .init(parts: 12, name: "Dwadasamsa", about: "Parents"),
        .init(parts: 16, name: "Shodasamsa", about: "Vehicles and comforts"), .init(parts: 20, name: "Vimsamsa", about: "Worship"),
        .init(parts: 24, name: "Siddhamsa", about: "Learning"), .init(parts: 27, name: "Bhamsa", about: "Strong and weak points"),
        .init(parts: 30, name: "Trimsamsa", about: "Troubles"), .init(parts: 40, name: "Khavedamsa", about: "Good and bad turns"),
        .init(parts: 45, name: "Akshavedamsa", about: "Character"), .init(parts: 60, name: "Shashtyamsa", about: "Everything again, finely"),
    ]

    /// The sign a longitude falls in once its own sign is cut into `parts`.
    public static func sign(_ longitude: Double, _ parts: Int) -> Int {
        let s = Int(longitude / 30) % 12, d = longitude - Double(Int(longitude / 30) * 30), odd = s % 2 == 0
        let n = Int(d * Double(parts) / 30)
        /// Where the count opens for moving, fixed and dual signs.
        func open(_ a: Int, _ b: Int, _ c: Int) -> Int { [a, b, c][s % 3] + n }
        let at: Int
        switch parts {
        case 1: at = s
        case 2: at = (n == 0) == odd ? 4 : 3
        case 3: at = s + 4 * n
        case 4: at = s + 3 * n
        case 7: at = (odd ? s : s + 6) + n
        case 9: at = Int(longitude * 108 / 360)
        case 10: at = (odd ? s : s + 8) + n
        case 16, 45: at = open(0, 4, 8)
        case 20: at = open(0, 8, 4)
        case 24: at = (odd ? 4 : 3) + n
        case 27: at = s % 4 * 3 + n
        case 30: at = odd ? (d < 5 ? 0 : d < 10 ? 10 : d < 18 ? 8 : d < 25 ? 2 : 6) : (d < 5 ? 1 : d < 12 ? 5 : d < 20 ? 11 : d < 25 ? 9 : 7)
        case 40: at = (odd ? 0 : 6) + n
        default: at = s + n
        }
        return at % 12
    }
}

// MARK: - Small facts

/// One of five old measures of a planet, 0 to 1.
public struct Measure: Hashable, Sendable, Identifiable {
    public enum Kind: Int, CaseIterable, Sendable { case height, direction, charts, support, light
        public var name: String { ["Height", "Direction", "Charts", "Support", "Brightness"][rawValue] }
        public var line: String {
            ["How near it is to its highest point", "How near it is to the side of the sky it likes", "How many of the 16 divided charts it is at home in",
             "Points it gets from the others where it sits", "Its fixed place in the old order of strength"][rawValue]
        }
    }
    public let kind: Kind
    public let value: Double
    /// In the measure's own units: "42 of 60".
    public let text: String
    public var id: Int { kind.rawValue }
}

/// How one planet regards another, nature and present place together.
public enum Regard: Int, Sendable {
    case bitter = -2, rival, neutral, friend, great
    public var label: String { ["Bitter rival", "Rival", "Neutral", "Friend", "Great friend"][rawValue + 2] }
}

/// A stay of Saturn's that people watch, counted from the birth Moon.
public struct SaturnVisit: Hashable, Sendable, Identifiable {
    public enum Kind: Sendable { case sadeSati, fourth, eighth }
    public let kind: Kind
    public let window: TimeWindow
    /// The signs inside it. Saturn turns back, so one sign can appear twice.
    public let parts: [Stay]
    public var id: Date { window.start }
}

public struct Stay: Hashable, Sendable, Identifiable {
    public let graha: Graha
    public let sign: Int
    /// From the birth Moon, 1 to 12.
    public let house: Int
    public let window: TimeWindow
    public var id: String { "\(graha.rawValue) \(window.start.timeIntervalSince1970)" }

    public init(graha: Graha, sign: Int, house: Int, window: TimeWindow) { (self.graha, self.sign, self.house, self.window) = (graha, sign, house, window) }
}

/// Mars in one of the houses that make a chart "manglik", from one starting point.
public struct MarsCheck: Hashable, Sendable, Identifiable {
    public let from: String
    public let house: Int
    public var counts: Bool { [1, 2, 4, 7, 8, 12].contains(house) }
    public var id: String { from }
}

/// The Sun's return to its birth place in the sky, and the year it opens.
public struct SolarYear: Sendable {
    public let window: TimeWindow
    public let age: Int
    /// Rising sign at that moment, seen from the birthplace. Nil without a birth time.
    public let first: Int?
    public let places: [Graha: Int]
    /// How far the Moon stood from the Sun, for its shape.
    public let moonAngle: Double
    /// The muntha: one sign on from the birth rising sign for each year lived.
    public let muntha: Int?
    public var munthaHouse: Int? { muntha.flatMap { m in first.map { (m - $0 + 12) % 12 + 1 } } }
    /// The year shared out among the nine in dasha proportion.
    public let parts: [Dasha]
}

// MARK: - The whole of it

public struct Depth: Sendable {
    /// Points each planet has in each sign, 0 to 8. Empty without a birth time.
    public let points: [Graha: [Int]]
    /// All seven added up, sign by sign. They always come to 337.
    public let total: [Int]
    public let measures: [Graha: [Measure]]
    /// The seven from the most travelled in its sign to the least, with Jaimini's roles.
    public let roles: [(name: String, graha: Graha, degrees: Double)]
    public let mars: [MarsCheck]
    /// Why Mars is commonly let off, where it is.
    public let marsEased: [String]
    public let saturn: [SaturnVisit]
    public let year: SolarYear
    /// Saturn, Jupiter, Rahu and Ketu, sign by sign, from now for six years.
    public let next: [Stay]
    /// Of the nine planets: fire, earth, air, water.
    public let elements: [[Graha]]
    private let regards: [[Int]]

    static let seven = Array(Graha.allCases.prefix(7))

    /// Brihat Jataka chapter 9. Row: whose points. Column: counted from Sun, Moon, Mars, Mercury, Jupiter, Venus, Saturn, rising sign.
    static let table: [[[Int]]] = [
        [[1, 2, 4, 7, 8, 9, 10, 11], [3, 6, 10, 11], [1, 2, 4, 7, 8, 9, 10, 11], [3, 5, 6, 9, 10, 11, 12], [5, 6, 9, 11], [6, 7, 12], [1, 2, 4, 7, 8, 9, 10, 11], [3, 4, 6, 10, 11, 12]],
        [[3, 6, 7, 8, 10, 11], [1, 3, 6, 7, 10, 11], [2, 3, 5, 6, 9, 10, 11], [1, 3, 4, 5, 7, 8, 10, 11], [1, 4, 7, 8, 10, 11, 12], [3, 4, 5, 7, 9, 10, 11], [3, 5, 6, 11], [3, 6, 10, 11]],
        [[3, 5, 6, 10, 11], [3, 6, 11], [1, 2, 4, 7, 8, 10, 11], [3, 5, 6, 11], [6, 10, 11, 12], [6, 8, 11, 12], [1, 4, 7, 8, 9, 10, 11], [1, 3, 6, 10, 11]],
        [[5, 6, 9, 11, 12], [2, 4, 6, 8, 10, 11], [1, 2, 4, 7, 8, 9, 10, 11], [1, 3, 5, 6, 9, 10, 11, 12], [6, 8, 11, 12], [1, 2, 3, 4, 5, 8, 9, 11], [1, 2, 4, 7, 8, 9, 10, 11], [1, 2, 4, 6, 8, 10, 11]],
        [[1, 2, 3, 4, 7, 8, 9, 10, 11], [2, 5, 7, 9, 11], [1, 2, 4, 7, 8, 10, 11], [1, 2, 4, 5, 6, 9, 10, 11], [1, 2, 3, 4, 7, 8, 10, 11], [2, 5, 6, 9, 10, 11], [3, 5, 6, 12], [1, 2, 4, 5, 6, 7, 9, 10, 11]],
        [[8, 11, 12], [1, 2, 3, 4, 5, 8, 9, 11, 12], [3, 5, 6, 9, 11, 12], [3, 5, 6, 9, 11], [5, 8, 9, 10, 11], [1, 2, 3, 4, 5, 8, 9, 10, 11], [3, 4, 5, 8, 9, 10, 11], [1, 2, 3, 4, 5, 8, 9, 11]],
        [[1, 2, 4, 7, 8, 10, 11], [3, 6, 11], [3, 5, 6, 10, 11, 12], [6, 8, 9, 10, 11, 12], [5, 6, 11, 12], [6, 11, 12], [3, 5, 6, 11], [1, 3, 4, 6, 10, 11]],
    ]

    public init(_ analysis: ChartAnalysis, now: Date = Date(), ayanamsa: Ayanamsa = .lahiri) throws {
        let chart = analysis.chart, at = analysis.placements, eph = Ephemeris(ayanamsa: ayanamsa)

        // Ashtakavarga
        var points: [Graha: [Int]] = [:]
        if let rising = chart.lagnaSign {
            let from = at.prefix(7).map(\.sign) + [rising]
            for (row, graha) in Self.seven.enumerated() {
                var signs = [Int](repeating: 0, count: 12)
                for (column, houses) in Self.table[row].enumerated() { for house in houses { signs[(from[column] + house - 1) % 12] += 1 } }
                points[graha] = signs
            }
        }
        self.points = points
        total = (0..<12).map { sign in points.values.reduce(0) { $0 + $1[sign] } }

        // Five measures
        func gap(_ a: Double, _ b: Double) -> Double { abs((a - b + 540).truncatingRemainder(dividingBy: 360) - 180) }
        let natural: [Graha: Double] = [.sun: 60, .moon: 51.43, .venus: 42.86, .jupiter: 34.29, .mercury: 25.71, .mars: 17.14, .saturn: 8.57]
        // The quarter each is strongest in, as degrees on from the rising point.
        let quarter: [Graha: Double] = [.jupiter: 0, .mercury: 0, .moon: 90, .venus: 90, .saturn: 180, .sun: 270, .mars: 270]
        var measures: [Graha: [Measure]] = [:]
        for graha in Self.seven {
            let high = ChartAnalysis.exaltation[graha]!, longitude = chart.longitudes[graha]!
            let height = 60 - gap(longitude, Double(high.sign * 30) + high.degree) / 3
            let homes = Varga.all.filter { varga in
                let sign = Varga.sign(longitude, varga.parts), lord = Names.signLords[sign]
                return lord == graha || high.sign == sign || ChartAnalysis.friends[graha]!.contains(lord)
            }.count
            var list = [Measure(kind: .height, value: height / 60, text: "\(Int(height.rounded())) of 60")]
            if let rising = chart.ascendant {
                let direction = 60 - gap(longitude, rising + quarter[graha]!) / 3
                list.append(Measure(kind: .direction, value: direction / 60, text: "\(Int(direction.rounded())) of 60"))
            }
            list.append(Measure(kind: .charts, value: Double(homes) / 16, text: "\(homes) of 16"))
            if let own = points[graha]?[at[graha.rawValue].sign] { list.append(Measure(kind: .support, value: Double(own) / 8, text: "\(own) of 8")) }
            list.append(Measure(kind: .light, value: natural[graha]! / 60, text: "\(Int(natural[graha]!.rounded())) of 60"))
            measures[graha] = list
        }
        self.measures = measures

        // Regard: nature, then whether they stand within three signs of each other.
        regards = Self.seven.map { a in Self.seven.map { b in
            guard a != b else { return 0 }
            let nature = ChartAnalysis.friends[a]!.contains(b) ? 1 : a.enemies.contains(b) ? -1 : 0
            let place = (at[b.rawValue].sign - at[a.rawValue].sign + 12) % 12 + 1
            return nature + ([2, 3, 4, 10, 11, 12].contains(place) ? 1 : -1)
        } }

        let names = ["You", "Work and advisers", "Siblings and teachers", "Mother", "Children", "Rivals", "Partner"]
        roles = Array(zip(names, at.prefix(7).sorted { $0.degrees > $1.degrees }).map { ($0, $1.graha, $1.degrees) })
        elements = (0..<4).map { e in at.filter { $0.sign % 4 == e }.map(\.graha) }

        // Mars
        func count(_ from: Int) -> Int { (at[Graha.mars.rawValue].sign - from + 12) % 12 + 1 }
        mars = [chart.lagnaSign.map { MarsCheck(from: "Rising sign", house: count($0)) }, MarsCheck(from: "Moon", house: count(chart.moonSign)), MarsCheck(from: "Venus", house: count(at[Graha.venus.rawValue].sign))].compactMap { $0 }
        let m = at[Graha.mars.rawValue]
        marsEased = [[.own, .moolatrikona].contains(m.dignity) ? "Mars is in its own sign" : m.dignity == .exalted ? "Mars is exalted" : nil,
                     m.sign == at[Graha.jupiter.rawValue].sign ? "Jupiter sits with it" : ChartAnalysis.glances(.jupiter).contains((m.sign - at[Graha.jupiter.rawValue].sign + 12) % 12 + 1) ? "Jupiter looks at it" : nil].compactMap { $0 }

        // Saturn, sign by sign, for a hundred years
        let birth = chart.details.instant(), moon = chart.moonSign
        let stays = try Self.stays(.saturn, from: birth, to: birth + 100 * 365.25 * 86400, step: 8, moon, eph)
        var visits: [SaturnVisit] = []
        for (kind, houses) in [(SaturnVisit.Kind.sadeSati, Set([12, 1, 2])), (.fourth, [4]), (.eighth, [8])] {
            var group: [Stay] = []
            func close() { if let a = group.first, let b = group.last { visits.append(SaturnVisit(kind: kind, window: .init(start: a.window.start, end: b.window.end), parts: group)) }; group = [] }
            for stay in stays where houses.contains(stay.house) {
                if let last = group.last, stay.window.start.timeIntervalSince(last.window.end) > 2 * 365.25 * 86400 { close() }
                group.append(stay)
            }
            close()
        }
        saturn = visits.sorted { $0.window.start < $1.window.start }

        next = try [Graha.saturn, .jupiter, .rahu, .ketu].flatMap { try Self.stays($0, from: now, to: now + 6 * 365.25 * 86400, step: 3, moon, eph) }

        // The birthday year
        let natalSun = chart.longitudes[.sun]!, tropical = 365.25636 * 86400
        func back(_ age: Int) throws -> Date {
            var t = birth + Double(age) * tropical
            for _ in 0..<8 {
                let p = try eph.position(.sun, t)
                t += (natalSun - p.longitude + 540).truncatingRemainder(dividingBy: 360).advanced(by: -180) / p.speed * 86400
            }
            return t
        }
        var age = max(0, Int(now.timeIntervalSince(birth) / tropical))
        while age > 0, try back(age) > now { age -= 1 }
        while try back(age + 1) <= now { age += 1 }
        let open = try back(age), end = try back(age + 1)
        var places: [Graha: Int] = [:]
        for graha in Graha.allCases { places[graha] = Int(try eph.position(graha, open).longitude / 30) }
        var start = open, turn = (chart.nakshatra + age) % 9
        let parts = (0..<9).map { _ -> Dasha in
            let lord = Names.dashaOrder[turn], stop = start + end.timeIntervalSince(open) * BirthChart.dashaYears[lord]! / 120
            defer { start = stop; turn = (turn + 1) % 9 }
            return Dasha(lord: lord, window: .init(start: start, end: stop))
        }
        year = SolarYear(window: .init(start: open, end: end), age: age,
                         first: chart.details.timeKnown ? Int(try eph.ascendant(open, chart.details.place) / 30) : nil, places: places,
                         moonAngle: (try eph.position(.moon, open).longitude - eph.position(.sun, open).longitude + 360).truncatingRemainder(dividingBy: 360),
                         muntha: chart.lagnaSign.map { ($0 + age) % 12 }, parts: parts)
    }

    public func regard(_ a: Graha, _ b: Graha) -> Regard { Regard(rawValue: regards[a.rawValue][b.rawValue])! }

    /// Every unbroken stay in a sign. Slow planets turn back over a border, so a sign can come twice.
    static func stays(_ graha: Graha, from: Date, to: Date, step days: Double, _ moon: Int, _ eph: Ephemeris) throws -> [Stay] {
        func sign(_ t: Date) throws -> Int { Int(try eph.position(graha, t).longitude / 30) }
        var out: [Stay] = [], open = from, here = try sign(from), t = from
        func add(_ end: Date) { out.append(Stay(graha: graha, sign: here, house: (here - moon + 12) % 12 + 1, window: .init(start: open, end: end))) }
        while t < to {
            let next = min(t + days * 86400, to), there = try sign(next)
            if there != here {
                var low = t, high = next
                while high.timeIntervalSince(low) > 60 {
                    let middle = low + high.timeIntervalSince(low) / 2
                    if try sign(middle) == here { low = middle } else { high = middle }
                }
                add(high)
                (open, here) = (high, there)
            }
            t = next
        }
        add(to)
        return out
    }
}

// MARK: - Stones, days and numbers

extension Graha {
    /// Phaladeepika 2.29, which names agate and lapis or turquoise for the nodes.
    public var stone: String { ["Ruby", "Pearl", "Coral", "Emerald", "Topaz", "Diamond", "Blue sapphire", "Agate", "Lapis lazuli"][rawValue] }
    /// The weekday it rules. The nodes have none.
    public var weekday: String? { ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"][safe: rawValue] }
    public static func number(_ n: Int) -> Graha { allCases.first { $0.number == n }! }
}

extension Array { subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil } }

extension BirthDetails {
    /// This year's number: birth day and month with the year that opened last birthday.
    public func yearNumber(_ year: Int) -> Int { Self.reduce(String(year * 10000 + month * 100 + day).compactMap(\.wholeNumberValue).reduce(0, +)) }
    /// How often each digit 1 to 9 is in the date, for the old Lo Shu square.
    public var digits: [Int] {
        let all = "\(day)\(month)\(year)".compactMap(\.wholeNumberValue)
        return (1...9).map { d in all.filter { $0 == d }.count }
    }
}
