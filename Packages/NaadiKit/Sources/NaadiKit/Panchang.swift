//
//  Panchang.swift
//  NaadiKit
//
//  The impersonal half: what the sky and the calendar say for one place on one
//  panchang day, which runs from sunrise to the next sunrise.
//

import Foundation

public struct Muhurta: Hashable, Sendable, Identifiable {
    public enum Kind: String, Sendable {
        case brahma, abhijit, vijaya, amrit
        case rahu, yamaganda, gulika, durmuhurta, varjyam, bhadra

        public var isGood: Bool { [.brahma, .abhijit, .vijaya, .amrit].contains(self) }

        public var name: String {
            switch self {
            case .brahma: return "Brahma Muhurta"
            case .abhijit: return "Abhijit Muhurta"
            case .vijaya: return "Vijaya Muhurta"
            case .amrit: return "Amrit Kaal"
            case .rahu: return "Rahu Kaal"
            case .yamaganda: return "Yamaganda"
            case .gulika: return "Gulika Kaal"
            case .durmuhurta: return "Dur Muhurta"
            case .varjyam: return "Varjyam"
            case .bhadra: return "Bhadra"
            }
        }

        public var advice: String {
            switch self {
            case .brahma: return "Prayer, study, planning"
            case .abhijit: return "The day's safest slot to begin"
            case .vijaya: return "Applications, pitches, journeys"
            case .amrit: return "Good for anything important"
            case .rahu: return "Don't start anything new"
            case .yamaganda: return "Skip travel and money moves"
            case .gulika: return "What you do now tends to repeat"
            case .durmuhurta: return "Let it pass before starting"
            case .varjyam: return "Pause important work"
            case .bhadra: return "Avoid launches and ceremonies"
            }
        }
    }

    public let kind: Kind
    public let window: TimeWindow
    public var id: String { "\(kind.rawValue)-\(window.start.timeIntervalSince1970)" }
}

extension Panchang {
    /// The hours as they are shown. Where a good one runs into Rahu Kaal or Bhadra, avoiding wins: only the longest clear stretch of it is left, or nothing.
    public var clearHours: [Muhurta] {
        let avoid = muhurtas.filter { [.rahu, .bhadra].contains($0.kind) }.map(\.window)
        return muhurtas.compactMap { one in
            guard one.kind.isGood else { return one }
            var left = [one.window]
            for bad in avoid {
                left = left.flatMap { [TimeWindow(start: $0.start, end: min($0.end, bad.start)), TimeWindow(start: max($0.start, bad.end), end: $0.end)] }.filter { $0.end.timeIntervalSince($0.start) >= 60 }
            }
            return left.max { $0.end.timeIntervalSince($0.start) < $1.end.timeIntervalSince($1.start) }.map { Muhurta(kind: one.kind, window: $0) }
        }
        .sorted { $0.window.start < $1.window.start }
    }
}

public struct Choghadiya: Hashable, Sendable {
    public enum Quality: Sendable { case good, neutral, bad }
    public let name: String
    public let quality: Quality
    public let window: TimeWindow
    public let isDay: Bool
}

public struct Hora: Hashable, Sendable {
    public let lord: Graha
    public let window: TimeWindow
}

public struct LunarDate: Hashable, Sendable {
    /// 0 = Chaitra. Months run new moon to new moon (amanta).
    public let amantaMonth: Int
    public let isAdhika: Bool
    public let tithi: Int
    public let shaka: Int

    public var isShukla: Bool { tithi < 15 }
    public var vikram: Int { shaka + 135 }
    /// Months run full moon to full moon, as in most of north India.
    public var purnimantaMonth: Int { isShukla || isAdhika ? amantaMonth : (amantaMonth + 1) % 12 }
    public var amantaName: String { (isAdhika ? "Adhika " : "") + Names.months[amantaMonth] }
    public var purnimantaName: String { (isAdhika ? "Adhika " : "") + Names.months[purnimantaMonth] }
    public var samvatsara: String { Names.samvatsaras[(shaka + 11) % 60] }
    public var ritu: String { Names.ritus[amantaMonth / 2] }
}

