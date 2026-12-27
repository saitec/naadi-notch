//
//  Awards.swift
//  NaadiKit
//
//  Medals for the life a chart describes: the chapters you have come through,
//  the one you are in, what you were born with, and what the sky is doing now.
//  Each is earned by a date or by a rule, never by using the app, and each says
//  which. What a chart doesn't have is left out rather than shown as missing.
//

import Foundation

public struct Award: Sendable, Identifiable {
    public enum Family: Int, CaseIterable, Sendable {
        case now, chapters, gifts, milestones
        public var title: String { ["Happening now", "Chapters of your life", "What you were born with", "Milestones"][rawValue] }
        public var line: String {
            ["What you are in the middle of, and what is close.", "Long stretches, one after another. Each belongs to a planet.", "Written in your chart from the first minute.", "Real days and real Moons, counted from your birthday."][rawValue]
        }
    }
    public enum State: Sendable, Hashable {
        case earned(Date)
        case now(TimeWindow)
        case ahead(Date)
    }
    /// What is struck on the face of the medal.
    public enum Mark: Sendable, Hashable { case graha(Graha), number(Int), sign(Int) }

    public let id: String
    public let family: Family
    public let title: String
    /// What it is and how it was earned, in a sentence or two.
    public let line: String
    public let mark: Mark
    /// The planet it belongs to, which gives it its colours.
    public let graha: Graha
    /// The other planet in it, when there are two. It lends the medal its shape.
    public let partner: Graha?
    public let state: State
    /// How many times over. Saturn comes back.
    public let times: Int
    public let reasons: [Passage]

    public var isEarned: Bool { if case .ahead = state { return false }; return true }
    /// How far through, for one that is running.
    public func progress(at date: Date) -> Double? {
        guard case .now(let window) = state else { return nil }
        return min(max(date.timeIntervalSince(window.start) / max(window.end.timeIntervalSince(window.start), 1), 0), 1)
    }
}

extension Award {
    static let counted = "Counted from your birth date", sky = "Swiss Ephemeris positions"
    private static let year = 365.25 * 86400

    /// Plain names for the old combinations. Only helpful ones are ever given as medals.
    static let gifts: [String: String] = [
        "ruchaka": "The brave one", "bhadra": "The sharp one", "hamsa": "The wise one", "malavya": "The charmer", "sasa": "The steady one",
        "gajakesari": "Elephant and lion", "sunapha": "Self-made", "anapha": "Good company", "durudhura": "Held on both sides", "kemadruma_bhanga": "Never quite alone",
        "adhi": "Three kind friends", "lagnadhi": "Kind neighbours", "amala": "Clean hands", "vesi": "Light ahead", "vasi": "Light behind", "ubhayachari": "Well escorted",
        "subhakartari": "Well guarded", "lakshmi": "Good fortune", "saraswati": "The gifted one", "neecha_bhanga": "The comeback", "raja_kendra_trikona": "The crown",
        "dharma_karmadhipati": "Work with meaning", "dhana": "The full purse", "harsha": "Up from rivals", "sarala": "Unshaken", "vimala": "Travels light",
        "maha_parivartana": "The fair trade", "budha_aditya": "Bright mind", "chandra_mangala": "Fire and water",
    ]
    static let years: [Graha: (title: String, about: String)] = [
        .sun: ("The bright years", "standing up and being seen"), .moon: ("The tender years", "home, feeling and peace of mind"), .mars: ("The bold years", "daring, land and hard effort"),
        .mercury: ("The quick years", "learning, talk and trade"), .jupiter: ("The wise years", "teachers, faith and growth"), .venus: ("The sweet years", "love, comfort and music"),
        .saturn: ("The steady years", "patience, duty and slow reward"), .rahu: ("The hungry years", "wanting more, and far places"), .ketu: ("The quiet years", "turning inward and letting go"),
    ]

