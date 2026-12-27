//
//  Anatomy.swift
//  NaadiKit
//
//  The chart taken apart, piece by piece, in plain words. Each piece says what
//  it is, where it is in this chart and what that part of life is about, and
//  carries the rules and pages behind it. The sentences are put together by
//  fixed rules; the same chart always reads the same.
//

import Foundation

public struct Anatomy: Sendable {
    public struct Piece: Sendable, Identifiable {
        public enum Kind: Hashable, Sendable { case chart, apart, planet(Graha), glances, strength, signs, stars }
        public let kind: Kind
        public let title: String
        public let text: [String]
        /// What it is taken to mean for the person. One or two sentences.
        public let life: String
        /// Why it says so: the rule or the page, each with its source.
        public let reasons: [Passage]
        public var id: Kind { kind }
        public var words: Int { ([title, life] + text).joined(separator: " ").split(separator: " ").count }
    }

    /// One planet looking at another, and how many houses across.
    public struct Look: Hashable, Sendable { public let from: Graha, to: Graha, across: Int }

    public let pieces: [Piece]
    /// Only the looks that land on another planet.
    public let looks: [Look]
    /// The average of the five measures, 0 to 1. The nodes have none.
    public let strength: [Graha: Double]

    static let sky = "Swiss Ephemeris, Lahiri ayanamsa", common = "Common practice, not from a book"

