//
//  Words.swift
//  NaadiUI
//
//  The right side of the window. Which page it is depends on the spot; every
//  line the books have to say lives on one of them.
//

import NaadiKit
import SwiftUI

struct Words: View {
    @ObservedObject var store: NaadiStore
    let app: HomeWindow.AppSide
    let read: LifeRead?
    let spot: Spot
    @Binding var cut: Int
    /// Tells the board which house the pointer's row is about.
    let point: (Int?) -> Void
    let go: (Spot) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch spot {
            case .you: YouWords(store: store, app: app, go: go)
            case .notch: NotchWords(store: store, options: app.notch, go: go)
            case .extras: ExtraWords(extras: app.extras, go: go)
            case .sources: SourceWords(go: go)
            default:
                if let reading = store.reading, let analysis = store.analysis { page(reading, analysis) } else { welcome }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 0) {
            Top(title: "Your sky starts with a birthday", line: store.errorText ?? "Add yours, and a new reading waits in the notch every morning. It stays on this Mac.")
            FirstStep(title: "Add your birthday", room: .birth).padding(.bottom, 32)
            RoomWay("play.fill", "Show me round", "What the app can do", .tour(.day))
            RoomWay("book.fill", "Why this exists", "Old sky, new astronomy", .science)
        }
    }

    @ViewBuilder private func page(_ reading: DayReading, _ analysis: ChartAnalysis) -> some View {
        switch spot {
        case .today: TodayWords(store: store, reading: reading, analysis: analysis, go: go)
        case .birthday: BirthdayWords(chart: reading.chart, ayanamsa: store.ayanamsa, go: go)
        case .part(let house): PartWords(analysis: analysis, read: read, house: analysis.houses[house], now: store.now, go: go)
        default:
            if let read {
                switch spot {
                case .planet(let graha): PlanetWords(analysis: analysis, read: read, at: analysis[graha], now: store.now, go: go)
                case .time: TimeWords(reading: reading, analysis: analysis, read: read, now: store.now, go: go)
                case .year: YearWords(read: read, now: store.now)
                case .sky: SkyWords(reading: reading, read: read, first: analysis.first, now: store.now)
                case .cuts: CutWords(analysis: analysis, read: read, now: store.now, cut: $cut, go: go)
                case .together: TogetherWords(analysis: analysis, read: read, now: store.now)
                case .patterns: PatternWords(analysis: analysis)
                case .numbers: NumberWords(analysis: analysis, depth: read.depth, go: go)
                default: LifeWords(analysis: analysis, read: read, now: store.now, point: point, go: go)
                }
            } else { ProgressView().frame(maxWidth: .infinity, minHeight: 240) }
        }
    }
}

// MARK: - Today

private struct TodayWords: View {
    @ObservedObject var store: NaadiStore
    let reading: DayReading
    let analysis: ChartAnalysis
    let go: (Spot) -> Void
    @Environment(\.tradition) private var words

    var body: some View {
        let p = reading.panchang, now = store.now, clock = Clock(p), moment = Moment(reading, at: now), skips = reading.skips(at: now)
        // While a bad hour runs, that is the news. The day's own line waits under it.
        let waits = moment.running?.kind.isGood == false
        Top(title: waits ? "Wait until \(clock.time(moment.until))" : reading.headline, line: "The board is today's sky.")
        HStack(spacing: 24) {
            DayDial(reading: reading, now: now, size: 168, line: 8) {
                VStack(spacing: 0) {
                    Text(TacticalPage.span(moment.until.timeIntervalSince(now))).type(.title, .bold).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                    Text("left").type(.body, .semibold).foregroundStyle(Ink.soft)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                // Red only while a bad hour is running.
                Text(waits ? moment.running!.kind.name : "\(moment.word) until \(clock.time(moment.until))").type(.heading, .bold).foregroundStyle(waits ? Ink.bad : Ink.words)
                Say(waits ? moment.advice : moment.said)
                if moment.running?.kind.isGood != true, let next = p.clearHours.first(where: { $0.kind.isOnDial && $0.kind.isGood && $0.window.start >= now }) { Say("Next good time, \(clock.time(next.window.start))") }
            }
        }
        .padding(.bottom, 16)
        Fold {
            VStack(alignment: .leading, spacing: 8) { Say(reading.meaning, .lead); ForEach(reading.reasons, id: \.self) { Say($0) } }
        } label: {
            RingGauge(value: Double(reading.score) / 100, colour: reading.zone, size: 32, line: 4) { EmptyView() }
            VStack(alignment: .leading, spacing: 4) {
                Text("\(reading.score) out of 100").type(.lead, .semibold).monospacedDigit()
                Text(reading.strength.label + (waits ? ". \(reading.headline)" : "")).type(.body).foregroundStyle(Ink.soft)
            }
        }
        if let house = reading.moonHouse(from: analysis.first) {
            Way(title: words.dateLine(p, at: now), line: "The Moon is in \(HouseName.all[house].title.lowercased()), the raised tile", act: { go(.part(house)) }) { SmallSphere(graha: .moon, elongation: p.elongation(at: now), size: 32) }
        }
        Block("Wear \(reading.colours.prefix(2).map { $0.name.lowercased() }.joined(separator: " or "))", "Today's numbers are \(reading.numbers.map(String.init).joined(separator: ", ")).") {
            HStack(spacing: 8) { ForEach(reading.colours.prefix(3), id: \.self) { colour in Circle().fill(Color(colour)).frame(width: 48, height: 48).help(colour.name).accessibilityLabel(colour.name) } }
            Way("number", "Your own numbers and stones", "From your birth date") { go(.numbers) }
        }
        if !skips.isEmpty {
            Block("Skip") {
                ForEach(skips, id: \.self) { one in
                    HStack(alignment: .top, spacing: 16) {
                        Image(systemName: one.icon).type(.lead, .semibold).frame(width: 32)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(one.title).type(.lead, .semibold)
                            Say(one.window.map { clock.range($0) + ". " + one.detail } ?? one.detail)
                        }
                    }
                    .help(one.why).accessibilityElement(children: .combine)
                }
            }
        }
        Block("Your next seven days", "Out of a hundred, from the sky ahead.") { WeekStage(store: store, today: reading) }
        Block("The almanac now") { Limbs(reading: reading, now: now, size: 72) }
    }
}