public struct Panchang: Sendable {
    public let place: Place
    /// Local midnight of the civil date whose sunrise opens this day.
    public let civilDate: Date
    public let sunrise: Date
    public let sunset: Date
    public let nextSunrise: Date
    public let moonrise: Date?
    public let moonset: Date?
    /// 0 = Sunday. Changes at sunrise, not midnight.
    public let weekday: Int
    public let tithis: [Span]
    public let nakshatras: [Span]
    public let yogas: [Span]
    public let karanas: [Span]
    public let moonSigns: [Span]
    public let sunSign: Int
    public let lunar: LunarDate
    /// The Tamil solar date.
    public let tamil: TamilDate?
    public let muhurtas: [Muhurta]
    public let choghadiyas: [Choghadiya]
    public let horas: [Hora]
    public let observances: [String]

    public var window: TimeWindow { TimeWindow(start: sunrise, end: nextSunrise) }
    public var lord: Graha { Names.weekdayLords[weekday] }
    /// Direction traditionally avoided for setting out.
    public var dishaShool: String { ["west", "east", "north", "north", "south", "west", "east"][weekday] }
    public var ayana: String { (3...8).contains(sunSign) ? "Dakshinayana" : "Uttarayana" }

    public func active(at date: Date) -> [Muhurta] { muhurtas.filter { $0.window.contains(date) } }
    public func choghadiya(at date: Date) -> Choghadiya? { choghadiyas.first { $0.window.contains(date) } }
    public func hora(at date: Date) -> Hora? { horas.first { $0.window.contains(date) } }

    public static func current(_ spans: [Span], at date: Date) -> Span {
        spans.first { date >= $0.start && date < $0.end } ?? (date < spans[0].start ? spans[0] : spans[spans.count - 1])
    }

    // MARK: - Building

    /// The panchang day in force at `now`: before sunrise that is still yesterday's.
    public static func containing(_ now: Date, at place: Place, ayanamsa: Ayanamsa = .lahiri) throws -> Panchang {
        let today = try Panchang(on: now, at: place, ayanamsa: ayanamsa)
        guard now < today.sunrise else { return today }
        let noonYesterday = place.calendar.date(byAdding: .hour, value: -12, to: place.calendar.startOfDay(for: now))!
        return try Panchang(on: noonYesterday, at: place, ayanamsa: ayanamsa)
    }

