//
//  ChartAnalysis.swift
//  NaadiKit
//
//  What the classical books look at in a birth chart: how each planet is placed,
//  who rules and watches each house, which combinations are really there, and the
//  whole run of life periods. Only facts and named rules. The words come from
//  Library.swift.
//

import Foundation

public enum Dignity: String, Sendable, Codable {
    case exalted, moolatrikona, own, friend, neutral, enemy, debilitated

    public var label: String {
        switch self {
        case .exalted: return "Exalted"
        case .moolatrikona: return "In its best own sign"
        case .own: return "In its own sign"
        case .friend: return "In a friend's sign"
        case .neutral: return "In a neutral sign"
        case .enemy: return "In a rival's sign"
        case .debilitated: return "Debilitated"
        }
    }
    /// -2 ... 3
    var weight: Int {
        switch self {
        case .exalted: return 3
        case .moolatrikona, .own: return 2
        case .friend: return 1
        case .neutral: return 0
        case .enemy: return -1
        case .debilitated: return -2
        }
    }
}

public struct Placement: Sendable, Hashable, Identifiable {
    public let graha: Graha
    public let longitude: Double
    public let sign: Int
    public let degrees: Double
    /// 1 to 12, counted by whole signs.
    public let house: Int
    public let nakshatra: Int
    public let pada: Int
    public let dignity: Dignity
    public let isRetrograde: Bool
    public let isCombust: Bool
    /// The sign in the navamsa, the ninth division.
    public let navamsa: Int
    public var isVargottama: Bool { navamsa == sign }
    public var id: Int { graha.rawValue }
}

public struct House: Sendable, Hashable, Identifiable {
    public enum Level: Int, Sendable { case care, mixed, steady, strong
        public var label: String { ["Needs care", "Mixed", "Steady", "Well supported"][rawValue] }
    }
    /// 1 to 12.
    public let number: Int
    public let sign: Int
    public let lord: Graha
    /// Where the lord went, 1 to 12.
    public let lordHouse: Int
    public let occupants: [Graha]
    public let watchers: [Graha]
    public let level: Level
    /// The tally behind `level`, one line each.
    public let reasons: [Reason]
    public var id: Int { number }

    public struct Reason: Sendable, Hashable {
        public let text: String
        public let points: Int
    }
    /// 0.12 to 1, for drawing.
    public let fill: Double
}

public struct LifePeriod: Sendable, Hashable, Identifiable {
    public let lord: Graha
    public let window: TimeWindow
    public let ageFrom: Double
    public let ageTo: Double
    public var id: Date { window.start }
}

public struct ChartAnalysis: Sendable {
    public let chart: BirthChart
    /// The first house: the rising sign, or the Moon's sign when the birth time is unknown.
    public let first: Int
    public let countsFromMoon: Bool
    public let placements: [Placement]
    public let houses: [House]
    public let combinations: [Combination]
    public let periods: [LifePeriod]

    public subscript(_ graha: Graha) -> Placement { placements[graha.rawValue] }

    // MARK: Tables from the Brihat Parashara Hora Shastra

    /// Sign and degree of deepest exaltation. The nodes are disputed; Taurus and Scorpio follow the commonest reading.
    static let exaltation: [Graha: (sign: Int, degree: Double)] = [
        .sun: (0, 10), .moon: (1, 3), .mars: (9, 28), .mercury: (5, 15), .jupiter: (3, 5), .venus: (11, 27), .saturn: (6, 20), .rahu: (1, 20), .ketu: (7, 20)]
    static let moolatrikona: [Graha: (sign: Int, from: Double, to: Double)] = [
        .sun: (4, 0, 20), .moon: (1, 3, 30), .mars: (0, 0, 12), .mercury: (5, 15, 20), .jupiter: (8, 0, 10), .venus: (6, 0, 15), .saturn: (10, 0, 20)]
    static let friends: [Graha: Set<Graha>] = [
        .sun: [.moon, .mars, .jupiter], .moon: [.sun, .mercury], .mars: [.sun, .moon, .jupiter], .mercury: [.sun, .venus],
        .jupiter: [.sun, .moon, .mars], .venus: [.mercury, .saturn], .saturn: [.mercury, .venus], .rahu: [.mercury, .venus, .saturn], .ketu: [.mercury, .venus, .saturn]]
    /// Degrees from the Sun inside which a planet is lost in its light.
    static func combustion(_ graha: Graha, retrograde: Bool) -> Double? {
        switch graha {
        case .moon: return 12
        case .mars: return 17
        case .mercury: return retrograde ? 12 : 14
        case .jupiter: return 11
        case .venus: return retrograde ? 8 : 10
        case .saturn: return 15
        default: return nil
        }
    }
    /// Houses a planet looks at, counted from its own as 1.
    public static func glances(_ graha: Graha) -> [Int] {
        switch graha {
        case .mars: return [4, 7, 8]
        case .jupiter: return [5, 7, 9]
        case .saturn: return [3, 7, 10]
        case .rahu, .ketu: return []
        default: return [7]
        }
    }