private struct NumberWords: View {
    let analysis: ChartAnalysis
    let depth: Depth
    let go: (Spot) -> Void

    var body: some View {
        let birth = analysis.chart.details, opened = birth.place.calendar.component(.year, from: depth.year.window.start), lord = Names.signLords[analysis.first]
        Top(title: "Your numbers: \(birth.birthNumber), \(birth.destinyNumber), \(birth.yearNumber(opened))", line: "Add up the digits of a date until one is left. Each number belongs to a planet.")
        number("Birth number", birth.birthNumber, "From the day")
        number("Destiny number", birth.destinyNumber, "From the whole date")
        number("This year", birth.yearNumber(opened), "Since your last birthday")
        Block("Your digits in the old square", "Every line of the full square adds to 15. Empty ones are digits your date doesn't have. It came from China, not from India.") { DigitSquare(digits: birth.digits).frame(width: 240) }
        Block("Your ruler, \(lord.english)", "It rules \(analysis.countsFromMoon ? "the sign your Moon is in" : "your rising sign").") {
            HStack(spacing: 24) {
                Gem(graha: lord, turn: 0.06).frame(width: 128, height: 128)
                Facts([("Stone", lord.stone), lord.weekday.map { ("Day", $0) }, ("Number", "\(lord.number)")])
            }
        }
        Block("Nine stones", "Listed because people ask. Nothing needs buying, and there is no evidence that a stone changes a life.") {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 3), spacing: 24) {
                ForEach(Graha.allCases, id: \.self) { graha in
                    VStack(spacing: 8) {
                        Gem(graha: graha, turn: 0.06).frame(width: 56, height: 56)
                        Text(graha.stone).type(.body, .semibold).lineLimit(1).minimumScaleFactor(0.7)
                        Text(graha.english).type(.body).foregroundStyle(Ink.soft)
                    }
                }
            }
            Say("The stones are from Phaladeepika 2.29. The numbers are modern numerology, which the old books don't have.")
        }
    }

    private func number(_ label: String, _ n: Int, _ line: String) -> some View {
        HStack(spacing: 16) {
            Text("\(n)").type(.hero, .bold).monospacedDigit().frame(width: 48, alignment: .leading)
            VStack(alignment: .leading, spacing: 4) { Text(label).type(.lead, .semibold); Say("\(line). \(Graha.number(n).english)'s.") }
            SmallSphere(graha: Graha.number(n), size: 32)
        }
        .padding(.vertical, 8).accessibilityElement(children: .combine)
    }
}

// MARK: - Life

private struct LifeWords: View {
    let analysis: ChartAnalysis
    let read: LifeRead
    let now: Date
    let point: (Int?) -> Void
    let go: (Spot) -> Void
    @State private var allMedals = false
    @State private var allParts = false
    @Environment(\.openFolds) private var open
    @Environment(\.tradition) private var words

    var body: some View {
        let here = analysis.periods.first { $0.window.contains(now) } ?? analysis.periods[0]
        let best = analysis.strongest, guess = analysis.countsFromMoon
        Top(title: guess ? "\(best.name.short) looks strongest" : "You're strongest in \(best.name.short.lowercased())", line: "The board is the sky you were born under.")
        Way("square.stack.3d.up.fill", best.name.title, "\(best.level.label), the raised tile") { go(.part(best.number - 1)) }
        Way(title: "Your \(here.lord.english) years", line: "\(here.window.start.justYear) to \(here.window.end.justYear)", act: { go(.time) }) { SmallSphere(graha: here.lord, size: 32) }
        Meter(value: now.timeIntervalSince(here.window.start) / here.window.end.timeIntervalSince(here.window.start), colour: .white).padding(.top, 8)
        Block("Who you are") { three }
        Block("Twelve parts of life", guess ? "Counted from your Moon, because your birth time isn't known. With a time they may change." : "") {
            // The two best and the two that need most care, then the rest.
            let order = analysis.houses.sorted { ($0.fill, $1.number) > ($1.fill, $0.number) }, shown = allParts || open ? analysis.houses : Array(order.prefix(2) + order.suffix(2))
            VStack(spacing: 0) { ForEach(shown, id: \.number) { part($0) } }
            if !open { Button { withAnimation(Glide.quick) { allParts.toggle() } } label: { Text(allParts ? "Show fewer" : "Show all twelve").type(.body, .semibold) }.buttonStyle(Quiet()) }
        }
        Block("Nine planets") { planets }
        if !read.awards.isEmpty { medals }
        Block("Look closer") {
            VStack(alignment: .leading, spacing: 0) {
                Way("circle.hexagongrid.fill", "How your planets work together", "Who is loud, who helps whom") { go(.together) }
                Way("seal.fill", PatternWords.title(analysis), "Shapes the old books gave a name") { go(.patterns) }
                Way("square.grid.3x3", "Sixteen charts from one sky", "Each cut reads one part of life") { go(.cuts) }
                Way("books.vertical.fill", "Where all this comes from", "Every book, and what was left out") { go(.sources) }
            }
        }
    }

    // MARK: You in three