    public init(_ analysis: ChartAnalysis, _ depth: Depth, now date: Date) {
        let chart = analysis.chart, at = analysis.placements, library = Library.shared

        looks = at.flatMap { a in ChartAnalysis.glances(a.graha).flatMap { across in
            at.filter { $0.graha != a.graha && $0.sign == (a.sign + across - 1) % 12 }.map { Look(from: a.graha, to: $0.graha, across: across) }
        } }
        let looks = self.looks
        strength = depth.measures.mapValues { list in list.map(\.value).reduce(0, +) / Double(max(list.count, 1)) }
        let strength = self.strength

        var pieces: [Piece] = []

        // The chart
        let details = chart.details
        var clock = Date.FormatStyle(date: .omitted, time: .shortened), day = Date.FormatStyle(date: .long, time: .omitted)
        clock.timeZone = details.place.timeZone; day.timeZone = details.place.timeZone
        let birth = details.instant(), when = details.timeKnown ? "At \(birth.formatted(clock)) on \(birth.formatted(day))" : "On \(birth.formatted(day))"
        pieces.append(Piece(kind: .chart, title: "This is your chart.", text: [
            "\(when), the sky over \(details.place.name) stood like this. The twelve spaces are twelve equal slices of the path the Sun takes through the year. The letters are the Sun, the Moon, five planets and two crossing points, each in the slice it was in.",
            "The places are astronomy. What they mean is tradition: old books, read closely, with no proof that they predict a life."],
            life: "Use it as a way to think about yourself, not as a verdict.",
            reasons: [Self.rule("Every position is worked out for your minute and place from the data astronomers use.", Self.sky),
                      Self.rule("The slices are counted from fixed stars, as Indian almanacs do, so your signs can differ from a Western chart.", "India's Calendar Reform Committee, 1955")]))

        // Apart
        pieces.append(Piece(kind: .apart, title: "Four things, read together.", text: [
            "A chart is several things laid over each other: nine planets, twelve signs, twenty-seven stars, twelve parts of life, and a count of years.",
            "They all line up. Every planet stands in one sign, beside one star, in the part of life it speaks for."],
            life: "That's all a reading is: which planet, in what mood, in which part of your life, and when.",
            reasons: [Self.rule("Planet, sign, house and period are read together. No single one settles anything.", Library.bphs)]))

        // The planets
        for p in at { pieces.append(Self.planet(p, analysis, looks)) }

        // Looks
        let watched = Graha.allCases.map { g in (g, looks.filter { $0.to == g }) }.max { $0.1.count < $1.1.count }!
        let kind = ChartAnalysis.glances(.jupiter).map { (analysis[.jupiter].house + $0 - 2) % 12 }
        pieces.append(Piece(kind: .glances, title: looks.isEmpty ? "Nobody is looking at anybody." : "Who is looking at whom.", text: [
            "A planet acts where it stands, and also where it looks. Each one looks straight across the chart. Mars, Jupiter and Saturn look two more ways each. A look can land on another planet.",
            looks.isEmpty ? "In yours none do, so each planet mostly minds its own business." :
                "Yours has \(looks.count) \(looks.count == 1 ? "look" : "looks") like that. \(Self.the(watched.0, true)) gets the most attention, from \(Self.list(watched.1.map(\.from)))."],
            life: "Jupiter's look is taken as help. Yours falls on \(kind.map { $0 == 0 ? "yourself" : HouseName.all[$0].short.lowercased() }.formatted(.list(type: .and))), so those are places to expect a hand.",
            reasons: [Self.rule("All planets look at the seventh sign from their own. Mars adds the fourth and eighth, Jupiter the fifth and ninth, Saturn the third and tenth.", Library.bphs),
                      Self.rule("Rahu and Ketu are given no looks here, because the books disagree about theirs.", Self.common, false)]
                + looks.map { Self.rule("\($0.from.english) sees \(Self.the($0.to)), \($0.across) signs along counting its own as one.", "This chart") }))

        // Strength
        let ranked = strength.sorted { ($0.value, $1.key.rawValue) > ($1.value, $0.key.rawValue) }, top = ranked.first!.key
        // Two that read the same in the picture are both the quietest.
        let quiet = ranked.filter { Int(($0.value * 100).rounded()) == Int((ranked.last!.value * 100).rounded()) && $0.key != top }.map(\.key)
        pieces.append(Piece(kind: .strength, title: "\(Self.the(top, true)) is loudest.", text: [
            "Taller means louder. The old measures ask five things: how near it is to its highest point, which side of the sky it's on, how it does in sixteen finer charts, how many others back it, and how bright it is.",
            "Loud doesn't mean good, and quiet doesn't mean bad."],
            life: "Lean on your \(Self.gift[top.rawValue]). Give your \(quiet.map { Self.gift[$0.rawValue] }.formatted(.list(type: .and))) more time, because \(Self.list(quiet)) \(quiet.count == 1 ? "has the quietest voice" : "have the quietest voices") here.",
            reasons: [Self.rule("Height, direction and brightness follow the book's own arithmetic, out of 60.", Library.bphs),
                      Self.rule("Support counts the points other planets give each one, out of 8.", "\(Library.jataka) 9"),
                      Self.rule("Averaging the five into one height is our own shortcut, so it fits in a picture.", Self.common, false)]))

        // Signs
        if let rising = chart.lagnaSign, let ascendant = chart.ascendant {
            let row = library.sign(rising), degree = Int(ascendant) % 30, sign = Names.signsEnglish[rising]
            pieces.append(Piece(kind: .signs, title: "\(sign) was rising.", text: [
                "The Sun's yearly path is cut into twelve signs. As the Earth turns, the signs climb over the eastern horizon one after another, a new one about every two hours.",
                "At your birth the horizon was at \(degree) degrees of \(sign). That sets everything else: the rising sign becomes your first part of life, and the other eleven follow from it."],
                life: "This is the side of you people meet first. \(sign) is read as \(Self.element[rising % 4]), and as a sign that \(Self.mode[rising % 3]).",
                reasons: [Self.rule("The rising point is worked out from your birth minute and place. Four minutes move it by about one degree.", Self.sky)]
                    + [library.risingText(rising)].compactMap { $0 }
                    + [Self.rule("\(sign) is \(Self.article(row["element"] ?? "")) sign and \(Self.article((row["mode"] ?? "").lowercased())) one. The everyday words for those are the usual ones.", Self.common, false)]))
        } else {
            let sign = Names.signsEnglish[chart.moonSign]
            pieces.append(Piece(kind: .signs, title: "The rising sign is missing.", text: [
                "The Sun's yearly path is cut into twelve signs. As the Earth turns, a new sign climbs over the eastern horizon about every two hours. Without your birth time nobody can say which one it was.",
                "So this chart counts from the Moon instead, which was in \(sign). Astrologers do this too. It's a softer reading, and it gets sharper the day you find the time."],
                life: "\(sign) is read as \(Self.element[chart.moonSign % 4]), and as a sign that \(Self.mode[chart.moonSign % 3]).",
                reasons: [Self.rule("Without a birth time, houses are counted from the Moon's sign.", Library.phala)] + [library.moonText(chart.moonSign)].compactMap { $0 }))
        }

        // Stars
        let star = Names.nakshatras[chart.nakshatra], ruler = Names.dashaOrder[chart.nakshatra % 9], symbol = library.star(chart.nakshatra)["symbol"] ?? ""
        pieces.append(Piece(kind: .stars, title: "The Moon was beside \(star).", text: [
            "The sky is cut a second way: twenty-seven stars. The Moon passes one in about a day, so this is a finer mark than any sign. Yours was \(star), number \(chart.nakshatra + 1), in its \(["first", "second", "third", "fourth"][chart.pada - 1]) quarter.\(symbol.isEmpty || symbol.contains("omb") ? "" : " Its picture is \(symbol.hasPrefix("Front legs") ? "the " + symbol.lowercased() : Self.article(symbol.lowercased())).")",
            "The star has a second job. Its ruler, \(Self.the(ruler)), was handed the clock when you were born."],
            life: "This is the star an Indian family would ask for first. Each day's reading in the notch is counted from it.",
            reasons: [library.starText(chart.nakshatra), Self.rule("Nine rulers take the 27 stars in turn, three each.", Library.bphs),
                      chart.isMoonCertain ? nil : Self.rule("Without a birth time the Moon could have been beside another star that day. This is the likeliest.", Self.sky)].compactMap { $0 }))

        self.pieces = pieces
    }