    static func dignity(_ graha: Graha, sign: Int, degrees: Double) -> Dignity {
        if let e = exaltation[graha] {
            // Mercury and the Moon are exalted in a sign they also rule or favour; the degree decides.
            if e.sign == sign, graha != .mercury || degrees <= 15, graha != .moon || degrees <= 3 { return .exalted }
            if (e.sign + 6) % 12 == sign { return .debilitated }
        }
        if let m = moolatrikona[graha], m.sign == sign, degrees >= m.from, degrees <= m.to { return .moolatrikona }
        let lord = Names.signLords[sign]
        if lord == graha { return .own }
        if friends[graha]!.contains(lord) { return .friend }
        return graha.enemies.contains(lord) ? .enemy : .neutral
    }

    public init(_ chart: BirthChart) {
        self.chart = chart
        let first = chart.lagnaSign ?? chart.moonSign
        self.first = first
        countsFromMoon = chart.lagnaSign == nil
        func house(_ sign: Int) -> Int { (sign - first + 12) % 12 + 1 }

        let sun = chart.longitudes[.sun]!
        let placements = Graha.allCases.map { graha -> Placement in
            let longitude = chart.longitudes[graha]!, sign = Int(longitude / 30), degrees = longitude - Double(sign * 30)
            let retrograde = chart.retrograde.contains(graha)
            let gap = abs((longitude - sun + 540).truncatingRemainder(dividingBy: 360) - 180)
            return Placement(graha: graha, longitude: longitude, sign: sign, degrees: degrees, house: house(sign),
                             nakshatra: Int(longitude * 27 / 360), pada: Int(longitude * 108 / 360) % 4 + 1,
                             dignity: Self.dignity(graha, sign: sign, degrees: degrees), isRetrograde: retrograde,
                             isCombust: Self.combustion(graha, retrograde: retrograde).map { gap <= $0 } ?? false,
                             navamsa: Int(longitude * 108 / 360) % 12)
        }
        self.placements = placements

        // The Moon helps when it is bright, Mercury when it keeps kind company.
        let moonGap = (chart.longitudes[.moon]! - sun + 360).truncatingRemainder(dividingBy: 360)
        let isBright = (72...288).contains(moonGap)
        let harsh: Set<Graha> = [.sun, .mars, .saturn, .rahu, .ketu]
        let mercury = placements[Graha.mercury.rawValue]
        let mercuryKind = !placements.contains { harsh.contains($0.graha) && $0.house == mercury.house }
        func isKind(_ graha: Graha) -> Bool {
            switch graha {
            case .jupiter, .venus: return true
            case .moon: return isBright
            case .mercury: return mercuryKind
            default: return false
            }
        }

        /// The two that can be either say why they count as hard.
        func hard(_ graha: Graha) -> String { graha == .moon ? "The thin Moon" : graha == .mercury ? "Mercury, in hard company," : graha.english }

        houses = (1...12).map { number in
            let sign = (first + number - 1) % 12, lord = Names.signLords[sign], at = placements[lord.rawValue]
            let occupants = placements.filter { $0.house == number }.map(\.graha)
            let watchers = placements.filter { p in Self.glances(p.graha).contains { (p.house + $0 - 2) % 12 + 1 == number } }.map(\.graha)
            var reasons: [House.Reason] = []
            if at.dignity.weight != 0 { reasons.append(.init(text: "\(lord.english), its ruler, is \(at.dignity.label.prefix(1).lowercased() + at.dignity.label.dropFirst())", points: at.dignity.weight)) }
            if [1, 4, 5, 7, 9, 10, 11].contains(at.house) { reasons.append(.init(text: "The ruler sits in house \(at.house), a helpful one", points: 1)) }
            // In the hard houses a hard house's own ruler is counted as a good thing.
            else if [6, 8, 12].contains(at.house), ![6, 8, 12].contains(number) { reasons.append(.init(text: "The ruler sits in house \(at.house), a hard one", points: -1)) }
            if at.isCombust { reasons.append(.init(text: "The ruler is lost in the Sun's light", points: -1)) }
            for one in occupants {
                if isKind(one) { reasons.append(.init(text: "\(one.english) is here and kind", points: 1)) }
                // Hard planets are said to do well in houses 3, 6 and 11.
                else if [3, 6, 11].contains(number) { reasons.append(.init(text: "\(hard(one)) is here, and hard planets do well in house \(number)", points: 1)) }
                else if one != lord { reasons.append(.init(text: "\(hard(one)) is here and hard\([.exalted, .own, .moolatrikona].contains(placements[one.rawValue].dignity) ? ", even when well placed" : "")", points: -1)) }
            }
            for one in watchers where !occupants.contains(one) {
                if one == lord { reasons.append(.init(text: "\(one.english), its ruler, looks at it", points: 1)) }
                else if isKind(one) { reasons.append(.init(text: "\(one.english) looks at it kindly", points: 1)) }
                else if [.mars, .saturn].contains(one) { reasons.append(.init(text: "\(one.english) looks at it hard", points: -1)) }
            }
            let total = reasons.map(\.points).reduce(0, +)
            let level: House.Level = total >= 3 ? .strong : total >= 1 ? .steady : total >= -1 ? .mixed : .care
            return House(number: number, sign: sign, lord: lord, lordHouse: at.house, occupants: occupants, watchers: watchers,
                         level: level, reasons: reasons, fill: min(max((Double(total) + 5) / 10, 0.12), 1))
        }

        combinations = Combination.found(placements, first: first, hasLagna: chart.lagnaSign != nil)
        periods = chart.lifePeriods()
    }
}