    /// The panchang day that opens on the civil date holding `date`, local to `place`.
    public init(on date: Date, at place: Place, ayanamsa: Ayanamsa = .lahiri) throws {
        let eph = Ephemeris(ayanamsa: ayanamsa)
        let sun = try SunTimes(on: date, at: place, eph)
        let (rise, set, nextRise) = (sun.rise, sun.set, sun.nextRise)
        guard let previousSet = eph.next(.set, of: .sun, after: rise - 86400, at: place), previousSet < rise
        else { throw NaadiError.noSunrise }

        self.place = place
        civilDate = sun.midnight
        sunrise = rise
        sunset = set
        nextSunrise = nextRise
        moonrise = eph.next(.rise, of: .moon, after: rise, at: place).flatMap { $0 < nextRise ? $0 : nil }
        moonset = eph.next(.set, of: .moon, after: rise, at: place).flatMap { $0 < nextRise ? $0 : nil }
        let weekday = place.calendar.component(.weekday, from: rise) - 1
        self.weekday = weekday

        tithis = try eph.spans(.tithi, from: rise, to: nextRise)
        nakshatras = try eph.spans(.nakshatra, from: rise, to: nextRise)
        yogas = try eph.spans(.yoga, from: rise, to: nextRise)
        karanas = try eph.spans(.karana, from: rise, to: nextRise)
        moonSigns = try eph.spans(.moonSign, from: rise, to: nextRise)
        sunSign = Int(try eph.longitude(.sun, rise) / 30)
        lunar = try Self.lunarDate(at: rise, tithi: tithis[0], place, eph)
        tamil = try? TamilDate(sun, eph)

        let dayLength = set.timeIntervalSince(rise)
        let nightLength = nextRise.timeIntervalSince(set)

        // Muhurtas
        func part(_ index: Int, of parts: Int, from: Date = rise, length: Double = dayLength) -> TimeWindow {
            let unit = length / Double(parts)
            return TimeWindow(start: from + unit * Double(index), end: from + unit * Double(index + 1))
        }
        var list: [Muhurta] = []
        func add(_ kind: Muhurta.Kind, _ window: TimeWindow) { list.append(Muhurta(kind: kind, window: window)) }
        // Second-last fifteenth of the night. It is listed for the coming dawn,
        // the one that falls inside this panchang day.
        add(.brahma, part(13, of: 15, from: set, length: nightLength))
        // Abhijit is not used on Wednesdays, when it is also the dur muhurta.
        if weekday != 3 { add(.abhijit, part(7, of: 15)) }
        add(.vijaya, part(10, of: 15))
        add(.rahu, part([7, 1, 6, 4, 5, 3, 2][weekday], of: 8))
        add(.yamaganda, part([4, 3, 2, 1, 0, 6, 5][weekday], of: 8))
        add(.gulika, part([6, 5, 4, 3, 2, 1, 0][weekday], of: 8))
        for index in [[13], [8, 11], [3], [7], [5, 11], [3, 8], [0, 1]][weekday] { add(.durmuhurta, part(index, of: 15)) }
        if weekday == 2 { add(.durmuhurta, part(6, of: 15, from: set, length: nightLength)) }
        let day = TimeWindow(start: rise, end: nextRise)
        for span in nakshatras {
            let ghati = span.end.timeIntervalSince(span.start) / 60
            for (kind, table) in [(Muhurta.Kind.varjyam, Names.varjyamGhati), (.amrit, Names.amritGhati)] {
                let start = span.start + Double(table[span.index]) * ghati
                if day.contains(start) { add(kind, TimeWindow(start: start, end: start + 4 * ghati)) }
            }
        }
        for span in karanas where Names.karanaIsVishti(span.index) {
            add(.bhadra, TimeWindow(start: max(span.start, rise), end: min(span.end, nextRise)))
        }
        muhurtas = list.sorted { $0.window.start < $1.window.start }

        // Choghadiya: seven kinds cycling through eight parts of day and night.
        let dayCycle = ["Udveg", "Chal", "Labh", "Amrit", "Kaal", "Shubh", "Rog"]
        let nightCycle = ["Shubh", "Amrit", "Chal", "Rog", "Kaal", "Labh", "Udveg"]
        let dayStart = [0, 3, 6, 2, 5, 1, 4][weekday]
        let nightStart = [0, 2, 4, 6, 1, 3, 5][weekday]
        func choghadiya(_ name: String, _ window: TimeWindow, _ isDay: Bool) -> Choghadiya {
            let quality: Choghadiya.Quality = ["Labh", "Amrit", "Shubh"].contains(name) ? .good : name == "Chal" ? .neutral : .bad
            return Choghadiya(name: name, quality: quality, window: window, isDay: isDay)
        }
        choghadiyas = (0..<8).map { choghadiya(dayCycle[(dayStart + $0) % 7], part($0, of: 8), true) }
            + (0..<8).map { choghadiya(nightCycle[(nightStart + $0) % 7], part($0, of: 8, from: set, length: nightLength), false) }

        // Hora: twelve by day and twelve by night, lords in Chaldean order.
        let chaldean: [Graha] = [.saturn, .jupiter, .mars, .sun, .venus, .mercury, .moon]
        let first = chaldean.firstIndex(of: Names.weekdayLords[weekday])!
        horas = (0..<24).map { i in
            Hora(lord: chaldean[(first + i) % 7],
                 window: i < 12 ? part(i, of: 12) : part(i - 12, of: 12, from: set, length: nightLength))
        }

        observances = try Observances.on(sun, lunar: lunar, eph)
    }

    static func lunarDate(at date: Date, tithi: Span, _ place: Place, _ eph: Ephemeris) throws -> LunarDate {
        let synodic = 29.530589 * 86400
        let elapsed = try Ephemeris.Limb.tithi.value(eph, date) / 30
        let newMoon = try eph.crossing(.tithi, 0, near: date - elapsed * synodic)
        let nextNewMoon = try eph.crossing(.tithi, 0, near: date + (1 - elapsed) * synodic)
        let from = Int(try eph.longitude(.sun, newMoon) / 30)
        let to = Int(try eph.longitude(.sun, nextNewMoon) / 30)
        let month = (from + 1) % 12
        let civil = place.calendar.dateComponents([.year, .month], from: date)
        let beforeNewYear = civil.month! <= 4 && month >= 8
        return LunarDate(amantaMonth: month, isAdhika: from == to, tithi: tithi.index,
                         shaka: civil.year! - (beforeNewYear ? 79 : 78))
    }
}

struct SunTimes {
    let place: Place
    let midnight: Date
    let rise: Date
    let set: Date
    let nextRise: Date