    /// Every medal this chart can show, the running ones first. Works through a whole life of sky, so call it off the main thread.
    public static func found(_ analysis: ChartAnalysis, _ depth: Depth, today: Place, now: Date, ayanamsa: Ayanamsa = .lahiri) throws -> [Award] {
        let chart = analysis.chart, birth = chart.details.instant(), library = Library.shared, eph = Ephemeris(ayanamsa: ayanamsa), moon = chart.moonSign
        let bphs = Library.bphs
        var out: [Award] = []
        func add(_ id: String, _ family: Family, _ title: String, _ line: String, _ mark: Mark, _ graha: Graha, _ state: State, times: Int = 1, with partner: Graha? = nil, _ reasons: [Passage?]) {
            // Something running now belongs at the front, whichever family it came from.
            var home = family
            if case .now = state { home = .now }
            out.append(Award(id: id, family: home, title: title, line: line, mark: mark, graha: graha, partner: partner, state: state, times: times, reasons: reasons.compactMap { $0 }))
        }
        func y(_ date: Date) -> String { "\(chart.details.place.calendar.component(.year, from: date))" }
        func why(_ text: String, _ source: String) -> Passage { Passage(text: text, source: source) }
        /// One state for a run of visits: in it, been through it, or still to come.
        func standing(_ windows: [TimeWindow]) -> (State, Int)? {
            let past = windows.filter { $0.end <= now }
            if let one = windows.first(where: { $0.contains(now) }) { return (.now(one), past.count + 1) }
            if let last = past.last { return (.earned(last.end), past.count) }
            return windows.first.map { (.ahead($0.start), 1) }
        }
        /// Stays in one place, with Saturn's or Jupiter's steps back over the border counted as one visit.
        func joined(_ stays: [Stay], _ wanted: (Stay) -> Bool, gap: Double = 1.5) -> [TimeWindow] {
            stays.filter(wanted).reduce(into: [TimeWindow]()) { list, stay in
                if let last = list.last, stay.window.start.timeIntervalSince(last.end) < gap * year { list[list.count - 1] = TimeWindow(start: last.start, end: stay.window.end) } else { list.append(stay.window) }
            }
        }
        let last = birth + 90 * year

        // MARK: Chapters. They hang on the Moon's exact place, so not without knowing it.
        if chart.isMoonCertain {
            for period in analysis.periods where period.window.start < last {
                let g = period.lord, name = years[g]!, w = period.window
                let state: State = w.contains(now) ? .now(w) : w.end <= now ? .earned(w.end) : .ahead(w.start)
                let line: String
                switch state {
                case .now: line = "You are in your \(g.english) years, \(y(w.start)) to \(y(w.end)). They are taken to be about \(name.about)."
                case .earned: line = "Your \(g.english) years ran from \(y(w.start)) to \(y(w.end)). They are taken to be about \(name.about). You came through."
                case .ahead: line = "Your \(g.english) years open in \(y(w.start)). They are taken to be about \(name.about)."
                }
                add("years-\(g.key)", .chapters, name.title, line, .graha(g), g, state, [
                    why("Life is shared out among nine planets, starting from the star your Moon was in.", bphs), library.period(g)?.strong])
            }
            if let (state, times) = standing(depth.saturn.filter { $0.kind == .sadeSati && $0.window.start < last }.map(\.window)) {
                let line: String
                switch state {
                case .now(let w): line = "Saturn is keeping close to your birth Moon until \(y(w.end)). It is known as a testing time, and it does end."
                case .earned(let end): line = times == 1 ? "Saturn spent about seven years beside your birth Moon, until \(y(end)). You came through." : "Saturn has spent about seven years beside your birth Moon, \(times) times over. You came through them all."
                case .ahead(let start): line = "Saturn comes close to your birth Moon in \(y(start)) and stays about seven years. Slow, and worth being ready for."
                }
                add("saturn-long", .chapters, "Saturn survivor", line, .graha(.saturn), .saturn, state, times: times, [
                    why("Saturn in the signs before, on and after your Moon.", "Phaladeepika 26.22 to 26.23"), why("Often called Sade Sati, seven and a half.", "Common practice today, not from a page we opened")])
            }
            if let (state, times) = standing(depth.saturn.filter { $0.kind == .eighth && $0.window.start < last }.map(\.window)) {
                let line: String
                switch state {
                case .now(let w): line = "Saturn is in the eighth sign from your Moon until \(y(w.end)). A stretch for going gently."
                case .earned(let end): line = "Saturn crossed the eighth sign from your Moon, a stretch for going gently. The last one ended in \(y(end))."
                case .ahead(let start): line = "In \(y(start)) Saturn crosses the eighth sign from your Moon. A stretch for going gently."
                }
                add("saturn-eighth", .chapters, "Through the deep end", line, .graha(.saturn), .rahu, state, times: times, [why("Saturn's passage is called good only in houses 3, 6 and 11 from the Moon.", "Phaladeepika 26.2-8")])
            }
        }

        // MARK: Planets coming home
        let saturn = try Depth.stays(.saturn, from: birth, to: last, step: 8, moon, eph)
        let jupiter = try Depth.stays(.jupiter, from: birth, to: last, step: 6, moon, eph)
        let rahu = try Depth.stays(.rahu, from: birth, to: last, step: 10, moon, eph)
        for (g, stays, wait, title, span) in [(Graha.saturn, saturn, 20.0, "Saturn comes home", "about 29 years"), (.jupiter, jupiter, 6, "Jupiter comes home", "about 12 years"), (.rahu, rahu, 10, "Full circle", "about 18 years")] {
            let home = analysis[g].sign, windows = joined(stays) { $0.sign == home && $0.window.start.timeIntervalSince(birth) > wait * year }
            guard let (state, times) = standing(windows) else { continue }
            let who = g == .rahu ? "Rahu and Ketu take" : "\(g.english) takes", sign = Names.signsEnglish[home]
            let line: String
            switch state {
            case .now(let w): line = "\(who) \(span) to go round the sky. \(g.english) is back in \(sign), where it was when you were born, until \(y(w.end))."
            case .earned(let end): line = "\(who) \(span) to go round the sky. You have seen \(g.english) come back to \(sign) \(times == 1 ? "once" : times == 2 ? "twice" : "\(times) times"), last in \(y(end))."
            case .ahead(let start): line = "\(who) \(span) to go round the sky. \(g.english) is back in \(sign), where it was when you were born, in \(y(start))."
            }
            add("home-\(g.key)", .milestones, title, line, .graha(g), g, state, times: times, [why("\(g.english) was in \(sign) at your birth.", sky)])
        }

        // MARK: Real counts
        let days = now.timeIntervalSince(birth) / 86400, month = 29.530588
        func milestone(_ id: String, _ steps: [Int], _ title: (String) -> String, _ line: (String, Bool) -> String, _ graha: Graha, _ date: (Int) -> Date) {
            let reached = steps.last { date($0) <= now }, next = steps.first { date($0) > now }
            for (n, done) in [(reached, true), (next, false)] {
                guard let n else { continue }
                let text = n.formatted(.number.locale(Locale(identifier: "en_US")))
                if done || date(n) < last { add("\(id)-\(n)", .milestones, title(text), line(text, done), .number(n), graha, done ? .earned(date(n)) : .ahead(date(n)), [why("One full Moon every 29.53 days, one sunrise a day.", counted)]) }
            }
        }
        // The first full Moon comes as long after birth as the Moon still had to grow.
        let phase = (chart.longitudes[.moon]! - chart.longitudes[.sun]! + 360).truncatingRemainder(dividingBy: 360), wait = (180 - phase + 360).truncatingRemainder(dividingBy: 360) / 360 * month
        milestone("moons", [10, 50, 100, 250, 500, 750, 1000], { "\($0) full Moons" }, { $1 ? "You have been here for \($0) full Moons, and the next one is never more than a month away." : "Your next round number: \($0) full Moons." }, .moon) { birth + (wait + Double($0 - 1) * month) * 86400 }
        milestone("sunrises", [100, 1000, 5000, 10_000, 15_000, 20_000, 25_000, 30_000], { "\($0) sunrises" }, { $1 ? "\($0) mornings, one after another. Every reading in this app starts at one." : "Your next round number: \($0) sunrises." }, .sun) { birth + Double($0) * 86400 }
        if days > 0 {
            add("year", .now, "Year \(depth.year.age + 1)", "The Sun came back to its birth place and opened a new year of yours. It runs until \(depth.year.window.end.formatted(.dateTime.day().month(.wide).locale(Locale(identifier: "en_US")))).", .number(depth.year.age + 1), .sun, .now(depth.year.window), [
                why("The Sun's exact return to where it stood at birth.", sky)])
        }

        // MARK: Gifts
        if chart.possibleNakshatras.count == 1 {
            let star = Tradition.english.star(chart.nakshatra)
            add("star", .gifts, "Born under \(star)", "The Moon was in \(star) when you were born, one of 27 stars on its road.", .graha(.moon), .moon, .earned(birth), [library.starText(chart.nakshatra), why("Worked out from where the Moon stood at your birth.", sky)])
        }
        let from = analysis.countsFromMoon ? " Counted from your Moon, as your birth time isn't known." : ""
        for house in analysis.houses.filter({ $0.level == .strong }).sorted(by: { $0.fill > $1.fill }).prefix(4) {
            let name = HouseName.all[house.number - 1]
            add("strong-\(house.number)", .gifts, house.number == 1 ? "Strong in yourself" : "Strong in \(name.short.lowercased())", "\(name.title) is one of the best-supported parts of your chart. \(name.covers)\(from)", .sign(house.sign), house.lord, .earned(birth),
                house.reasons.filter { $0.points > 0 }.prefix(3).map { why($0.text, "House rules from \(bphs)") })
        }
        for p in analysis.placements.filter({ $0.dignity.weight >= 2 }).sorted(by: { $0.dignity.weight > $1.dignity.weight }).prefix(3) {
            let top = p.dignity == .exalted, sign = Names.signsEnglish[p.sign]
            add("dignity-\(p.graha.key)", .gifts, top ? "\(p.graha.english) at its peak" : "\(p.graha.english) at home", top ? "\(p.graha.english) was in \(sign), the sign it is happiest in." : "\(p.graha.english) was in \(sign), a sign it rules. It is said to act freely there.", .graha(p.graha), p.graha, .earned(birth), [
                why("\(p.dignity.label): \(p.graha.english) in \(sign).", bphs), p.graha.rawValue < 7 ? why("\(p.graha.english) stands for \(Library.stands(for: p.graha).lowercased()).", "Phaladeepika, chapter 2") : nil])
        }
        var seen = Set<String>()
        for one in analysis.combinations where one.isHelpful && seen.insert(one.key).inserted {
            guard let title = gifts[one.key], let found = library.combination(one.key) else { continue }
            add("gift-\(one.key)", .gifts, title, "\(one.rule). The old books call it \(found.name).", .graha(one.grahas[0]), one.grahas[0], .earned(birth), with: one.grahas.dropFirst().first, [found.passage])
        }
        let same = analysis.placements.prefix(7).filter(\.isVargottama).map(\.graha)
        if let first = same.first {
            let names = same.map(\.english).formatted(.list(type: .and).locale(Locale(identifier: "en_US")))
            add("same", .gifts, "Same inside and out", "\(names) \(same.count == 1 ? "sits" : "sit") in the same sign in your chart and in its ninth division. That is said to make a planet steady.", .graha(first), first, .earned(birth), [why("Called Vargottama, the best division.", bphs)])
        }
        if depth.elements.allSatisfy({ !$0.isEmpty }) {
            add("elements", .gifts, "All four elements", "Your nine planets reach fire, earth, air and water. Nothing is left out.", .number(4), .mercury, .earned(birth), [
                why(zip(["Fire", "Earth", "Air", "Water"], depth.elements).map { "\($0) \($1.count)" }.joined(separator: ", ") + ".", sky)])
        }

        // MARK: The sky now, from the birth Moon
        if chart.isMoonCertain {
            for (g, stays, title) in [(Graha.jupiter, jupiter, "Jupiter is with you"), (.saturn, saturn, "Saturn is on your side")] {
                // Some good houses touch, so a run can be longer than one sign.
                let windows = joined(stays, { Library.passesWell(g, $0.house) }, gap: 0.02)
                let one = windows.first { $0.contains(now) }, next = windows.first { $0.start > now }
                guard let w = one ?? next else { continue }
                add("with-\(g.key)", .now, title, one != nil ? "\(g.english) is passing a good place from your birth Moon until \(w.end.formatted(.dateTime.month(.wide).year().locale(Locale(identifier: "en_US"))))." : "\(g.english) next reaches a good place from your birth Moon in \(y(w.start)).",
                    .graha(g), g, one != nil ? .now(w) : .ahead(w.start), [why("\(g.english) is called good in houses \(g == .jupiter ? "2, 5, 7, 9 and 11" : "3, 6 and 11") from the Moon.", "Phaladeepika 26.2-8")])
            }
            if let w = try eph.spans(.nakshatra, from: now - 86400, to: now + 29 * 86400).first(where: { $0.index == chart.nakshatra && $0.end > now }) {
                let star = Tradition.english.star(chart.nakshatra), window = TimeWindow(start: w.start, end: w.end), here = window.contains(now)
                var style = Date.FormatStyle.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "en_US"))
                style.timeZone = today.timeZone
                add("moon-home", .now, "The Moon comes home", here ? "The Moon is back in \(star), your birth star. It happens about once a month." : "The Moon is next back in \(star), your birth star, on \(w.start.formatted(style)).", .graha(.moon), .moon, here ? .now(window) : .ahead(w.start), [why("The Moon goes round the 27 stars in about 27 days.", sky)])
            }
        }
        // The best day of the month so far.
        let calendar = today.calendar
        if let month = calendar.dateInterval(of: .month, for: now) {
            var best: DayReading?
            var day = month.start + 12 * 3600
            while day <= max(now, month.start + 12 * 3600), day < month.end {
                try Task.checkCancellation()
                if let one = try? Naadi.reading(at: day, place: today, birth: chart.details, ayanamsa: ayanamsa), one.score > best?.score ?? 59 { best = one }
                day = calendar.date(byAdding: .day, value: 1, to: day)!
            }
            if let best {
                var style = Date.FormatStyle.dateTime.weekday(.wide).day().locale(Locale(identifier: "en_US")), name = Date.FormatStyle.dateTime.month(.wide).locale(Locale(identifier: "en_US"))
                (style.timeZone, name.timeZone) = (today.timeZone, today.timeZone)
                add("best-day", .milestones, "Best of \(now.formatted(name))", "\(best.panchang.sunrise.formatted(style)) scored \(best.score), your strongest day this month so far.", .number(best.score), best.main.moonSign.isMultiple(of: 2) ? .venus : .mercury, .earned(best.panchang.sunrise), [why(best.reasons.first ?? "The day's score.", "The day's own reading in this app")])
            }
        }
        // Running first, then newest first; what is still to come, soonest first.
        func order(_ a: Award) -> (Int, Double) {
            switch a.state {
            case .now(let w): return (0, w.end.timeIntervalSince1970)
            case .earned(let d): return (1, -d.timeIntervalSince1970)
            case .ahead(let d): return (2, d.timeIntervalSince1970)
            }
        }
        return out.enumerated().sorted { a, b in
            let x = order(a.element), z = order(b.element)
            return (a.element.family.rawValue, x.0, x.1, a.offset) < (b.element.family.rawValue, z.0, z.1, b.offset)
        }.map(\.element)
    }
}