    private var three: some View {
        let chart = analysis.chart, library = Library.shared, star = library.star(chart.nakshatra)
        return VStack(alignment: .leading, spacing: 0) {
            if let rising = chart.lagnaSign {
                Fold {
                    VStack(alignment: .leading, spacing: 24) { ruled(rising); PassageView(label: "When this sign rises", passage: library.risingText(rising)); PieceView(kind: .signs, analysis: analysis, read: read, now: now, said: [library.risingText(rising)]) }
                } label: { name("sunrise.fill", words.sign(rising), "Rising sign") }
            } else { RoomWay("clock.badge.questionmark", "Add your birth time", "It finds your rising sign", .birth) }
            Fold {
                VStack(alignment: .leading, spacing: 24) { ruled(chart.moonSign); PassageView(label: "When the Moon is here", passage: library.moonText(chart.moonSign)) }
            } label: { name("moon.fill", words.sign(chart.moonSign), "Moon sign") }
            Fold {
                VStack(alignment: .leading, spacing: 24) {
                    Facts([("Ruler", Names.dashaOrder[chart.nakshatra % 9].english), ("Deity", star["deity"] ?? ""), ("Symbol", star["symbol"] ?? ""),
                           ("Temper", star["gana"] ?? ""), ("Animal", star["yoni"] ?? ""), ("Constitution", star["nadi"] ?? "")])
                        .help("Temper, animal and constitution are used when two charts are matched. They come from the common almanac list, not from a book.")
                    PassageView(label: "Born under this star", passage: library.starText(chart.nakshatra))
                    if !chart.isMoonCertain { Text("Without a birth time the Moon could also have been in another star that day. This is the likeliest answer.").type(.body).foregroundStyle(Ink.mild).fixedSize(horizontal: false, vertical: true) }
                    PieceView(kind: .stars, analysis: analysis, read: read, now: now, said: [library.starText(chart.nakshatra)])
                }
            } label: { name("star.fill", words.star(chart.nakshatra), "Birth star") }
        }
    }

    private func name(_ icon: String, _ title: String, _ line: String) -> some View {
        HStack(spacing: 16) {
            Image(systemName: icon).type(.lead, .semibold).frame(width: 32)
            VStack(alignment: .leading, spacing: 4) { Text(title).type(.lead, .semibold); Text(line).type(.body).foregroundStyle(Ink.soft) }
        }
    }

    private func ruled(_ sign: Int) -> some View {
        let row = Library.shared.sign(sign)
        return Facts([("Element", row["element"] ?? ""), ("Kind", row["mode"] ?? ""), ("Ruler", Names.signLords[sign].english)])
    }

    // MARK: Parts and planets

    private func part(_ house: House) -> some View {
        Button { go(.part(house.number - 1)) } label: {
            HStack(spacing: 16) {
                Text(house.name.short).type(.lead, .semibold).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                Meter(value: house.fill, colour: house.level.tint).frame(width: 112)
                Text(house.level.label).type(.body).foregroundStyle(Ink.soft).lineLimit(1).frame(width: 112, alignment: .leading)
                Image(systemName: "chevron.right").type(.note, .bold).foregroundStyle(Ink.soft)
            }
            .frame(height: 40).contentShape(Rectangle())
        }
        .buttonStyle(Press(card: true)).onHover { point($0 ? house.number - 1 : nil) }
        .accessibilityLabel("\(house.name.title), \(house.level.label)")
    }

    private var planets: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 16) {
            ForEach(analysis.placements) { one in
                Button { go(.planet(one.graha)) } label: {
                    VStack(spacing: 8) {
                        SmallSphere(graha: one.graha, size: 48).frame(height: 56)
                        Text(words.graha(one.graha)).type(.lead, .semibold)
                        Text(Names.signsEnglish[one.sign]).type(.body).foregroundStyle(Ink.soft)
                    }
                    .lineLimit(1).minimumScaleFactor(0.8).padding(.vertical, 8).frame(maxWidth: .infinity).contentShape(Rectangle())
                }
                .buttonStyle(Press(card: true))
            }
        }
    }

    // MARK: Medals

    private var medals: some View {
        Block("Your medals", "Given by dates and by your chart, never for using the app.") {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: 4), spacing: 24) {
                ForEach(allMedals ? read.awards : Array(read.awards.prefix(4))) { MedalButton(award: $0, now: now) }
            }
            if read.awards.count > 4 { Button(allMedals ? "Show fewer" : "Show all \(read.awards.count)") { allMedals.toggle() }.buttonStyle(Quiet()) }
        }
    }
}

/// Strength, looks, likes and help: the nine as one group.
private struct TogetherWords: View {
    let analysis: ChartAnalysis
    let read: LifeRead
    let now: Date

    var body: some View {
        let depth = read.depth
        Top(title: "Your planets, together", line: "No planet works alone.")
        Text("Who is loudest").type(.heading, .bold).padding(.bottom, 16)
        PieceView(kind: .strength, analysis: analysis, read: read, now: now, isBrief: true)
        VStack(alignment: .leading, spacing: 0) {
            Fold("Who looks at whom") {
                VStack(alignment: .leading, spacing: 24) {
                    PieceView(kind: .glances, analysis: analysis, read: read, now: now)
                    ForEach(crowds, id: \.self) { Say($0) }
                }
            }
            Fold("Who likes whom") { VStack(alignment: .leading, spacing: 16) { Friends(depth: depth); Say("A liking isn't always returned. Friendship is from the Brihat Jataka, chapter 2.") } }
            Fold("The old points count") { support(depth) }
            Fold("Fire, earth, air and water") { elements(depth) }
        }
        .padding(.top, 24)
    }

    /// Planets that stand in one sign, in words.
    private var crowds: [String] {
        Dictionary(grouping: analysis.placements, by: \.sign).filter { $0.value.count > 1 }.sorted { $0.key < $1.key }.map { sign, all in
            "\(all.map(\.graha.english).formatted(.list(type: .and))) share \(Names.signsEnglish[sign]), so they colour each other."
        }
    }

