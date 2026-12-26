//
//  ReportSteps.swift
//  NaadiUI
//
//  The ten pages of the in-depth report.
//

import NaadiKit
import SwiftUI

// MARK: 1. The chart

struct ChartStep: View {
    let analysis: ChartAnalysis
    @State private var divided = false
    @State private var looking: Graha?

    var body: some View {
        let places = analysis.placements.map { ($0.graha, divided ? $0.navamsa : $0.sign) }
        let rising = analysis.chart.ascendant.map { Int($0 * 108 / 360) % 12 }
        let first = divided ? rising ?? analysis[.moon].navamsa : analysis.first
        VStack(alignment: .leading, spacing: 22) {
            Picker("Chart", selection: $divided.animation(.smooth)) {
                Text("Rasi, the birth chart").tag(false)
                Text("Navamsa, the ninth part").tag(true)
            }
            .pickerStyle(.segmented).labelsHidden().controlSize(.large).fixedSize()
            HStack(spacing: 32) {
                side("South India", "Signs stay put. The stroke marks the rising sign, and houses run clockwise from it.", .south, .tamil, first, places)
                side("North India", "Houses stay put. The top diamond is the first house, and the numbers are the signs.", .north, .hindi, first, places)
            }
            Text(divided ? "Each sign is cut into nine. The old books check a planet's real strength here, and read marriage from it. \(vargottama)" :
                    analysis.countsFromMoon ? "Your birth time is unknown, so the houses are counted from your Moon." : "Both hold exactly the same facts.")
                .font(.system(size: 16)).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var vargottama: String {
        let same = analysis.placements.filter(\.isVargottama).map(\.graha.english)
        return same.isEmpty ? "" : "\(same.formatted(.list(type: .and))) \(same.count == 1 ? "keeps" : "keep") the same sign in both, which counts as strength."
    }

    private func side(_ title: String, _ line: String, _ style: ChartStyle, _ words: Tradition, _ first: Int, _ places: [(Graha, Int)]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            KundliChart(style: style, first: first, hasLagna: !analysis.countsFromMoon, places: places, looking: $looking, middle: words == .tamil ? (divided ? "நவாம்சம்" : "ராசி") : nil)
                .environment(\.tradition, words).aspectRatio(1, contentMode: .fit)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 17, weight: .semibold))
                Text(line).font(.system(size: 14)).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: 2. The day of birth

struct BirthdayStep: View {
    let chart: BirthChart
    let ayanamsa: Ayanamsa
    let today: Panchang
    let now: Date
    @State private var born: Panchang?
    @State private var isToday = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Day", selection: $isToday.animation(.smooth)) {
                Text("The day you were born").tag(false)
                Text("Today").tag(true)
            }
            .pickerStyle(.segmented).labelsHidden().controlSize(.large).fixedSize().padding(.bottom, 10)
            if let day = isToday ? today : born {
                let at = isToday ? now : chart.details.timeKnown ? chart.details.instant() : day.sunrise
                HStack(alignment: .top, spacing: 14) {
                    column("Tamil", .tamil, day, at)
                    column("Hindi", .hindi, day, at)
                }
                Row3 {
                    Fact(label: "Sunrise", value: Clock(day).time(day.sunrise))
                    Fact(label: "Sunset", value: Clock(day).time(day.sunset))
                    Fact(label: "Season", value: day.lunar.ritu)
                    Fact(label: "Shaka year", value: "\(day.lunar.shaka)")
                }
                if !isToday, !chart.details.timeKnown {
                    Text("Your birth time is unknown, so this is the panchangam at sunrise.").font(.system(size: 14)).foregroundStyle(Ink.soft).padding(.top, 6)
                }
                Text("The Hindu day begins at sunrise. The Tamil calendar follows the Sun from sign to sign. The Hindi one follows the Moon from full to full. That is why the same day has two dates.")
                    .font(.system(size: 16)).foregroundStyle(Ink.soft).padding(.top, 14).fixedSize(horizontal: false, vertical: true)
            }
        }
        .onAppear {
            born = chart.details.timeKnown ? try? Panchang.containing(chart.details.instant(), at: chart.details.place, ayanamsa: ayanamsa) : try? Panchang(on: chart.details.instant(), at: chart.details.place, ayanamsa: ayanamsa)
        }
    }

    private func column(_ title: String, _ words: Tradition, _ p: Panchang, _ at: Date) -> some View {
        let tithi = Panchang.current(p.tithis, at: at).index, star = Panchang.current(p.nakshatras, at: at).index
        let yoga = Panchang.current(p.yogas, at: at).index, karana = Panchang.current(p.karanas, at: at).index
        return VStack(alignment: .leading, spacing: 18) {
            Text(title).font(.system(size: 14, weight: .semibold)).foregroundStyle(Ink.soft)
            VStack(alignment: .leading, spacing: 4) {
                Word(words == .tamil ? p.tamil.map { "\($0.monthName) \($0.day)" } ?? "" : "\(Tradition.monthsHindi[p.lunar.purnimantaMonth])", 42)
                Text(words == .tamil ? p.tamil.map { "\($0.monthLatin) \($0.day), \($0.yearLatin) year" } ?? "" : "\(p.lunar.purnimantaName), Vikram Samvat \(String(p.lunar.vikram))").font(.system(size: 14, weight: .medium)).foregroundStyle(Ink.soft)
            }
            line("Day", words.weekday(p.weekday), words.weekdayLatin(p.weekday))
            line("Tithi", "\(words.paksha(tithi)) \(words.tithi(tithi))", "\(words.pakshaLatin(tithi)) \(words.tithiLatin(tithi))")
            line("Star", words.star(star), words.starLatin(star))
            line("Yoga", words.yoga(yoga), Names.yogas[yoga])
            line("Karana", words.karana(karana), Names.karana(karana))
            Rectangle().fill(.white.opacity(0.1)).frame(height: 1)
            ForEach(p.notes(words, at: at)) { note in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Circle().fill(note.tone.colour).frame(width: 8, height: 8)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(note.word).font(.system(size: 17, weight: .semibold))
                        Text("\(note.latin). \(note.english). \(note.why).").font(.system(size: 13)).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(24).background(Ink.wash, in: .rect(cornerRadius: 28, style: .continuous)).environment(\.tradition, words)
    }

    private func line(_ label: String, _ word: String, _ latin: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).font(.system(size: 14)).foregroundStyle(Ink.soft).frame(width: 60, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(word).font(.system(size: 18, weight: .semibold))
                Text(latin).font(.system(size: 13)).foregroundStyle(Ink.soft)
            }
        }
    }
}