    private static func rule(_ text: String, _ source: String, _ checked: Bool = true) -> Passage { Passage(text: text, source: source, isChecked: checked) }

    // MARK: One planet

    private static func planet(_ p: Placement, _ analysis: ChartAnalysis, _ looks: [Look]) -> Piece {
        let g = p.graha, sign = Names.signsEnglish[p.sign], house = HouseName.all[p.house - 1], isNode = g == .rahu || g == .ketu
        let company = analysis.placements.filter { $0.house == p.house && $0.graha != g }.map(\.graha), watchers = looks.filter { $0.to == g }.map(\.from)

        var second = "Yours is in \(sign), in the part about \(part(p.house))."
        if !isNode { second += " " + mood(p.dignity, lord: Names.signLords[p.sign]) }
        // The most telling one or two of the rest.
        var extras: [String] = []
        if p.isCombust { extras.append("It was too near the Sun to be seen that day, which takes some of its strength.") }
        if p.isRetrograde, !isNode { extras.append("It was also moving backward, as seen from Earth, so its lessons tend to come round twice.") }
        if !company.isEmpty { extras.append("It shares the space with \(list(company)), and they colour each other.") }
        if watchers.contains(.jupiter) { extras.append("Jupiter looks at it, which is taken as help.") }
        else if watchers.contains(.saturn) { extras.append("Saturn looks at it, which slows it down and makes it last.") }
        if p.isVargottama { extras.append("It keeps the same sign in the finer ninth chart, a quiet strength.") }
        second += extras.prefix(2).map { " " + $0 }.joined()

        var reasons = [rule("It stands for: \(Library.stands(for: g).lowercased()).", "\(Library.phala) 2", true)]
        if let text = Library.shared.planet(g, in: p.house) { reasons.append(text) }
        if isNode { reasons.append(rule("Reading \(g.english) as \(g == .rahu ? "hunger" : "letting go") is the modern habit. The old lists are shorter.", common, false)) }
        else { reasons.append(rule("\(p.dignity.label): \(sign) belongs to \(the(Names.signLords[p.sign])).", Library.bphs, true)) }
        if p.isCombust { reasons.append(rule("Within a set distance of the Sun, a planet is lost in its light.", "Surya Siddhanta", true)) }
        if p.isRetrograde, !isNode { reasons.append(rule("Backward motion as a second pass is how many readers take it now.", common, false)) }
        reasons.append(rule("\(Int(p.degrees))° \(String(format: "%02d", Int(p.degrees * 60) % 60))′ of \(sign), beside \(Names.nakshatras[p.nakshatra]).", sky, true))

        return Piece(kind: .planet(g), title: "\(the(g, true)), in \(p.house == 1 ? "how you come across" : house.title.lowercased()).", text: [what[g.rawValue], second],
                     life: "\(look[g.rawValue]) \(area[p.house - 1]). \(advice(p, isNode))", reasons: reasons)
    }