extension BirthChart {
    /// Every maha dasha from birth to 120, the first already partly spent.
    public func lifePeriods() -> [LifePeriod] {
        let birth = details.instant(), position = longitudes[.moon]! * 27 / 360, order = Names.dashaOrder
        var index = Int(position) % 9
        var start = birth - (position - position.rounded(.down)) * Self.dashaYears[order[index]]! * Self.year
        return (0..<9).map { _ in
            let end = start + Self.dashaYears[order[index]]! * Self.year
            defer { start = end; index = (index + 1) % 9 }
            let from = max(start, birth)
            return LifePeriod(lord: order[index], window: TimeWindow(start: from, end: end),
                              ageFrom: from.timeIntervalSince(birth) / Self.year, ageTo: end.timeIntervalSince(birth) / Self.year)
        }
    }

    /// The nine parts of the maha dasha that contains `date`.
    public func parts(at date: Date) -> [Dasha] {
        guard let maha = dashas(at: date).first else { return [] }
        var index = Names.dashaOrder.firstIndex(of: maha.lord)!, start = maha.window.start
        let length = maha.window.end.timeIntervalSince(maha.window.start)
        return (0..<9).map { _ in
            let lord = Names.dashaOrder[index], end = start + length * Self.dashaYears[lord]! / 120
            defer { start = end; index = (index + 1) % 9 }
            return Dasha(lord: lord, window: TimeWindow(start: start, end: end))
        }
    }
}

/// A named combination that is really in the chart. The rules are the ones the
/// cited verses give; Resources/library/combinations.txt holds book and verse.
public struct Combination: Sendable, Hashable, Identifiable {
    /// The row in combinations.txt.
    public let key: String
    /// Why it is there, in this chart's own planets and houses.
    public let rule: String
    public let grahas: [Graha]
    public let isHelpful: Bool
    public var id: String { key + rule }