extension DayNote.Tone {
    var colour: Color { self == .good ? Ink.good : self == .care ? Ink.bad : Ink.soft }
}

// MARK: 3. You

struct YouStep: View {
    let analysis: ChartAnalysis
    @Environment(\.tradition) private var words

    var body: some View {
        let chart = analysis.chart, library = Library.shared
        VStack(alignment: .leading, spacing: 12) {
            if let rising = chart.lagnaSign {
                big("Rising sign", words.sign(rising), words.signLatin(rising), Names.signs[rising])
                facts(library.sign(rising), Names.signLords[rising])
                PassageView(label: "When this sign rises", icon: "sunrise.fill", passage: library.risingText(rising))
            } else {
                Text("Add your birth time in Settings to find your rising sign.").font(.system(size: 16)).foregroundStyle(Ink.soft)
            }
            big("Moon sign", words.sign(chart.moonSign), words.signLatin(chart.moonSign), Names.signs[chart.moonSign]).padding(.top, 34)
            facts(library.sign(chart.moonSign), Names.signLords[chart.moonSign])
            PassageView(label: "When the Moon is here", graha: .moon, passage: library.moonText(chart.moonSign))

            let star = library.star(chart.nakshatra)
            big("Birth star", words.star(chart.nakshatra), words.starLatin(chart.nakshatra), "pada \(chart.pada) of 4").padding(.top, 34)
            Row3 {
                Fact(label: "Deity", value: star["deity"] ?? "")
                Fact(label: "Symbol", value: star["symbol"] ?? "")
                Fact(label: "Ruler", value: Names.dashaOrder[chart.nakshatra % 9].english)
            }
            Row3 {
                Fact(label: "Gana", value: star["gana"] ?? "")
                Fact(label: "Yoni", value: star["yoni"] ?? "")
                Fact(label: "Nadi", value: star["nadi"] ?? "")
            }
            .help("Used when two charts are matched. These three come from the common almanac list, not from a page that was opened.")
            PassageView(label: "Born under this star", icon: "star.fill", passage: library.starText(chart.nakshatra))
            if !chart.isMoonCertain {
                Text("Without a birth time, the Moon could also have been in another star that day. Treat this page as the likeliest answer.").font(.system(size: 14)).foregroundStyle(Ink.mild)
            }
        }
    }