    static let what = [
        "The Sun is your sense of self: confidence, the wish to lead, your father and people in charge.",
        "The Moon is your inner weather: moods, comfort, your mother and whatever makes you feel safe.",
        "Mars is your push: energy, nerve, brothers and sisters, and what you do when something's in the way.",
        "Mercury is how you think and talk: learning, jokes, trade and friends.",
        "Jupiter is where things grow: knowledge, teachers, children, faith and good advice.",
        "Venus is what you enjoy: love, comfort, music, beauty and good company.",
        "Saturn is the slow teacher: hard work, patience, duty and whatever takes years to build.",
        "Rahu isn't a body. It's the point where the Moon's path crosses the Sun's going up, and where eclipses happen. It's read as hunger: what you chase and never feel you have enough of.",
        "Ketu is the other crossing, always straight across from Rahu. It's read as letting go: what you already know, and can hold loosely.",
    ]
    static let gift = ["confidence", "feelings", "energy", "thinking", "good judgement", "sense of pleasure", "patience", "ambition", "ability to let go"]
    static let look = ["Your confidence shows up", "You feel things most", "You push hardest", "Your mind is busiest", "Things grow for you", "You find pleasure", "You learn slowly but for good", "You're hungriest", "You can let go most easily"]
    static let area = ["in how you carry yourself", "around money, family and the way you speak", "in brave acts, effort, and with brothers and sisters", "at home, and around your mother", "in ideas, learning and children", "in daily work, and when there's trouble to sort out",
                       "in marriage and partnerships", "in sudden turns and hidden things", "around teachers, belief and long journeys", "in your work and how you're seen", "among friends, and in what you earn", "in rest, far places and time alone"]
    static let element = ["warm and quick to act", "practical and hands-on", "curious and talkative", "led by feeling"]
    static let mode = ["likes to start things", "likes to hold steady", "likes to keep its options open"]

    private static func mood(_ dignity: Dignity, lord: Graha) -> String {
        switch dignity {
        case .exalted: return "This is the best sign it can be in, like a guest of honour."
        case .moolatrikona, .own: return "It owns this sign, so it's at home and does as it likes."
        case .friend: return "The sign belongs to \(the(lord)), a friend, so it's a welcome guest."
        case .neutral: return "The sign belongs to \(the(lord)), who is neither friend nor rival, so it gets on quietly."
        case .enemy: return "The sign belongs to \(the(lord)), a rival, so it has to work harder here."
        case .debilitated: return "This is its weakest sign, like a first day in a strange town."
        }
    }

    private static func advice(_ p: Placement, _ isNode: Bool) -> String {
        if isNode { return p.graha == .rahu ? "Want it, but know when it's enough." : "Trust what comes without trying." }
        switch p.dignity {
        case .exalted, .moolatrikona, .own: return "It comes easily, so use it."
        case .friend: return "It mostly helps, with little pushing."
        case .neutral: return "It gives back about what you put in."
        // One way of being made to work for it, for each of the seven.
        case .enemy: return ["Pride gets in the way here, so let the work speak.", "Moods swing here, so give them time.", "It takes a few tries here, so pace yourself.", "Slips are easy here, so check things twice.",
                             "Help comes late here, so don't wait for it.", "Ease has to be made here, not found.", "It goes slower than you'd like, and then it holds."][p.graha.rawValue]
        case .debilitated: return "The books treat this as something you learn, not something you're given."
        }
    }

    static func part(_ house: Int) -> String { house == 1 ? "yourself" : HouseName.all[house - 1].title.lowercased() }
    /// "the Sun", "the Moon", then plain names.
    static func the(_ graha: Graha, _ opens: Bool = false) -> String { graha.rawValue < 2 ? (opens ? "The " : "the ") + graha.english : graha.english }
    static func list(_ grahas: [Graha]) -> String { grahas.map { the($0) }.formatted(.list(type: .and)) }
    static func article(_ word: String) -> String { ("aeiou".contains(word.prefix(1).lowercased()) ? "an " : "a ") + word }
}