    init(on date: Date, at place: Place, _ eph: Ephemeris) throws {
        self.place = place
        midnight = place.calendar.startOfDay(for: date)
        guard let rise = eph.next(.rise, of: .sun, after: midnight, at: place),
              let set = eph.next(.set, of: .sun, after: rise, at: place),
              let nextRise = eph.next(.rise, of: .sun, after: set, at: place),
              nextRise.timeIntervalSince(rise) < 1.1 * 86400,
              place.calendar.isDate(rise, inSameDayAs: midnight)
        else { throw NaadiError.noSunrise }
        self.rise = rise
        self.set = set
        self.nextRise = nextRise
    }

    func neighbour(_ days: Int, _ eph: Ephemeris) throws -> SunTimes {
        let noon = place.calendar.date(byAdding: .hour, value: 12, to: midnight)!
        return try SunTimes(on: place.calendar.date(byAdding: .day, value: days, to: noon)!, at: place, eph)
    }
}

// MARK: - Fasts and festivals

enum Observances {
    /// The moment of the day at which a tithi must be running for it to count.
    enum Moment {
        case sunrise, forenoon, midday, afternoon, dusk, moonrise, midnight

        func date(_ s: SunTimes, _ eph: Ephemeris) -> Date {
            let day = s.set.timeIntervalSince(s.rise)
            let night = s.nextRise.timeIntervalSince(s.set)
            switch self {
            case .sunrise: return s.rise
            case .forenoon: return s.rise + day * 0.45
            case .midday: return s.rise + day * 0.5
            case .afternoon: return s.rise + day * 0.7
            case .dusk: return s.set + night / 15
            case .moonrise: return eph.next(.rise, of: .moon, after: s.set - 3 * 3600, at: s.place) ?? s.set
            case .midnight: return s.set + night / 2
            }
        }
    }

    struct Rule {
        let name: String
        let month: Int?  // amanta, nil = every month
        let tithi: Int
        let moment: Moment
        var later = false  // when the tithi covers the moment on two days, use the second
    }

    static let rules: [Rule] = [
        Rule(name: "Ugadi · Gudi Padwa", month: 0, tithi: 0, moment: .sunrise),
        Rule(name: "Rama Navami", month: 0, tithi: 8, moment: .midday),
        Rule(name: "Hanuman Jayanti", month: 0, tithi: 14, moment: .sunrise),
        Rule(name: "Akshaya Tritiya", month: 1, tithi: 2, moment: .forenoon),
        Rule(name: "Buddha Purnima", month: 1, tithi: 14, moment: .sunrise),
        Rule(name: "Guru Purnima", month: 3, tithi: 14, moment: .sunrise),
        Rule(name: "Nag Panchami", month: 4, tithi: 4, moment: .sunrise),
        Rule(name: "Raksha Bandhan", month: 4, tithi: 14, moment: .sunrise),
        Rule(name: "Krishna Janmashtami", month: 4, tithi: 22, moment: .midnight),
        Rule(name: "Ganesh Chaturthi", month: 5, tithi: 3, moment: .midday),
        Rule(name: "Sharad Navratri begins", month: 6, tithi: 0, moment: .sunrise),
        Rule(name: "Durga Ashtami", month: 6, tithi: 7, moment: .sunrise),
        Rule(name: "Vijayadashami", month: 6, tithi: 9, moment: .afternoon),
        Rule(name: "Sharad Purnima", month: 6, tithi: 14, moment: .midnight),
        Rule(name: "Karwa Chauth", month: 6, tithi: 18, moment: .moonrise),
        Rule(name: "Dhanteras", month: 6, tithi: 27, moment: .dusk),
        Rule(name: "Diwali · Lakshmi Puja", month: 6, tithi: 29, moment: .dusk, later: true),
        Rule(name: "Bhai Dooj", month: 7, tithi: 1, moment: .afternoon),
        Rule(name: "Dev Deepavali", month: 7, tithi: 14, moment: .dusk),
        Rule(name: "Vasant Panchami", month: 10, tithi: 4, moment: .forenoon),
        Rule(name: "Maha Shivaratri", month: 10, tithi: 28, moment: .midnight),
        Rule(name: "Ekadashi", month: nil, tithi: 10, moment: .sunrise),
        Rule(name: "Ekadashi", month: nil, tithi: 25, moment: .sunrise),
        Rule(name: "Pradosh Vrat", month: nil, tithi: 12, moment: .dusk),
        Rule(name: "Pradosh Vrat", month: nil, tithi: 27, moment: .dusk),
        Rule(name: "Sankashti Chaturthi", month: nil, tithi: 18, moment: .moonrise),
        Rule(name: "Purnima", month: nil, tithi: 14, moment: .sunrise),
        Rule(name: "Amavasya", month: nil, tithi: 29, moment: .sunrise),
    ]