    private func big(_ label: String, _ word: String, _ latin: String, _ english: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.system(size: 14, weight: .semibold)).foregroundStyle(Ink.soft)
            Word(word, 58)
            Text("\(latin), \(english)").font(.system(size: 17, weight: .medium)).foregroundStyle(Ink.soft)
        }
        .padding(.bottom, 8)
    }

    private func facts(_ sign: Row, _ lord: Graha) -> some View {
        Row3 {
            Fact(label: "Element", value: sign["element"] ?? "")
            Fact(label: "Nature", value: sign["mode"] ?? "")
            Fact(label: "Ruler", value: lord.english)
        }
    }
}

// MARK: 4. Planets

struct PlanetsStep: View {
    let analysis: ChartAnalysis
    let reading: DayReading
    @Binding var looking: Graha
    @Environment(\.tradition) private var words

    var body: some View {
        let at = analysis[looking]
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                ForEach(Graha.allCases, id: \.self) { one in
                    Button { withAnimation(.smooth(duration: 0.4)) { looking = one } } label: {
                        VStack(spacing: 8) {
                            SmallSphere(graha: one, size: 38).scaleEffect(looking == one ? 1.12 : 1)
                            Text(one.english).font(.system(size: 13, weight: .semibold)).foregroundStyle(looking == one ? Ink.words : Ink.soft)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 14)
                        .background(.white.opacity(looking == one ? 0.11 : 0), in: .rect(cornerRadius: 20, style: .continuous)).contentShape(.rect(cornerRadius: 20))
                    }
                    .buttonStyle(Press()).accessibilityAddTraits(looking == one ? .isSelected : [])
                }
            }
            .padding(.bottom, 22)
            HStack(alignment: .center, spacing: 30) {
                Sphere(looking).frame(width: 230, height: 230).id(looking).transition(.opacity)
                VStack(alignment: .leading, spacing: 8) {
                    Word(words.graha(looking), 54)
                    Text("\(looking.english) in \(Names.signs[at.sign])").font(.system(size: 26, weight: .bold))
                    Text("\(at.dignity.label)\(at.isRetrograde && looking.rawValue < 7 ? ", moving backward" : "")\(at.isCombust ? ", lost in the Sun's light" : "")").font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(at.dignity.tint)
                    Text(Library.stands(for: looking)).font(.system(size: 16)).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(.bottom, 18)
            Row3 {
                Fact(label: "Sign", value: degrees(at.degrees), word: words.sign(at.sign))
                Fact(label: "Star", value: "\(words.starLatin(at.nakshatra)), pada \(at.pada)", word: words.star(at.nakshatra))
                Fact(label: "Navamsa", value: at.isVargottama ? "Same sign, stronger" : Names.signs[at.navamsa], word: words.sign(at.navamsa))
            }
            if at.house > 0 {
                PassageView(label: "In your \(at.house.ordinal) house, \(HouseName.all[at.house - 1].title.lowercased())", graha: looking, passage: Library.shared.planet(looking, in: at.house))
            }
            if looking.rawValue >= 7 {
                Text("The books disagree about where Rahu and Ketu are strong. Their dignity here follows the Brihat Parashara Hora Shastra.").font(.system(size: 14)).foregroundStyle(Ink.soft)
            }
        }
    }

    private func degrees(_ value: Double) -> String {
        let minutes = Int(value * 60)
        return "\(minutes / 60)° \(String(format: "%02d", minutes % 60))′"
    }
}

extension Dignity {
    var tint: Color {
        switch self {
        case .exalted, .moolatrikona, .own: return Ink.good
        case .friend, .neutral: return Ink.words
        case .enemy: return Ink.mild
        case .debilitated: return Ink.bad
        }
    }
}

// MARK: 5. One house

struct HousePage: View {
    let analysis: ChartAnalysis
    let house: House
    let pick: (Int) -> Void
    let look: (Graha) -> Void
    @Environment(\.tradition) private var words

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            PetalWheel(houses: analysis.houses, picked: Binding(get: { house.number }, set: { if let n = $0, n != house.number { pick(n) } }))
                .environment(\.naadiStill, true).frame(height: 320).padding(.bottom, 26)
            Heading(word: house.name.native(words), title: "\(house.name.title). \(house.level.label).", line: house.name.covers, colour: house.colour)
            Row3 {
                Fact(label: "Sign", value: words.signLatin(house.sign), word: words.sign(house.sign))
                Fact(label: "Ruler", value: "\(house.lord.english), in house \(house.lordHouse)", word: words.graha(house.lord))
            }
            if house.occupants.isEmpty {
                Text("No planet sits here, which is normal. Nine planets can't fill twelve houses, so its ruler speaks for it.").font(.system(size: 16)).foregroundStyle(Ink.soft).padding(.vertical, 8)
            }
            ForEach(house.occupants, id: \.self) { one in
                Button { look(one) } label: { PassageView(label: "\(one.english) sits here", graha: one, colour: house.colour, passage: Library.shared.planet(one, in: house.number)) }.buttonStyle(Press()).help("Open \(one.english)")
            }
            PassageView(label: "Its ruler, \(house.lord.english), sits in house \(house.lordHouse)", icon: "arrow.turn.down.right", colour: house.colour, passage: Library.shared.ruler(of: house.number, in: house.lordHouse))
            Section2("Why “\(house.level.label.lowercased())”")
            VStack(alignment: .leading, spacing: 12) {
                ForEach(house.reasons, id: \.self) { reason in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Image(systemName: reason.points > 0 ? "plus.circle.fill" : "minus.circle.fill").foregroundStyle(reason.points > 0 ? Ink.good : Ink.bad)
                        Text(reason.text).font(.system(size: 16))
                    }
                }
                if house.reasons.isEmpty { Text("Nothing pushes it either way.").font(.system(size: 16)) }
                Text("The rules are from the books. Adding them up is this app's own simple tally, and no book gives a house a score.").font(.system(size: 13)).foregroundStyle(Ink.soft).padding(.top, 6)
            }
        }
    }
}