    @ViewBuilder private func support(_ depth: Depth) -> some View {
        if depth.points.isEmpty { Say("This count starts from the rising sign. Add your birth time in You and it fills in.") } else {
            VStack(alignment: .leading, spacing: 24) {
                Say("Seven planets and the rising sign each give every house a yes or a no. A chart always holds 337 yeses. What differs is where they fall. The dotted line is the average, 28.")
                Say("This is a separate count. The verdict on each part of life looks at its ruler and who sees it, so the two can disagree.")
                Arrive { TotalBars(depth: depth, first: analysis.first, progress: $0) }.frame(height: 240)
                Arrive { PointsGrid(depth: depth, first: analysis.first, progress: $0) }
                Say("Ashtakavarga, from chapter 9 of the Brihat Jataka. Other books shift a few points of the Moon and Venus.")
            }
        }
    }

    private func elements(_ depth: Depth) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(0..<4, id: \.self) { i in
                HStack(spacing: 8) {
                    Text(["Fire", "Earth", "Air", "Water"][i]).type(.lead, .semibold).frame(width: 80, alignment: .leading)
                    if depth.elements[i].isEmpty { Text("Nobody").type(.body).foregroundStyle(Ink.soft) }
                    HStack(spacing: 0) {
                        ForEach(depth.elements[i], id: \.self) { one in
                            VStack(spacing: 4) { SmallSphere(graha: one, size: 24).frame(height: 24); Text(one.english).type(.caption).foregroundStyle(Ink.soft).lineLimit(1).minimumScaleFactor(0.8) }.frame(maxWidth: 52)
                        }
                    }
                }
                .frame(height: 48)
            }
        }
    }
}

/// The shapes in this chart that the old books gave a name.
private struct PatternWords: View {
    let analysis: ChartAnalysis

    static func title(_ analysis: ChartAnalysis) -> String {
        let all = analysis.combinations, good = all.filter(\.isHelpful).count
        return all.isEmpty ? "None of the named patterns" : "\(all.count) pattern\(all.count == 1 ? "" : "s"), \(good) kind"
    }