    static func found(_ p: [Placement], first: Int, hasLagna: Bool) -> [Combination] {
        var out: [Combination] = []
        func add(_ key: String, _ rule: String, _ grahas: [Graha], helpful: Bool = true) {
            out.append(Combination(key: key, rule: rule, grahas: grahas, isHelpful: helpful))
        }
        func at(_ g: Graha) -> Placement { p[g.rawValue] }
        /// Counted from one planet to another, its own sign being 1.
        func count(_ from: Graha, _ to: Graha) -> Int { (at(to).sign - at(from).sign + 12) % 12 + 1 }
        func lord(_ house: Int) -> Graha { Names.signLords[(first + house - 1) % 12] }
        func here(_ house: Int) -> [Graha] { p.filter { $0.house == house }.map(\.graha) }
        func names(_ list: [Graha]) -> String { list.map(\.english).formatted(.list(type: .and)) }
        let five: [Graha] = [.mars, .mercury, .jupiter, .venus, .saturn], kind: Set<Graha> = [.mercury, .jupiter, .venus]
        let harsh: Set<Graha> = [.sun, .mars, .saturn, .rahu, .ketu]
        let angles: Set<Int> = [1, 4, 7, 10], hard: Set<Int> = [6, 8, 12], good: Set<Int> = [1, 4, 5, 7, 9, 10]
        let best: Set<Dignity> = [.exalted, .moolatrikona, .own]

        // From the Moon
        if angles.contains(count(.moon, .jupiter)) { add("gajakesari", count(.moon, .jupiter) == 1 ? "Jupiter is with your Moon" : "Jupiter is in house \(count(.moon, .jupiter)) counted from your Moon", [.moon, .jupiter]) }
        let after = five.filter { count(.moon, $0) == 2 }, before = five.filter { count(.moon, $0) == 12 }
        if !after.isEmpty, !before.isEmpty { add("durudhura", "\(names(before)) before your Moon, \(names(after)) after it", before + after) }
        else if !after.isEmpty { add("sunapha", "\(names(after)) in the sign after your Moon", after) }
        else if !before.isEmpty { add("anapha", "\(names(before)) in the sign before your Moon", before) }
        else {
            let rescue = five.filter { angles.contains(count(.moon, $0)) }
            if rescue.isEmpty { add("kemadruma", "No planet beside your Moon", [.moon], helpful: false) }
            else { add("kemadruma_bhanga", "No planet beside your Moon, but \(names(rescue)) in its angles", [.moon] + rescue) }
        }
        if kind.allSatisfy({ [6, 7, 8].contains(count(.moon, $0)) }) { add("adhi", "Mercury, Jupiter and Venus in houses 6 to 8 from your Moon", [.mercury, .jupiter, .venus]) }
        if count(.moon, .mars) == 1 { add("chandra_mangala", "The Moon and Mars share a sign", [.moon, .mars]) }

        // From the Sun
        if count(.sun, .mercury) == 1 { add("budha_aditya", "The Sun and Mercury share a sign", [.sun, .mercury]) }
        let morning = five.filter { count(.sun, $0) == 12 }, evening = five.filter { count(.sun, $0) == 2 }
        if !morning.isEmpty, !evening.isEmpty { add("ubhayachari", "\(names(morning)) before the Sun, \(names(evening)) after it", morning + evening) }
        else if !evening.isEmpty { add("vesi", "\(names(evening)) in the sign after the Sun", evening) }
        else if !morning.isEmpty { add("vasi", "\(names(morning)) in the sign before the Sun", morning) }

        // All seven on one side of the nodes
        let sides = Set(p.prefix(7).map { ($0.longitude - at(.rahu).longitude + 360).truncatingRemainder(dividingBy: 360) < 180 })
        if sides.count == 1 { add("kala_sarpa", "All seven planets lie on one side of Rahu and Ketu", [.rahu, .ketu], helpful: false) }

        // The rest are counted from the rising sign.
        guard hasLagna else { return out }

        let great: [Graha: String] = [.mars: "ruchaka", .mercury: "bhadra", .jupiter: "hamsa", .venus: "malavya", .saturn: "sasa"]
        for g in five where angles.contains(at(g).house) && best.contains(at(g).dignity) {
            add(great[g]!, "\(g.english) in its own or exalted sign, in house \(at(g).house)", [g])
        }
        if kind.allSatisfy({ [6, 7, 8].contains(at($0).house) }) { add("lagnadhi", "Mercury, Jupiter and Venus in houses 6 to 8", [.mercury, .jupiter, .venus]) }
        let tenth = here(10), fromMoon = p.filter { count(.moon, $0.graha) == 10 }.map(\.graha)
        for (list, place) in [(tenth, "in house 10"), (fromMoon, "in house 10 from your Moon")] where list.contains(where: kind.contains) && !list.contains(where: harsh.contains) {
            add("amala", "\(names(list.filter(kind.contains))) \(place), with no harsh planet there", list.filter(kind.contains))
            break
        }
        let sideA = here(2), sideB = here(12)
        if sideA.contains(where: kind.contains), sideB.contains(where: kind.contains), !(sideA + sideB).contains(where: harsh.contains) {
            add("subhakartari", "Kind planets on both sides of your rising sign", (sideB + sideA).filter(kind.contains))
        }
        if [6, 8, 12].contains(count(.jupiter, .moon)), !angles.contains(at(.moon).house) { add("shakata", "Your Moon is in house \(count(.jupiter, .moon)) from Jupiter", [.moon, .jupiter], helpful: false) }
        if [lord(9), .venus].allSatisfy({ best.contains(at($0).dignity) && good.contains(at($0).house) }) { add("lakshmi", "Venus and the ruler of house 9 are both strong and well placed", Array(Set([lord(9), .venus]))) }
        if kind.allSatisfy({ good.union([2]).contains(at($0).house) }), at(.jupiter).dignity.weight >= 1 { add("saraswati", "Mercury, Jupiter and Venus all well placed, Jupiter in a sign it likes", [.mercury, .jupiter, .venus]) }

        // By rulership. A ruler that also holds 6, 8 or 12 is left out, as the text asks.
        func swaps(_ a: Graha, _ b: Graha) -> Bool { Names.signLords[at(a).sign] == b && Names.signLords[at(b).sign] == a }
        func glance(_ a: Graha, _ b: Graha) -> Bool { ChartAnalysis.glances(a).contains(count(a, b)) }
        let spoiled = Set(hard.map(lord))
        var seen = Set<Set<Graha>>()
        for a in [1, 4, 7, 10].map(lord) { for t in [5, 9].map(lord) where a != t && !spoiled.contains(a) && !spoiled.contains(t) && !seen.contains([a, t]) {
            let how = at(a).sign == at(t).sign && good.contains(at(a).house) ? "share house \(at(a).house)" : swaps(a, t) ? "are in each other's signs" : glance(a, t) && glance(t, a) ? "look at each other" : nil
            guard let how else { continue }
            seen.insert([a, t])
            add("raja_kendra_trikona", "\(a.english) and \(t.english), rulers of an angle and a trine, \(how)", [a, t])
        } }
        if lord(9) != lord(10), at(lord(9)).sign == at(lord(10)).sign, !hard.contains(at(lord(9)).house) {
            add("dharma_karmadhipati", "\(lord(9).english) and \(lord(10).english), rulers of houses 9 and 10, share house \(at(lord(9)).house)", [lord(9), lord(10)])
        }
        let wealth: [Graha: [Graha]] = [.venus: [.mars], .mercury: [.moon, .mars, .jupiter], .sun: [.saturn, .moon, .jupiter], .saturn: [.sun, .moon], .jupiter: [.mercury], .mars: [.venus], .moon: [.saturn]]
        if at(lord(5)).house == 5, wealth[lord(5)]!.allSatisfy({ at($0).house == 11 }) {
            add("dhana", "\(lord(5).english) in its own sign in house 5, \(names(wealth[lord(5)]!)) in house 11", [lord(5)] + wealth[lord(5)]!)
        }
        for (house, key) in [(6, "harsha"), (8, "sarala"), (12, "vimala")] where hard.contains(at(lord(house)).house) {
            add(key, "\(lord(house).english), ruler of house \(house), sits in house \(at(lord(house)).house)", [lord(house)])
        }

        // Exchanges and rescues
        for a in 1...11 { for b in (a + 1)...12 where lord(a) != lord(b) && at(lord(a)).house == b && at(lord(b)).house == a {
            let key = hard.contains(a) || hard.contains(b) ? "dainya_parivartana" : a == 3 || b == 3 ? "khala_parivartana" : "maha_parivartana"
            add(key, "\(lord(a).english) and \(lord(b).english) sit in each other's houses, \(a) and \(b)", [lord(a), lord(b)], helpful: key == "maha_parivartana")
        } }
        func central(_ g: Graha) -> Bool { angles.contains(at(g).house) || angles.contains(count(.moon, g)) }
        for g in Graha.allCases.prefix(7) where at(g).dignity == .debilitated {
            let host = Names.signLords[at(g).sign], home = Names.signLords[ChartAnalysis.exaltation[g]!.sign]
            let why = central(host) ? "\(host.english), the ruler of its sign, is in an angle" : central(home) ? "\(home.english), ruler of its exalted sign, is in an angle"
                : host != home && angles.contains(count(host, home)) ? "the two rulers that lift it are in angles from each other" : glance(host, g) ? "\(host.english), the ruler of its sign, looks at it" : nil
            if let why { add("neecha_bhanga", "\(g.english) is debilitated, but \(why)", Array(Set([g, host, home]))) }
        }
        return out
    }
}