// MARK: 6. Combinations

struct CombinationsStep: View {
    let analysis: ChartAnalysis

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(analysis.combinations) { one in
                if let found = Library.shared.combination(one.key) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .center) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(found.name).font(.system(size: 22, weight: .bold))
                                Text(one.rule).font(.system(size: 15, weight: .medium)).foregroundStyle(one.isHelpful ? Ink.good : Ink.mild).fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 12)
                            HStack(spacing: 6) { ForEach(one.grahas, id: \.self) { SmallSphere(graha: $0, size: 28) } }
                        }
                        Text(found.passage.text).font(.system(size: 17)).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                        Text(found.passage.source).font(.system(size: 12, weight: .medium)).foregroundStyle(Ink.soft)
                    }
                    .padding(24).frame(maxWidth: .infinity, alignment: .leading).background(Ink.wash, in: .rect(cornerRadius: 26, style: .continuous))
                }
            }
            Text("The old texts speak of kings and ministers. Read them as praise in the style of their time. \(analysis.countsFromMoon ? "Patterns that need a rising sign can't be checked without a birth time." : "Out of the 34 patterns this app checks, only the ones above are in your chart.")")
                .font(.system(size: 16)).foregroundStyle(Ink.soft).padding(.top, 14).fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: 7. Life periods

struct LifeStep: View {
    let chart: BirthChart
    let periods: [LifePeriod]
    let now: Date
    @Environment(\.tradition) private var words

    var body: some View {
        let analysis = ChartAnalysis(chart), here = periods.first { $0.window.contains(now) } ?? periods[0], parts = chart.parts(at: now)
        VStack(alignment: .leading, spacing: 12) {
            LifeRing(periods: periods, now: now).frame(height: 420).padding(.bottom, 30)
            Heading(word: words == .tamil ? "தசை" : "दशा", title: "\(here.lord.english) has the floor.", line: "Nine planets take turns over 120 years. Your birth star decides who starts.")
            if let texts = Library.shared.period(here.lord) {
                let at = analysis[here.lord]
                Text(at.dignity == .exalted || at.dignity == .own || at.dignity == .moolatrikona || at.house == 1 ? "\(here.lord.english) is strongly placed in your chart, which is the first case below."
                     : [6, 8, 12].contains(at.house) || at.dignity == .debilitated || at.dignity == .enemy ? "\(here.lord.english) is \([6, 8, 12].contains(at.house) ? "in house \(at.house)" : "weak by sign") in your chart, which is the second case below."
                     : "In your chart \(here.lord.english) is in between, so expect some of both.")
                    .font(.system(size: 17)).padding(.bottom, 8)
                PassageView(label: "When \(here.lord.english) is well placed", icon: "sun.max.fill", colour: Ink.good, passage: texts.strong)
                PassageView(label: "When it is not", icon: "cloud.fill", colour: Ink.mild, passage: texts.weak)
            }
            Section2("Inside this period")
            VStack(spacing: 0) {
                ForEach(parts, id: \.window.start) { part in
                    let live = part.window.contains(now)
                    HStack(spacing: 14) {
                        SmallSphere(graha: part.lord, size: 26)
                        Text(part.lord.english).font(.system(size: 17, weight: live ? .bold : .medium)).frame(width: 90, alignment: .leading)
                        ZStack(alignment: .leading) {
                            Capsule().fill(.white.opacity(0.08))
                            GeometryReader { geo in
                                let done = min(max(now.timeIntervalSince(part.window.start) / part.window.end.timeIntervalSince(part.window.start), 0), 1)
                                Capsule().fill(Color(part.lord.colour).opacity(live ? 1 : 0.4)).frame(width: geo.size.width * done)
                            }
                        }
                        .frame(height: 6)
                        Text("\(part.window.start.formatted(.dateTime.month(.abbreviated).year())) to \(part.window.end.formatted(.dateTime.month(.abbreviated).year()))")
                            .font(.system(size: 14)).foregroundStyle(live ? Ink.words : Ink.soft).monospacedDigit().frame(width: 170, alignment: .trailing)
                    }
                    .frame(height: 46).opacity(part.window.end < now ? 0.55 : 1)
                }
            }
            Section2("All nine")
            VStack(spacing: 0) {
                ForEach(periods) { one in
                    HStack(spacing: 14) {
                        SmallSphere(graha: one.lord, size: 26)
                        Text(one.lord.english).font(.system(size: 17, weight: one == here ? .bold : .medium))
                        Spacer()
                        Text("Age \(Int(one.ageFrom)) to \(Int(one.ageTo))").font(.system(size: 14)).foregroundStyle(Ink.soft)
                        Text("\(one.window.start.formatted(.dateTime.year())) to \(one.window.end.formatted(.dateTime.year()))").font(.system(size: 14)).monospacedDigit().frame(width: 110, alignment: .trailing)
                    }
                    .frame(height: 46).opacity(one.window.end < now ? 0.55 : 1)
                }
            }
        }
    }
}

// MARK: 8. The sky now

struct NowStep: View {
    let reading: DayReading

    var body: some View {
        let slow: [Graha] = [.saturn, .jupiter, .rahu, .ketu], saturn = reading.transits.first { $0.graha == .saturn }!
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 28) {
                Sphere(.saturn).frame(width: 210, height: 210)
                VStack(alignment: .leading, spacing: 8) {
                    Text([12, 1, 2].contains(saturn.house) ? "You are in Sade Sati." : saturn.house == 8 ? "Saturn is eighth from your Moon." : "You are not in Sade Sati.").font(.system(size: 28, weight: .bold)).fixedSize(horizontal: false, vertical: true)
                    Text("Sade Sati is the seven and a half years Saturn spends beside your Moon: the sign before it, its own, and the one after.").font(.system(size: 16)).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.bottom, 14)
            if let passage = Self.saturn[saturn.house] {
                PassageView(label: "Saturn in house \(saturn.house) from your Moon", graha: .saturn, passage: passage)
            }
            ForEach(slow, id: \.self) { one in
                let at = reading.transits.first { $0.graha == one }!, well = Library.passesWell(one, at.house)
                HStack(spacing: 16) {
                    SmallSphere(graha: one, size: 40)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(one.english) in \(Names.signs[at.sign])").font(.system(size: 18, weight: .semibold))
                        Text("The \(at.house.ordinal) from your Moon, \(HouseName.all[at.house - 1].title.lowercased())").font(.system(size: 14)).foregroundStyle(Ink.soft)
                    }
                    Spacer()
                    Text(well ? "A good passage" : "Go gently").font(.system(size: 15, weight: .semibold)).foregroundStyle(well ? Ink.good : Ink.mild)
                }
                .padding(20).background(Ink.wash, in: .rect(cornerRadius: 24, style: .continuous))
            }
            Text("Good houses for each planet are from Phaladeepika 26.2 to 26.8. The books themselves don't use the name Sade Sati, as far as we could find.")
                .font(.system(size: 13)).foregroundStyle(Ink.soft).padding(.top, 8).fixedSize(horizontal: false, vertical: true)
        }
    }

    static let saturn: [Int: Passage] = [
        12: Passage(text: "Loss of money through rivals, tiring and fruitless work, and strain in the family.", source: "Phaladeepika 26.23", isTrimmed: true),
        1: Passage(text: "A testing time in which old duties press heavily.", source: "Phaladeepika 26.22", isChecked: false, isTrimmed: true),
        2: Passage(text: "Worry over money and over children.", source: "Phaladeepika 26.22", isTrimmed: true),
    ]
}