    static func on(_ sun: SunTimes, lunar: LunarDate, _ eph: Ephemeris) throws -> [String] {
        // Near the polar circle a neighbouring day may have no sunrise.
        guard let before = try? sun.neighbour(-1, eph), let after = try? sun.neighbour(1, eph) else { return [] }
        var out: [String] = []

        for rule in rules {
            // Cheap rejection: the tithi has to be within two days of sunrise's.
            let gap = wrap(Double(rule.tithi - lunar.tithi) + 15, 30) - 15
            guard abs(gap) <= 2 else { continue }
            let now = rule.moment.date(sun, eph)
            let previous = rule.moment.date(before, eph)
            let next = rule.moment.date(after, eph)
            let running = try eph.span(.tithi, at: now)
            let runsNow = running.index == rule.tithi
            let ranBefore = runsNow && running.start <= previous
            let runsNext = runsNow && running.end > next
            // A tithi can miss the moment on both days. It then belongs to the day
            // whose sunrise it covers, or failing that the day that contains it.
            var missed: Span?
            if !runsNow {
                let dawn = try eph.span(.tithi, at: sun.rise)
                let second = try eph.span(.tithi, at: dawn.end + 1)
                if dawn.index == rule.tithi, dawn.start > previous, dawn.end <= now {
                    missed = dawn
                } else if second.index == rule.tithi, second.end <= sun.nextRise, second.start > now || second.end <= now {
                    missed = second
                }
            }

            let observed = missed != nil || (runsNow && (rule.later ? !runsNext : !ranBefore))
            guard observed else { continue }
            if let month = rule.month {
                // Read the month from inside the tithi itself, since near a new
                // moon sunrise may still belong to the previous month.
                let span = missed ?? running
                let middle = span.start + span.end.timeIntervalSince(span.start) / 2
                let own = try Panchang.lunarDate(at: middle, tithi: span, sun.place, eph)
                guard own.amantaMonth == month, !own.isAdhika else { continue }
            }
            out.append(rule.name)
        }

        // Holi is the morning after Holika Dahan.
        if try isHolika(sun, eph) { out.append("Holika Dahan") }
        if try isHolika(before, eph) { out.append("Holi") }

        // Solar: the Sun enters Makara between the last sunset and this one.
        let sankranti = try eph.span(.sunSign, at: sun.set)
        if sankranti.index == 9, sankranti.start > before.set { out.append("Makar Sankranti · Pongal") }
        return out
    }

    /// Holika is lit at dusk on Phalguna Purnima, but not in Bhadra (the first
    /// half of that tithi). When Bhadra outlasts midnight and Purnima still holds
    /// into the last quarter of the next day, the fire moves to that next dusk.
    static func isHolika(_ sun: SunTimes, _ eph: Ephemeris) throws -> Bool {
        let near = try eph.span(.tithi, at: sun.rise)
        guard (12...15).contains(near.index),
              let before = try? sun.neighbour(-1, eph), let after = try? sun.neighbour(1, eph) else { return false }
        func movesOn(_ day: SunTimes, _ next: SunTimes, _ purnima: Span) throws -> Bool {
            let bhadraEnd = try eph.crossing(.karana, 29, near: purnima.start + purnima.end.timeIntervalSince(purnima.start) / 2)
            return bhadraEnd > Moment.midnight.date(day, eph)
                && purnima.end > next.rise + 0.75 * next.set.timeIntervalSince(next.rise)
        }
        let dusk = Moment.dusk.date(sun, eph), duskBefore = Moment.dusk.date(before, eph)
        let now = try eph.span(.tithi, at: dusk), earlier = try eph.span(.tithi, at: duskBefore)
        let purnima: Span, lit: Bool
        if earlier.index == 14 {
            (purnima, lit) = (earlier, try movesOn(before, sun, earlier))
        } else if now.index == 14 {
            (purnima, lit) = (now, try !movesOn(sun, after, now))
        } else if near.index == 14 {
            (purnima, lit) = (near, true)
        } else {
            return false
        }
        guard lit else { return false }
        let month = try Panchang.lunarDate(at: purnima.start + 3600, tithi: purnima, sun.place, eph)
        return month.amantaMonth == 11 && !month.isAdhika
    }
}