    var body: some View {
        Top(title: Self.title(analysis), line: "When planets stand in certain ways the old books give the shape a name. This app checks 34.\(analysis.combinations.isEmpty ? "" : " The raised tile holds the first one here.")")
        VStack(alignment: .leading, spacing: 0) { ForEach(analysis.combinations) { PatternFold(one: $0) } }
        Say("The old texts speak of kings and ministers. Read them as praise in the style of their time.\(analysis.countsFromMoon ? " Patterns that need a rising sign can't be checked without a birth time." : "")").padding(.top, 16)
    }
}

private struct MedalButton: View {
    let award: Award
    let now: Date
    @State private var place = CGRect.zero
    @Environment(\.openRoom) private var open
    var body: some View {
        Button { open(.award(award.id), place) } label: {
            VStack(spacing: 8) {
                SmallMedal(award: award, size: 88)
                Text(award.title).type(.body, .semibold).multilineTextAlignment(.center).lineLimit(2, reservesSpace: true).minimumScaleFactor(0.8)
                Text(award.stamp(now)).type(.note).foregroundStyle(Ink.soft).lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity).contentShape(Rectangle())
        }
        .buttonStyle(Press(card: true)).onGeometryChange(for: CGRect.self) { $0.frame(in: .named("naadi.studio")) } action: { place = $0 }
    }
}

/// A named pattern, the rule that found it, and the verse.
private struct PatternFold: View {
    let one: Combination
    var body: some View {
        if let found = Library.shared.combination(one.key) {
            Fold { PassageView(passage: found.passage) } label: {
                Image(systemName: one.isHelpful ? "plus.circle.fill" : "minus.circle.fill").type(.lead).foregroundStyle(one.isHelpful ? Ink.good : Ink.mild).frame(width: 32)
                VStack(alignment: .leading, spacing: 4) {
                    Text(found.name).type(.lead, .semibold)
                    Text(one.rule).type(.body).foregroundStyle(Ink.soft).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

// MARK: - A part of life

private struct PartWords: View {
    let analysis: ChartAnalysis
    let read: LifeRead?
    let house: House
    let now: Date
    let go: (Spot) -> Void
    @Environment(\.tradition) private var words

    /// The verdict in a sentence, from whatever weighs most on each side of the tally.
    private var verdict: String {
        func small(_ text: String) -> String { text.hasPrefix("The ") ? "the " + text.dropFirst(4) : text }
        let helps = house.reasons.filter { $0.points > 0 }.max { $0.points < $1.points }?.text, holds = house.reasons.filter { $0.points < 0 }.min { $0.points < $1.points }?.text
        switch house.level {
        case .care: return holds.map { "Go gently here. \($0)." } ?? "This asks for patience. Go gently, and plan ahead."
        case .mixed:
            if let helps, let holds { return "\(helps), but \(small(holds))." }
            return (helps ?? holds).map { "\($0). Effort decides the rest." } ?? "Nothing helps or hinders much, so effort decides."
        case .steady: return helps.map { "\($0), so this holds steady." } ?? "This holds steady without much fuss."
        case .strong: return helps.map { "Lean on this. \($0)." } ?? "This comes easily to you. Lean on it."
        }
    }

    var body: some View {
        let library = Library.shared, patterns = analysis.combinations.filter { !Set($0.grahas).isDisjoint(with: house.occupants) }
        Top(title: house.name.title, line: house.name.covers)
        HStack(spacing: 8) {
            Circle().fill(house.level.tint).frame(width: 8, height: 8)
            Text(house.level.label).type(.heading, .bold)
        }
        .padding(.bottom, 8)
        // Never anything the tally doesn't say.
        Text(verdict)
            .type(.lead, .semibold).lineSpacing(4).fixedSize(horizontal: false, vertical: true).help("From the tally under Why").padding(.bottom, 24)
        Facts([("Sign", words.signLatin(house.sign)), ("Living there", house.occupants.isEmpty ? "Nobody" : house.occupants.map(\.english).joined(separator: ", "))])
        Fold("Why we say this") { VStack(alignment: .leading, spacing: 16) {
            if house.reasons.isEmpty { Say("Nothing here helps or hinders much.", .lead) }
            ForEach(house.reasons, id: \.self) { reason in
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    Text((reason.points > 0 ? "+" : "−") + "\(abs(reason.points))").type(.lead, .bold).monospacedDigit().foregroundStyle(reason.points > 0 ? Ink.good : Ink.bad).frame(width: 32, alignment: .leading)
                    Text(reason.text).type(.lead).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
            Say("The rules are from the books. Adding them up is this app's own simple tally.")
        } }.padding(.top, 16)
        Block("What the books say") {
            ForEach(house.occupants, id: \.self) { PassageView(label: "\($0.english) sits here", passage: library.planet($0, in: house.number)) }
            PassageView(label: "Its ruler, \(house.lord.english), sits in house \(house.lordHouse)", passage: library.ruler(of: house.number, in: house.lordHouse))
        }
        if house.number == 7, let read { MarsBlock(depth: read.depth) }
        if !patterns.isEmpty { Block("Patterns it is part of") { VStack(alignment: .leading, spacing: 0) { ForEach(patterns) { PatternFold(one: $0) } } } }
        let ruled = analysis.periods.filter { $0.lord == house.lord }.map { "\($0.window.start.justYear) to \($0.window.end.justYear)" }.joined(separator: ", ")
        Block("Who runs it", ruled.isEmpty ? "" : "Its years, \(ruled), are when this part is loudest.") {
            Way(title: words.graha(house.lord), line: "In \(HouseName.all[house.lordHouse - 1].title.lowercased())", act: { go(.planet(house.lord)) }) { SmallSphere(graha: house.lord, size: 32) }
        }
        let guests = analysis.periods.filter { house.occupants.contains($0.lord) && $0.lord != house.lord }
        if !guests.isEmpty { Block("The years of who lives there") { YearsList(periods: guests, now: now) } }
    }
}

/// Periods, with where we are now among them.
private struct YearsList: View {
    let periods: [LifePeriod]
    let now: Date
    /// With the chart, each row opens to the nine smaller turns inside it.
    var chart: BirthChart?
    /// Nil until a row is pressed: the one that runs now is open.
    @State private var picked: Date?

    var body: some View {
        VStack(spacing: 0) {
            ForEach(periods) { one in
                let live = one.window.contains(now), shown = picked.map { $0 == one.window.start } ?? live
                if let chart {
                    Button { withAnimation(Glide.quick) { picked = shown ? .distantPast : one.window.start } } label: { row(one, live, shown) }
                        .buttonStyle(Press(card: true)).accessibilityValue(shown ? "Open" : "Closed")
                    if shown { PartsBar(chart: chart, period: one, now: now).padding(.leading, 48).padding(.vertical, 8).transition(.opacity) }
                } else { row(one, live, nil) }
            }
        }
    }

    private func row(_ one: LifePeriod, _ live: Bool, _ shown: Bool?) -> some View {
        HStack(spacing: 16) {
            SmallSphere(graha: one.lord, size: 24).frame(width: 32)
            Text(one.lord.english).type(.lead, live ? .bold : .medium)
            if live { Text("Now").type(.body, .semibold).foregroundStyle(Ink.good) }
            Spacer(minLength: 8)
            Text("\(one.window.start.justYear) to \(one.window.end.justYear)").type(.body).monospacedDigit().foregroundStyle(live ? Ink.words : Ink.soft)
            if let shown { Image(systemName: "chevron.down").type(.note, .bold).foregroundStyle(Ink.soft).rotationEffect(.degrees(shown ? 180 : 0)) }
        }
        .frame(height: 40).contentShape(Rectangle()).accessibilityElement(children: .combine)
    }
}

// MARK: Three famous checks, each where it belongs

private struct MarsBlock: View {
    let depth: Depth
    var body: some View {
        let counted = depth.mars.filter(\.counts)
        Block("Mangal dosha", counted.isEmpty ? "Not in your chart." : depth.marsEased.isEmpty ? "Mars counts from \(counted.count) of \(depth.mars.count)." : "Present, and eased.") {
            HStack(spacing: 8) { ForEach(depth.mars) { one in Arrive { MarsRing(check: one, progress: $0) } } }.frame(height: 176)
            Say("Mars in six of the twelve houses is said to make a marriage stormy. That is half of all houses, so most people have it from somewhere.\(depth.marsEased.isEmpty || counted.isEmpty ? "" : " Commonly let off here because " + depth.marsEased.joined(separator: " and ") + ".")")
            Say(Checked.note)
        }
    }
}

private struct SarpaBlock: View {
    let analysis: ChartAnalysis
    /// All seven on one side of the line between Rahu and Ketu.
    private var isHemmed: Bool {
        let rahu = analysis.chart.longitudes[.rahu]!
        return Set(Graha.allCases.prefix(7).map { (analysis.chart.longitudes[$0]! - rahu + 360).truncatingRemainder(dividingBy: 360) < 180 }).count == 1
    }
    var body: some View {
        Block("Kala Sarpa", isHemmed ? "All seven on one side." : "Not in your chart.") {
            Arrive { NodeAxis(longitudes: analysis.chart.longitudes, progress: $0) }.frame(height: 296)
            Say("All seven planets on one side of the line from Rahu to Ketu. It is much feared today, but isn't in any of the old books read for this app.")
            Say(Checked.note)
        }
    }
}

private struct SadeBlock: View {
    let analysis: ChartAnalysis
    let depth: Depth
    let now: Date
    var body: some View {
        let visit = depth.saturn.first { $0.kind == .sadeSati && $0.window.contains(now) }, next = depth.saturn.first { $0.kind == .sadeSati && $0.window.start > now }
        Block("Sade Sati", visit != nil ? "You are in it." : "Not now.") {
            Say(visit.map { "Saturn stays beside your birth Moon until \($0.window.end.monthYear). It comes to everyone, about every 30 years." }
                ?? next.map { "Saturn next comes beside your birth Moon in \($0.window.start.monthYear). It comes to everyone, about every 30 years, for seven or eight at a time." } ?? "Saturn beside the birth Moon, seven or eight years at a time.")
            Arrive { SaturnLife(visits: depth.saturn, birth: analysis.chart.details.instant(), now: now, progress: $0) }.frame(height: 208).padding(.top, 8)
            if let visit {
                ForEach(visit.parts) { part in
                    HStack { Text(part.house == 12 ? "Sign before" : part.house == 1 ? "On your Moon" : "Sign after").type(.body, .semibold); Spacer(); Text("\(Names.signsEnglish[part.sign]), until \(part.window.end.monthYear)").type(.body).foregroundStyle(Ink.soft) }
                        .opacity(part.window.end < now ? 0.5 : 1)
                }
            }
            Say("Saturn in the fourth or eighth sign from your Moon is called a smaller hard spell. Common practice, not from a book.")
            Say(Checked.note)
        }
    }
}

private enum Checked { static let note = "Tradition, not a forecast. It has not been shown to change how a life or a marriage goes, and it needs no paid ritual." }

// MARK: - A planet

private struct PlanetWords: View {
    let analysis: ChartAnalysis
    let read: LifeRead
    let at: Placement
    let now: Date
    let go: (Spot) -> Void
    @Environment(\.chartStyle) private var style
    @Environment(\.tradition) private var words

    var body: some View {
        let graha = at.graha, depth = read.depth, patterns = analysis.combinations.filter { $0.grahas.contains(graha) }, runs = analysis.houses.filter { $0.lord == graha }
        Top(title: words.graha(graha), line: "In \(words.signLatin(at.sign))\(style == .north ? " (\(at.sign + 1) on the board)" : "")\(at.house > 0 ? ", in \(HouseName.all[at.house - 1].title.lowercased())" : "")")
        Text("\(at.dignity.label)\(at.isRetrograde && graha.rawValue < 7 ? ", moving backward" : "")\(at.isCombust ? ", lost in the Sun's light" : "")").type(.heading, .bold).foregroundStyle(at.dignity.tint).fixedSize(horizontal: false, vertical: true).padding(.bottom, 16)
        PieceView(kind: .planet(graha), analysis: analysis, read: read, now: now, said: at.house > 0 ? [Library.shared.planet(graha, in: at.house)] : [], isBrief: true)
        if at.house > 0 {
            Block("What the books say") {
                PassageView(label: "In your \(at.house.ordinal) house", passage: Library.shared.planet(graha, in: at.house))
                if !analysis.countsFromMoon { Fold("Lal Kitab, the red book") { VStack(alignment: .leading, spacing: 16) { PassageView(passage: Library.shared.lalKitab(graha, in: at.house)); Say("Urdu books printed in Punjab between 1939 and 1952. They drop the signs and answer with small deeds, marked with a leaf. This follows a modern English version, which was not compared with the Urdu.") } } }
            }
        }
        let parts = analysis.houses.filter { $0.number == at.house || $0.lord == graha }
        if !parts.isEmpty { Block(runs.isEmpty ? "The part it touches" : "The parts it touches") { VStack(spacing: 0) { ForEach(parts, id: \.number) { house($0, sits: $0.number == at.house, runs: $0.lord == graha) } } } }
        let years = analysis.periods.filter { $0.lord == graha }
        if !years.isEmpty { Facts([("Its years with you", years.map { "\($0.window.start.justYear) to \($0.window.end.justYear)" }.joined(separator: ", "))]).padding(.top, 24) }
        VStack(alignment: .leading, spacing: 0) {
            Fold("Exactly where it stood") { exactly(depth) }
            if graha.rawValue < 7 { Fold("Friends and rivals") { FriendTable(graha: graha, depth: depth) } }
        }
        .padding(.top, 24)
        if !patterns.isEmpty { Block("Patterns it makes") { VStack(alignment: .leading, spacing: 0) { ForEach(patterns) { PatternFold(one: $0) } } } }
        if graha == .mars { MarsBlock(depth: depth) }
        if graha == .rahu || graha == .ketu { SarpaBlock(analysis: analysis) }
        if graha == .moon || graha == .saturn { Block("Saturn and your Moon") { Way("clock.fill", "Sade Sati", "When Saturn passes your birth Moon") { go(.time) } } }
    }

    private func exactly(_ depth: Depth) -> some View {
        let graha = at.graha
        return VStack(alignment: .leading, spacing: 16) {
            Facts([("Place", "\(Int(at.degrees))° \(String(format: "%02d", Int(at.degrees * 60) % 60))′"), ("Beside", "\(words.starLatin(at.nakshatra)), quarter \(at.pada)"),
                   ("Ninth cut", at.isVargottama ? "Same sign" : Names.signsEnglish[at.navamsa]), depth.roles.first { $0.graha == graha }.map { ("Speaks for", $0.name) }])
                .help("The ninth cut is the navamsa. Who speaks for whom is Jaimini's: the seven by how far each had travelled through its sign.")
            if let measures = depth.measures[graha] {
                Arrive { Radar(measures: measures, colour: graha.tint, progress: $0) }.frame(height: 256)
                Say("The wider the shape, the louder it is. Height is the exact old measure of distance from its highest point, and so is direction.")
            }
        }
    }

    private func house(_ one: House, sits: Bool, runs: Bool) -> some View {
        Way(title: one.name.title, line: sits && runs ? "It sits here and runs it" : sits ? "It sits here" : "It runs this", value: one.level.label, act: { go(.part(one.number - 1)) }) { Image(systemName: one.name.icon).type(.lead, .semibold).foregroundStyle(one.level.tint) }
    }
}

// MARK: - Time

private struct TimeWords: View {
    let reading: DayReading
    let analysis: ChartAnalysis
    let read: LifeRead
    let now: Date
    let go: (Spot) -> Void

    var body: some View {
        let periods = analysis.periods, here = periods.first { $0.window.contains(now) } ?? periods[0], part = analysis.chart.parts(at: now).first { $0.window.contains(now) }
        Top(title: "Your \(here.lord.english) years, until \(here.window.end.justYear)", line: part.map { "\($0.lord.the.prefix(1).uppercased() + $0.lord.the.dropFirst())'s turn within them, until \($0.window.end.monthYear)." } ?? "")
        brings(here)
        Block("A whole life", "Nine planets take turns over 120 years. Your birth star decides who goes first. Press one to look inside.") {
            YearsList(periods: periods, now: now, chart: analysis.chart)
        }
        let turned = read.depth.year, kind = reading.transits.filter { Library.passesWell($0.graha, $0.house) }.count
        Block("Closer to now") {
            VStack(spacing: 0) {
                Way("birthday.cake.fill", turned.age == 0 ? "Your first year" : "The year you turned \(turned.age)", "It has a chart of its own") { go(.year) }
                Way("moon.stars.fill", "The sky today", "\(kind) of nine \(kind == 1 ? "is" : "are") kind to you") { go(.sky) }
            }
        }
        SadeBlock(analysis: analysis, depth: read.depth, now: now)
    }

    @ViewBuilder private func brings(_ here: LifePeriod) -> some View {
        let at = analysis[here.lord], name = here.lord.english
        if let texts = Library.shared.period(here.lord) {
            let strong = [.exalted, .own, .moolatrikona].contains(at.dignity) || at.house == 1, weak = !strong && ([6, 8, 12].contains(at.house) || [.debilitated, .enemy].contains(at.dignity))
            VStack(alignment: .leading, spacing: 24) {
                Text(strong ? "\(name) stands strong in your chart, so expect a generous turn." : weak ? "\(name) has a hard seat in your chart, so gains here take work." : "\(name) stands in between in your chart, so expect some of both.").type(.lead, .semibold).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
                Fold("What the old book says") {
                    VStack(alignment: .leading, spacing: 24) {
                        PassageView(label: "When \(here.lord.the) is well placed\(strong ? ", as yours is" : "")", passage: texts.strong)
                        PassageView(label: "When it is not\(weak ? ", as in yours" : "")", passage: texts.weak)
                        Say("Old books speak in extremes. This is tradition, not a forecast.")
                    }
                }
            }
        }
    }
}

/// The chart of the year since the last birthday. The board shows it.
private struct YearWords: View {
    let read: LifeRead
    let now: Date

    var body: some View {
        let year = read.depth.year, here = year.parts.first { $0.window.contains(now) } ?? year.parts[0]
        Top(title: year.age == 0 ? "Your first year" : "The year you turned \(year.age)", line: "On \(year.window.start.formatted(.dateTime.day().month(.wide).year())) the Sun came back to where it stood at your birth. The board is the sky at that minute.")
        VStack(alignment: .leading, spacing: 24) {
            if let house = year.munthaHouse { Text("This year points at \(HouseName.all[house - 1].title.lowercased()), the raised tile.").type(.lead, .semibold).lineSpacing(4).fixedSize(horizontal: false, vertical: true) }
            Facts([year.first.map { ("Rising at your return", Names.signsEnglish[$0]) }, year.muntha.flatMap { m in year.munthaHouse.map { ("The year's pointer", "\(Names.signsEnglish[m]), house \($0)") } }])
            if year.munthaHouse != nil { Say("\(year.first.map { "This year's parts of life are counted from \(Names.signsEnglish[$0]), the sign that was rising then. " } ?? "")The pointer, the muntha, moves one sign each birthday.") }
        }
        Block("\(here.lord.english) leads until \(here.window.end.formatted(.dateTime.day().month(.wide)))", "The nine share the year, one after another.") {
            VStack(spacing: 0) {
                ForEach(year.parts, id: \.window.start) { part in
                    HStack(spacing: 16) {
                        SmallSphere(graha: part.lord, size: 24).frame(width: 32)
                        Text(part.lord.english).type(.lead, part == here ? .bold : .medium)
                        if part == here { Text("Now").type(.body, .semibold).foregroundStyle(Ink.good) }
                        Spacer(minLength: 8)
                        Text("from \(part.window.start.formatted(.dateTime.day().month(.abbreviated)))").type(.body).monospacedDigit().foregroundStyle(Ink.soft)
                    }
                    .foregroundStyle(part.window.end < now ? Ink.soft : Ink.words).frame(height: 40)
                }
            }
            Say("The annual chart comes from the Tajika school, cast for your birthplace. Some astrologers use where you live. Common practice, not checked against a book.")
        }
    }
}

/// Where the nine are today, against the birth Moon. The board shows them.
private struct SkyWords: View {
    let reading: DayReading
    let read: LifeRead
    /// The sign the parts of life are counted from, as on every other page.
    let first: Int
    let now: Date

    var body: some View {
        let good = reading.transits.filter { Library.passesWell($0.graha, $0.house) }.count
        Top(title: "\(["None", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine"][good]) of nine \(good == 1 ? "is" : "are") kind to you today", line: "The board is today's sky. Kind or not is an old rule, counted from your birth Moon.")
        group("Kind today", "With the part of life each one is in.", reading.transits.filter { Library.passesWell($0.graha, $0.house) })
        group("Less kind", "", reading.transits.filter { !Library.passesWell($0.graha, $0.house) })
        if let saturn = reading.transits.first(where: { $0.graha == .saturn }), Self.saturn[saturn.house] != nil { Block("What the books say") { PassageView(label: "Saturn, \(saturn.house.ordinal) from your Moon", passage: Self.saturn[saturn.house]) } }
        Block("The slow ones, for six years", "A green line is a good stretch, orange dots ask for patience. Point at a block for its dates and the part of life it touches.") {
            Arrive { Ahead(stays: read.depth.next, first: first, now: now, progress: $0) }
            Say("Good or not is counted from your birth Moon, by Phaladeepika 26.2 to 26.8.")
        }
    }

    @ViewBuilder private func group(_ title: String, _ line: String, _ all: [Transit]) -> some View {
        if !all.isEmpty { Block(title, line) { VStack(spacing: 0) {
            ForEach(all, id: \.graha) { one in
                HStack(spacing: 16) {
                    SmallSphere(graha: one.graha, elongation: reading.panchang.elongation(at: now), size: 24).frame(width: 32)
                    Text("\(one.graha.english) in \(Names.signsEnglish[one.sign])").type(.lead, .medium)
                    Spacer(minLength: 8)
                    Text(HouseName.all[(one.sign - first + 12) % 12].short).type(.body).foregroundStyle(Ink.soft).help("The \(one.house.ordinal) sign from your birth Moon")
                }
                .lineLimit(1).frame(height: 40)
            }
        } } }
    }

    static let saturn: [Int: Passage] = [
        12: Passage(text: "Loss of money through rivals, tiring and fruitless work, and strain in the family.", source: "Phaladeepika 26.23", isTrimmed: true),
        1: Passage(text: "A testing time in which old duties press heavily.", source: "Phaladeepika 26.22", isChecked: false, isTrimmed: true),
        2: Passage(text: "Worry over money and over children.", source: "Phaladeepika 26.22", isTrimmed: true),
    ]
}

// MARK: - Sixteen charts

private struct CutWords: View {
    let analysis: ChartAnalysis
    let read: LifeRead
    let now: Date
    @Binding var cut: Int
    let go: (Spot) -> Void

    var body: some View {
        let varga = Varga.all.first { $0.parts == cut } ?? Varga.all[0], kept = analysis.placements.filter(\.isVargottama).map(\.graha.english)
        Top(title: "One sky, sixteen charts", line: "Every sign can be cut finer. Each cut makes another chart, and the old books read one part of life from it.")
        Text(varga.subject).type(.heading, .bold)
        Say(cut == 1 ? "The body, and everything at once. This one is on the board elsewhere." : "\(varga.name): each sign cut into \(cut). It is on the board now.").padding(.top, 4).padding(.bottom, 24)
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
            ForEach(Varga.all) { one in
                Button { cut = one.parts } label: {
                    VStack(spacing: 8) {
                        MiniChart(first: Varga.sign(analysis.chart.ascendant ?? analysis.chart.longitudes[.moon]!, one.parts), places: analysis.placements.map { ($0.graha, Varga.sign($0.longitude, one.parts)) }).frame(width: 96, height: 96)
                        Text(one.subject).type(.body, .semibold).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .padding(8).frame(maxWidth: .infinity).overlay { RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.white.opacity(one.parts == cut ? 1 : 0), lineWidth: 2.5) }.contentShape(Rectangle())
                }
                .buttonStyle(Press(card: true)).help("\(one.name). \(one.about)").accessibilityAddTraits(one.parts == cut ? .isSelected : [])
            }
        }
        VStack(alignment: .leading, spacing: 16) {
            if !kept.isEmpty { Text("\(kept.formatted(.list(type: .and))) \(kept.count == 1 ? "keeps" : "keep") the same sign in the birth chart and the ninth cut. That counts as strength.").type(.lead).fixedSize(horizontal: false, vertical: true) }
            Say("The sixteen cuts follow chapter 6 of the Brihat Parashara Hora Shastra. The finest ones move with every few seconds of birth time, so trust them only as far as you trust the clock.")
            Fold("How to read a chart") { PieceView(kind: .chart, analysis: analysis, read: read, now: now) }
            Fold("What it is made of") { PieceView(kind: .apart, analysis: analysis, read: read, now: now) }
        }
        .padding(.top, 24)
    }
}

private extension Varga {
    /// What it is read for, in a word or two.
    var subject: String {
        [1: "Birth chart", 3: "Siblings", 4: "Home", 10: "Work", 16: "Comforts", 27: "Strengths", 40: "Fortunes", 60: "Everything"][parts] ?? about.components(separatedBy: ", ")[0]
    }
}

/// Twelve squares and nine dots, enough to tell one chart from another.
private struct MiniChart: View {
    let first: Int
    let places: [(Graha, Int)]
    var body: some View {
        Canvas { context, size in
            let cell = size.width / 4
            for sign in 0..<12 {
                let (c, r) = KundliChart.cells[sign], box = CGRect(x: CGFloat(c) * cell, y: CGFloat(r) * cell, width: cell, height: cell).insetBy(dx: 1, dy: 1)
                context.fill(Path(roundedRect: box, cornerRadius: 4), with: .color(.white.opacity(sign == first ? 0.48 : 0.16)))
                let count = places.filter { $0.1 == sign }.count, d = cell * 0.22, step = d + 1, rows = (count + 2) / 3
                for i in 0..<count {
                    // Up to three in a row, and every row in the middle.
                    let wide = min(3, count - i / 3 * 3), x = box.midX + (CGFloat(i % 3) - CGFloat(wide - 1) / 2) * step, y = box.midY + (CGFloat(i / 3) - CGFloat(rows - 1) / 2) * step
                    context.fill(Path(ellipseIn: CGRect(x: x - d / 2, y: y - d / 2, width: d, height: d)), with: .color(.white.opacity(0.96)))
                }
            }
        }
        .accessibilityHidden(true)
    }
}