// MARK: 9. Lal Kitab

struct LalKitabStep: View {
    let analysis: ChartAnalysis

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Lal Kitab is a set of Urdu books printed in Punjab between 1939 and 1952. It keeps the planets but drops the signs: house one is always Aries, and small everyday deeds mostly take the place of rituals and gems.")
                .font(.system(size: 17)).lineSpacing(3).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true).padding(.bottom, 18)
            if analysis.countsFromMoon {
                Text("It needs a rising sign, so it can't be read without your birth time.").font(.system(size: 18, weight: .semibold))
            } else {
                ForEach(analysis.placements) { one in
                    PassageView(label: "\(one.graha.english) in house \(one.house)", graha: one.graha, passage: Library.shared.lalKitab(one.graha, in: one.house))
                }
                Text("The leaf marks the small deed the tradition suggests. Only harmless ones are shown. These lines follow a modern English version, which was not compared with the Urdu books.").font(.system(size: 14)).foregroundStyle(Ink.soft).padding(.top, 8)
            }
        }
    }
}

// MARK: 10. Sources

struct SourcesStep: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Self.books, id: \.0) { book in
                Link(destination: URL(string: book.3)!) {
                    HStack(alignment: .top, spacing: 16) {
                        Image(systemName: "book.closed.fill").font(.system(size: 18)).frame(width: 26).padding(.top, 2)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(book.0).font(.system(size: 18, weight: .semibold))
                            Text(book.1).font(.system(size: 14)).foregroundStyle(Ink.soft)
                            Text(book.2).font(.system(size: 14)).foregroundStyle(Ink.accent)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "arrow.up.right").font(.system(size: 12, weight: .bold)).foregroundStyle(Ink.soft)
                    }
                    .multilineTextAlignment(.leading).padding(20).background(Ink.wash, in: .rect(cornerRadius: 24, style: .continuous)).contentShape(.rect(cornerRadius: 24))
                }
                .buttonStyle(Press())
            }
            Section2("How the words were made")
            points(["Each line is a short paraphrase of a verse, written for this app. Nothing is made up by an AI while you read.",
                    "The English translations were read, not the Sanskrit, and from scans that have errors."])
            Section2("What was left out")
            points(["Lines about death, lifespan, illness, caste, sex, crime and a partner's character. Wherever that happened, the source line says “part left out”.",
                    "Gems, paid rituals and health remedies.",
                    "Saravali. No readable English copy could be opened."])
            Section2("Where the books disagree")
            points(["Gajakesari: Phaladeepika asks only for Jupiter in an angle from the Moon, and this app follows it. Parashara adds more conditions.",
                    "Kemadruma: Parashara cancels it more easily than Phaladeepika.",
                    "Rahu and Ketu: their strong and weak signs differ from book to book.",
                    "Kala Sarpa: much feared today, but not found in any of the old books read here."])
        }
    }

    private func points(_ list: [String]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(list, id: \.self) { Text($0).font(.system(size: 17)).lineSpacing(3).fixedSize(horizontal: false, vertical: true) }
        }
    }

    static let books: [(String, String, String, String)] = [
        ("Phaladeepika", "Mantreswara. Translated by V. Subrahmanya Sastri, 1950", "Planets in houses, combinations, rising signs, transits", "https://archive.org/details/Phaladeepika2ndEd.1950ByVSubrahmanyaSastri"),
        ("Brihat Parashara Hora Shastra", "English text after R. Santhanam", "House rulers, life periods, dignities", "https://archive.org/details/ParasharaHoraSastra"),
        ("Brihat Jataka", "Varahamihira, 6th century. Translated by V. Subrahmanya Sastri, and N. Chidambaram Iyer, 1885", "Birth stars, Moon signs, planetary friendships", "https://archive.org/details/BrihatJataka2ndEd.ByVSubrahmanyaSastri"),
        ("Brihat Samhita", "Varahamihira. Translated by N. Chidambaram Iyer, 1884", "Deities of the stars", "https://archive.org/details/b29353130"),
        ("Jataka Parijata", "Vaidyanatha. Translated by V. Subrahmanya Sastri", "Second opinions on combinations", "https://archive.org/details/JatakaParijataVolIOfIIByVSubrahmanyaSastri"),
        ("Lal Kitab", "Five Urdu books, 1939 to 1952, usually credited to Roop Chand Joshi. Read in AstroSage's English version", "The Lal Kitab chapter", "https://en.wikipedia.org/wiki/Lal_Kitab"),
        ("Surya Siddhanta", "Translated by E. Burgess", "How near the Sun hides a planet", "https://archive.org/details/dli.bengal.10689.17955"),
        ("Day tables", "TTD Tirukanitha Panchangam 2022, Muhurta Chintamani and Drik Panchang, all read through open copies", "Amirtha yogam, soolam, nokku, Choghadiya, Siddhi yogas", "https://github.com/saitec/naadi-notch/blob/main/docs/sources.md"),
        ("Swiss Ephemeris", "Astrodienst, built on NASA JPL data", "Every position in this app", "https://www.astro.com/swisseph/"),
    ]
}
