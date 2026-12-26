//
//  ReportChapters.swift
//  NaadiUI
//
//  The chapters of the in-depth report, in the order they scroll by. Each says
//  what it found first, shows it, and only then quotes the books.
//

import NaadiKit
import SwiftUI

// MARK: 1. You in three

struct YouChapter: View {
    let analysis: ChartAnalysis
    @Environment(\.tradition) private var words

    var body: some View {
        let chart = analysis.chart, library = Library.shared, star = library.star(chart.nakshatra)
        VStack(alignment: .leading, spacing: 18) {
            Heading(title: "You, in three words.", line: "What was rising in the east, where the Moon was, and which star it was beside. People ask for these before anything else.")
            if let rising = chart.lagnaSign {
                part(words.sign(rising), "Rising sign", library.sign(rising), Names.signLords[rising], library.risingText(rising)) { Horizon(degrees: chart.ascendant!.truncatingRemainder(dividingBy: 30)) }
            } else {
                Label("Add your birth time in Settings to find your rising sign.", systemImage: "clock.badge.questionmark").font(.system(size: 17)).panel()
            }
            part(words.sign(chart.moonSign), "Moon sign", library.sign(chart.moonSign), Names.signLords[chart.moonSign], library.moonText(chart.moonSign)) {
                Sphere(elongation: (chart.longitudes[.moon]! - chart.longitudes[.sun]! + 360).truncatingRemainder(dividingBy: 360), stars: false).padding(-20)
            }
            VStack(alignment: .leading, spacing: 22) {
                HStack(spacing: 30) {
                    Arrive { StarRing(star: chart.nakshatra, pada: chart.pada, progress: $0) }.frame(width: 190, height: 190)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Birth star").font(.system(size: 15, weight: .semibold)).foregroundStyle(Ink.soft)
                        Word(words.star(chart.nakshatra), 64)
                        Text("Number \(chart.nakshatra + 1) of 27, quarter \(chart.pada) of 4").font(.system(size: 16, weight: .medium)).foregroundStyle(Ink.soft)
                    }
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .topLeading), count: 3), spacing: 18) {
                    Fact(label: "Deity", value: star["deity"] ?? "")
                    Fact(label: "Symbol", value: star["symbol"] ?? "")
                    Fact(label: "Ruler", value: Names.dashaOrder[chart.nakshatra % 9].english)
                    Fact(label: "Temper", value: star["gana"] ?? "")
                    Fact(label: "Animal", value: star["yoni"] ?? "")
                    Fact(label: "Constitution", value: star["nadi"] ?? "")
                }
                .help("Temper, animal and constitution are used when two charts are matched. They come from the common almanac list, not from a page that was opened.")
                PassageView(label: "Born under this star", icon: "star.fill", bare: true, passage: library.starText(chart.nakshatra))
                if !chart.isMoonCertain { Text("Without a birth time the Moon could also have been in another star that day. This is the likeliest answer.").font(.system(size: 14)).foregroundStyle(Ink.mild) }
            }
            .panel().rises()
        }
    }

    private func part(_ word: String, _ label: String, _ sign: Row, _ lord: Graha, _ passage: Passage?, @ViewBuilder picture: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(spacing: 30) {
                picture().frame(width: 190, height: 190)
                VStack(alignment: .leading, spacing: 4) {
                    Text(label).font(.system(size: 15, weight: .semibold)).foregroundStyle(Ink.soft)
                    Word(word, 64)
                    HStack(spacing: 8) {
                        SmallSphere(graha: lord, size: 20)
                        Text([sign["element"], sign["mode"], "ruled by \(lord.rawValue < 2 ? "the " : "")\(lord.english)"].compactMap { $0 }.enumerated().map { $0 == 0 ? $1 : $1.lowercased().replacingOccurrences(of: lord.english.lowercased(), with: lord.english) }.joined(separator: ", ")).font(.system(size: 16, weight: .medium)).foregroundStyle(Ink.soft)
                    }
                }
            }
            PassageView(label: label == "Moon sign" ? "When the Moon is here" : "When this sign rises", icon: label == "Moon sign" ? "moon.fill" : "sunrise.fill", bare: true, passage: passage)
        }
        .panel().rises()
    }
}

/// The eastern horizon, and how much of the rising sign had come up.
private struct Horizon: View {
    let degrees: Double
    var body: some View {
        Arrive { progress in
            ZStack {
                Circle().trim(from: 0.5, to: 1).stroke(Ink.line, lineWidth: 1)
                Circle().trim(from: 0.5, to: 0.5 + degrees / 60 * progress).stroke(Color(nsColor: .systemOrange), style: StrokeStyle(lineWidth: 10, lineCap: .round))
                Capsule().fill(.white.opacity(0.8)).frame(height: 2)
                VStack(spacing: 0) {
                    Text("\(Int(degrees))°").font(.system(size: 38, weight: .bold)).monospacedDigit()
                    Text("risen").font(.system(size: 13)).foregroundStyle(Ink.soft)
                }
                .offset(y: -36)
                Text("East").font(.system(size: 13, weight: .medium)).foregroundStyle(Ink.soft).offset(x: -62, y: 16)
            }
            .padding(8).offset(y: 30)
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("\(Int(degrees)) of 30 degrees had risen")
    }
}

/// Twenty-seven stars, one lit, its four quarters round the rim.
private struct StarRing: View {
    let star: Int
    let pada: Int
    let progress: Double
    var body: some View {
        ZStack {
            ForEach(0..<27, id: \.self) { i in
                let a = Double(i - star) / 27 * 2 * .pi * progress - .pi / 2, on = i == star
                Circle().fill(on ? .white : Ink.line).frame(width: on ? 18 : 6).bloom(.white, on ? 10 : 0, on ? 1 : 0).offset(x: cos(a) * 84, y: sin(a) * 84)
            }
            VStack(spacing: 6) {
                Text("\(star + 1)").font(.system(size: 46, weight: .bold)).monospacedDigit()
                HStack(spacing: 5) { ForEach(1...4, id: \.self) { Capsule().fill($0 == pada ? Color.white : Ink.line).frame(width: 14, height: 5) } }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: 2. The chart

struct ChartChapter: View {
    let analysis: ChartAnalysis
    @State private var division = 1
    @State private var looking: Graha?
    @Environment(\.tradition) private var words
    @Environment(\.chartStyle) private var style

    private func rising(_ parts: Int) -> Int { Varga.sign(analysis.chart.ascendant ?? analysis.chart.longitudes[.moon]!, parts) }
    private func places(_ parts: Int) -> [(Graha, Int)] { analysis.placements.map { ($0.graha, Varga.sign($0.longitude, parts)) } }

    var body: some View {
        let varga = Varga.all.first { $0.parts == division }!
        let kept = analysis.placements.filter(\.isVargottama).map(\.graha.english)
        VStack(alignment: .leading, spacing: 0) {
            Heading(title: "One sky, sixteen charts.", line: "Every sign can be cut finer: into two, three, nine, sixty. Each cut makes another chart, and the old books read one part of life from each.")
            HStack(alignment: .center, spacing: 40) {
                KundliChart(style: style, first: rising(division), hasLagna: !analysis.countsFromMoon, places: places(division), looking: $looking)
                    .frame(maxWidth: 440).id(division).transition(.blurReplace)
                VStack(alignment: .leading, spacing: 8) {
                    Text(division == 1 ? "Birth chart" : varga.name).font(.system(size: 32, weight: .bold)).tracking(-0.5)
                    Text(varga.about).font(.system(size: 18)).foregroundStyle(Ink.soft)
                    Text(looking.map { graha in "\(graha.english) in \(Names.signsEnglish[places(division).first { $0.0 == graha }!.1])" } ?? (division == 1 ? "Point at a planet." : "Each sign cut into \(division)."))
                        .font(.system(size: 16, weight: .medium)).padding(.top, 12)
                    if analysis.countsFromMoon { Text("Counted from the Moon, because the birth time is unknown.").font(.system(size: 14)).foregroundStyle(Ink.mild) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .rises()
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 10)], spacing: 10) {
                ForEach(Varga.all) { one in
                    Button { withAnimation(.smooth(duration: 0.35)) { (division, looking) = (one.parts, nil) } } label: {
                        VStack(spacing: 8) {
                            MiniChart(first: rising(one.parts), places: places(one.parts)).frame(width: 60, height: 60)
                            Text(one.name).font(.system(size: 11, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
                        }
                        .padding(.vertical, 12).padding(.horizontal, 6).frame(maxWidth: .infinity)
                        .background(one.parts == division ? AnyShapeStyle(Color.accentColor.opacity(0.35)) : AnyShapeStyle(.quaternary.opacity(0.5)), in: .rect(cornerRadius: 18, style: .continuous)).contentShape(.rect(cornerRadius: 18))
                    }
                    .buttonStyle(Press()).help(one.about).accessibilityAddTraits(one.parts == division ? .isSelected : [])
                }
            }
            .padding(.top, 36).rises()
            if !kept.isEmpty {
                Text("\(kept.formatted(.list(type: .and))) \(kept.count == 1 ? "keeps" : "keep") the same sign in the birth chart and the ninth cut. That counts as strength.").font(.system(size: 17)).padding(.top, 26)
            }
            Small("The sixteen cuts follow chapter 6 of the Brihat Parashara Hora Shastra. The finest ones move with every few seconds of birth time, so trust them only as far as you trust the clock.")
        }
    }
}

/// Sixteen squares and nine dots, enough to tell one chart from another.
private struct MiniChart: View {
    let first: Int
    let places: [(Graha, Int)]
    var body: some View {
        Canvas { context, size in
            let cell = size.width / 4
            for sign in 0..<12 {
                let (c, r) = KundliChart.cells[sign], box = CGRect(x: CGFloat(c) * cell, y: CGFloat(r) * cell, width: cell, height: cell).insetBy(dx: 1, dy: 1)
                context.fill(Path(roundedRect: box, cornerRadius: 3), with: .color(.white.opacity(sign == first ? 0.34 : 0.10)))
                for (i, one) in places.filter({ $0.1 == sign }).enumerated() {
                    let d = cell * 0.27
                    context.fill(Path(ellipseIn: CGRect(x: box.minX + 1.5 + CGFloat(i % 3) * (d + 0.6), y: box.minY + 1.5 + CGFloat(i / 3) * (d + 0.6), width: d, height: d)), with: .color(one.0.tint))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: 3. The day of birth

struct BirthdayChapter: View {
    let chart: BirthChart
    let ayanamsa: Ayanamsa
    @State private var day: Panchang?
    @Environment(\.tradition) private var words

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let day {
                let at = chart.details.timeKnown ? chart.details.instant() : day.sunrise, clock = Clock(day)
                Heading(title: "It was a \(Tradition.english.weekday(day.weekday)).", line: "Hindu days begin at sunrise. This is how the almanac described yours.")
                VStack(spacing: 26) {
                    Arrive { DayArc(day: day, at: chart.details.timeKnown ? at : nil, progress: $0) }.frame(height: 210)
                    HStack {
                        Fact(label: "Sunrise", value: clock.time(day.sunrise)); if chart.details.timeKnown { Fact(label: "You", value: clock.time(at)) }
                        Fact(label: "Sunset", value: clock.time(day.sunset)); Fact(label: "Season", value: day.lunar.ritu)
                    }
                }
                .panel(28).rises()
                HStack(spacing: 12) { ForEach(limbs(day, at), id: \.name) { limb($0) } }.rises()
                Grid(horizontalSpacing: 18, verticalSpacing: 18) {
                    GridRow {
                        calendar("Tamil calendar", day.tamil.map { "\($0.monthLatin) \($0.day)" } ?? "", day.tamil.map { "\($0.yearLatin) year. Follows the Sun." } ?? "", "sun.max.fill", .sun)
                        calendar("Hindi calendar", day.lunar.purnimantaName, "Vikram \(String(day.lunar.vikram)), Shaka \(String(day.lunar.shaka)). Follows the Moon.", "moon.fill", .moon)
                    }
                }
                .rises()
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(day.notes(words, at: at)) { note in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Circle().fill(note.tone.colour).frame(width: 9, height: 9)
                            Text(note.word.replacingOccurrences(of: " today", with: "")).font(.system(size: 17, weight: .semibold))
                            Text(note.why + ".").font(.system(size: 15)).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                    }
                }
                .panel().rises()
                if !chart.details.timeKnown { Small("Your birth time is unknown, so this is the almanac at sunrise.") }
            }
        }
        .onAppear {
            day = chart.details.timeKnown ? try? Panchang.containing(chart.details.instant(), at: chart.details.place, ayanamsa: ayanamsa) : try? Panchang(on: chart.details.instant(), at: chart.details.place, ayanamsa: ayanamsa)
        }
    }

    private struct Limb { let name: String, word: String, part: Double, colour: Color }

    private func limbs(_ p: Panchang, _ at: Date) -> [Limb] {
        func one(_ name: String, _ spans: [Span], _ word: (Int) -> String, _ colour: Color) -> Limb {
            let span = Panchang.current(spans, at: at)
            return Limb(name: name, word: word(span.index), part: at.timeIntervalSince(span.start) / span.end.timeIntervalSince(span.start), colour: colour)
        }
        return [one("Moon day", p.tithis, { "\(words.pakshaLatin($0)), \(words.isPlain ? words.tithiLatin($0).lowercased() : words.tithiLatin($0))" }, Color(nsColor: .systemYellow)), one("Star", p.nakshatras, words.starLatin, Color(nsColor: .systemTeal)),
                one("Yoga", p.yogas, { Names.yogas[$0] }, Color(nsColor: .systemIndigo)), one("Karana", p.karanas, Names.karana, Color(nsColor: .systemPink))]
    }

    private func limb(_ limb: Limb) -> some View {
        VStack(spacing: 14) {
            Arrive { RingGauge(value: limb.part * $0, colour: limb.colour, size: 92, line: 9) { Text("\(Int(min(max(limb.part, 0), 1) * 100))%").font(.system(size: 19, weight: .bold)).monospacedDigit() } }
            VStack(spacing: 2) {
                Text(limb.word).font(.system(size: 15, weight: .semibold)).multilineTextAlignment(.center).lineLimit(2, reservesSpace: true).minimumScaleFactor(0.8)
                Text(limb.name).font(.system(size: 13)).foregroundStyle(Ink.soft)
            }
        }
        .frame(maxWidth: .infinity).panel(16).help("How far through it you were born")
    }

    private func calendar(_ title: String, _ date: String, _ line: String, _ icon: String, _ graha: Graha) -> some View {
        HStack(spacing: 18) {
            SmallSphere(graha: graha, size: 54)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 13, weight: .medium)).foregroundStyle(Ink.soft)
                Text(date).font(.system(size: 24, weight: .bold))
                Text(line).font(.system(size: 14)).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .panel(20)
    }
}

/// Sunrise to sunrise, the Sun's height through it, and the minute you arrived.
private struct DayArc: View {
    let day: Panchang
    let at: Date?
    let progress: Double

    var body: some View {
        GeometryReader { geo in
            let whole = day.nextSunrise.timeIntervalSince(day.sunrise), set = day.sunset.timeIntervalSince(day.sunrise) / whole, middle = geo.size.height * 0.62
            let y = { (x: Double) -> CGFloat in x < set ? middle - sin(x / set * .pi) * middle * 0.86 : middle + sin((x - set) / (1 - set) * .pi) * geo.size.height * 0.30 }
            ZStack(alignment: .topLeading) {
                Path { p in p.move(to: CGPoint(x: 0, y: middle)); p.addLine(to: CGPoint(x: geo.size.width, y: middle)) }.stroke(Ink.line, lineWidth: 1)
                Path { p in p.addLines((0...100).map { CGPoint(x: geo.size.width * set * Double($0) / 100, y: y(set * Double($0) / 100)) }) }.trim(from: 0, to: progress).stroke(Color(nsColor: .systemYellow), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                Path { p in p.addLines((0...100).map { let x = set + (1 - set) * Double($0) / 100; return CGPoint(x: geo.size.width * x, y: y(x)) }) }.trim(from: 0, to: progress).stroke(Color(nsColor: .systemIndigo), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                if let at {
                    let x = min(max(at.timeIntervalSince(day.sunrise) / whole, 0), 1), up = x < set
                    SmallSphere(graha: up ? .sun : .moon, size: 46).position(x: geo.size.width * x, y: y(x)).opacity(progress)
                    Text("You").font(.system(size: 14, weight: .bold)).position(x: geo.size.width * x, y: y(x) + (up ? 38 : -38)).opacity(progress)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

extension DayNote.Tone {
    var colour: Color { self == .good ? Ink.good : self == .care ? Ink.bad : Ink.soft }
}

// MARK: 4. Planets

struct PlanetsChapter: View {
    let analysis: ChartAnalysis
    let depth: Depth?
    @Environment(\.tradition) private var words

    /// The Moon in the light it had at birth.
    private var elongation: Double { (analysis.chart.longitudes[.moon]! - analysis.chart.longitudes[.sun]! + 360).truncatingRemainder(dividingBy: 360) }

    var body: some View {
        let strong = analysis.placements.prefix(7).filter { [.exalted, .moolatrikona, .own].contains($0.dignity) }.map { ($0.graha.rawValue < 2 ? "the " : "") + $0.graha.english }
        VStack(alignment: .leading, spacing: 26) {
            Heading(title: strong.isEmpty ? "Nine planets, up close." : "At home: \(strong.formatted(.list(type: .and))).",
                    line: "Nine lights and points, each with its place that minute. The wider the shape beside it, the stronger it stands.")
            ForEach(Graha.allCases, id: \.self) { graha in planet(analysis[graha]) }
            Small("Height is the exact old measure of distance from a planet's highest point; so is direction. The books disagree about where Rahu and Ketu are strong, so theirs follows Parashara and gets no shape.")
        }
    }

    private func planet(_ at: Placement) -> some View {
        let graha = at.graha, flip = graha.rawValue % 2 == 1
        return VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 24) {
                if !flip { Sphere(graha, elongation: elongation).frame(width: 250, height: 250) }
                VStack(alignment: .leading, spacing: 6) {
                    Word(words.graha(graha), 62)
                    Text("in \(Names.signsEnglish[at.sign])").font(.system(size: 24, weight: .semibold))
                    Text("\(at.dignity.label)\(at.isRetrograde && graha.rawValue < 7 ? ", moving backward" : "")\(at.isCombust ? ", lost in the Sun's light" : "")").font(.system(size: 16, weight: .semibold)).foregroundStyle(at.dignity.tint)
                    Text(Library.stands(for: graha)).font(.system(size: 15)).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true).padding(.top, 4)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let measures = depth?.measures[graha] { Arrive { Radar(measures: measures, colour: graha.tint, progress: $0) }.frame(width: 260, height: 230) }
                if flip { Sphere(graha, elongation: elongation).frame(width: 250, height: 250) }
            }
            HStack {
                Fact(label: "Exactly", value: degrees(at.degrees))
                Fact(label: "Beside", value: "\(words.starLatin(at.nakshatra)), quarter \(at.pada)")
                if at.house > 0 { Fact(label: "House", value: "\(at.house), \(HouseName.all[at.house - 1].short.lowercased())") }
                Fact(label: "Ninth cut", value: at.isVargottama ? "Same sign" : Names.signsEnglish[at.navamsa])
            }
            if at.house > 0 { PassageView(label: "In your \(at.house.ordinal) house", icon: HouseName.all[at.house - 1].icon, colour: graha.tint, bare: true, passage: Library.shared.planet(graha, in: at.house)) }
        }
        .panel(28).rises()
    }

    private func degrees(_ value: Double) -> String { "\(Int(value))° \(String(format: "%02d", Int(value * 60) % 60))′" }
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

// MARK: 5. Strength

struct StrengthChapter: View {
    let analysis: ChartAnalysis
    let depth: Depth

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if depth.points.isEmpty {
                Heading(title: "Strength needs a birth time.", line: "This count starts from the rising sign. Add your birth time in Settings and it fills in.")
            } else {
                let by = (0..<12).map { depth.total[(analysis.first + $0) % 12] }, best = by.indices.max { by[$0] < by[$1] }!, least = by.indices.min { by[$0] < by[$1] }!
                Heading(title: "Most support falls on \(HouseName.all[best].title.lowercased()).", line: "Seven planets and the rising sign each give every house a yes or a no. A chart always holds 337 yeses. What differs is where they fall. The dotted line is the average, 28.")
                Arrive { TotalBars(depth: depth, first: analysis.first, progress: $0) }.frame(height: 300).panel().rises()
                HStack(spacing: 18) {
                    end("Most points", best, by[best], Ink.good); end("Fewest points", least, by[least], Ink.mild)
                }
                .padding(.top, 18).rises()
                Section2("Who gives what", "The brighter the square, the more points that planet has there.")
                Arrive { PointsGrid(depth: depth, first: analysis.first, progress: $0) }.panel().rises()
                Small("Ashtakavarga, from chapter 9 of the Brihat Jataka. Other books shift a few points of the Moon and Venus.")
            }
            Section2("Fire, earth, air and water", "Where the nine fall among the four elements.")
            HStack(alignment: .bottom, spacing: 14) {
                ForEach(0..<4, id: \.self) { i in
                    let colour = [Color(nsColor: .systemRed), Color(nsColor: .systemBrown), Color(nsColor: .systemMint), Color(nsColor: .systemBlue)][i]
                    VStack(spacing: 12) {
                        VStack(spacing: 6) { ForEach(depth.elements[i], id: \.self) { SmallSphere(graha: $0, size: 34).help($0.english) } }.frame(maxWidth: .infinity, minHeight: 60, alignment: .bottom).padding(.vertical, 16)
                            .background(colour.opacity(0.24), in: .rect(cornerRadius: 22, style: .continuous))
                        Text("\(["Fire", "Earth", "Air", "Water"][i])  \(depth.elements[i].count)").font(.system(size: 16, weight: .semibold)).monospacedDigit()
                    }
                }
            }
            .panel().rises()
        }
    }

    private func end(_ label: String, _ house: Int, _ points: Int, _ colour: Color) -> some View {
        HStack(spacing: 16) {
            Image(systemName: HouseName.all[house].icon).font(.system(size: 22, weight: .semibold)).foregroundStyle(colour).frame(width: 34)
            VStack(alignment: .leading, spacing: 2) { Text(label).font(.system(size: 13, weight: .medium)).foregroundStyle(Ink.soft); Text(HouseName.all[house].title).font(.system(size: 20, weight: .bold)) }
            Spacer(); Text("\(points)").font(.system(size: 34, weight: .bold)).monospacedDigit().foregroundStyle(colour)
        }
        .panel(20)
    }
}

// MARK: 6. Relations

struct RelationsChapter: View {
    let analysis: ChartAnalysis
    let depth: Depth

    var body: some View {
        let seven = Array(Graha.allCases.prefix(7)), liked = seven.max { a, b in love(a) < love(b) }!
        VStack(alignment: .leading, spacing: 0) {
            Heading(title: "\(liked.english) has the most friends here.", line: "A line is a look across the chart, a dotted one a shared sign. The colour is what the first thinks of the second. Point at one to follow it.")
            Arrive { GlanceWeb(analysis: analysis, depth: depth, progress: $0) }.frame(height: 520).rises()
            HStack(spacing: 18) {
                ForEach([Regard.great, .friend, .neutral, .rival, .bitter], id: \.self) { one in HStack(spacing: 7) { Circle().fill(one.tint).frame(width: 10, height: 10); Text(one.label).font(.system(size: 13, weight: .medium)) } }
            }
            .frame(maxWidth: .infinity).padding(.top, 10)
            Section2("Everyone about everyone", "Each row is one planet's opinion of the others. It isn't always returned.")
            RegardGrid(depth: depth).panel().rises()
            Section2("Who speaks for whom", "The seven by how far each had travelled through its sign. The furthest speaks for you.")
            VStack(spacing: 14) {
                ForEach(depth.roles, id: \.graha) { role in
                    HStack(spacing: 16) {
                        Text(role.name).font(.system(size: 15, weight: .semibold)).frame(width: 170, alignment: .leading)
                        Arrive { progress in
                            GeometryReader { geo in
                                Capsule().fill(.white.opacity(0.09)).frame(height: 6).frame(maxHeight: .infinity)
                                Capsule().fill(role.graha.tint).frame(width: geo.size.width * role.degrees / 30 * progress, height: 6).frame(maxHeight: .infinity)
                                SmallSphere(graha: role.graha, size: 30).position(x: 15 + (geo.size.width - 30) * role.degrees / 30 * progress, y: geo.size.height / 2)
                            }
                        }
                        .frame(height: 34)
                        Text("\(Int(role.degrees))°").font(.system(size: 15, weight: .semibold)).monospacedDigit().foregroundStyle(Ink.soft).frame(width: 36, alignment: .trailing)
                    }
                }
            }
            .panel().rises()
            Small("Friendship is from the Brihat Jataka, chapter 2: nature first, then where they stand now. The seven roles are Jaimini's.")
        }
    }

    private func love(_ graha: Graha) -> Int { Graha.allCases.prefix(7).filter { $0 != graha }.reduce(0) { $0 + depth.regard($1, graha).rawValue } }
}

// MARK: 7. Houses

struct HousesChapter: View {
    let analysis: ChartAnalysis
    let depth: Depth?
    @State private var picked: Int?
    @Environment(\.tradition) private var words

    var body: some View {
        let best = analysis.houses.max { $0.fill < $1.fill }!, house = picked.map { analysis.houses[$0 - 1] } ?? best
        VStack(alignment: .leading, spacing: 0) {
            Heading(title: "Best held: \(best.name.title.lowercased()).", line: "Twelve parts of a life. The longer the petal, the better it is supported. Press one to open it here.")
            PetalWheel(houses: analysis.houses, picked: Binding(get: { picked ?? best.number }, set: { picked = $0 ?? best.number })).frame(height: 480).rises()
            VStack(alignment: .leading, spacing: 24) {
                HStack(spacing: 18) {
                    Image(systemName: house.name.icon).font(.system(size: 26, weight: .semibold)).foregroundStyle(.black.opacity(0.8)).frame(width: 64, height: 64).background(house.colour, in: Circle())
                    VStack(alignment: .leading, spacing: 3) {
                        Text(house.name.title).font(.system(size: 30, weight: .bold)).tracking(-0.5)
                        Text(house.name.covers).font(.system(size: 16)).foregroundStyle(Ink.soft)
                    }
                    Spacer(minLength: 8)
                    Text(house.level.label).font(.system(size: 16, weight: .semibold)).foregroundStyle(house.colour)
                }
                HStack {
                    Fact(label: "Sign", value: words.signLatin(house.sign)); Fact(label: "Ruler", value: "\(house.lord.english), in house \(house.lordHouse)")
                    if let depth, !depth.points.isEmpty { Fact(label: "Points", value: "\(depth.total[house.sign]) of 337") }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Living there").font(.system(size: 13, weight: .medium)).foregroundStyle(Ink.soft)
                        if house.occupants.isEmpty { Text("Nobody").font(.system(size: 18, weight: .semibold)) } else { HStack(spacing: 6) { ForEach(house.occupants, id: \.self) { SmallSphere(graha: $0, size: 24).help($0.english) } } }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                ForEach(house.occupants, id: \.self) { PassageView(label: "\($0.english) sits here", graha: $0, bare: true, passage: Library.shared.planet($0, in: house.number)) }
                PassageView(label: "Its ruler, \(house.lord.english), sits in house \(house.lordHouse)", icon: "arrow.turn.down.right", colour: house.colour, bare: true, passage: Library.shared.ruler(of: house.number, in: house.lordHouse))
                if !house.reasons.isEmpty {
                    VStack(alignment: .leading, spacing: 9) {
                        ForEach(house.reasons, id: \.self) { reason in
                            Label { Text(reason.text) } icon: { Image(systemName: reason.points > 0 ? "plus.circle.fill" : "minus.circle.fill").foregroundStyle(reason.points > 0 ? Ink.good : Ink.bad) }.font(.system(size: 15))
                        }
                    }
                }
            }
            .panel(28).id(house.number).transition(.blurReplace).padding(.top, 34)
            Small("The rules are from the books. Adding them up is this app's own simple tally, and no book gives a house a score.")
        }
        .animation(.smooth(duration: 0.35), value: picked)
    }
}

// MARK: 8. Combinations

struct CombinationsChapter: View {
    let analysis: ChartAnalysis

    var body: some View {
        let good = analysis.combinations.filter(\.isHelpful).count, all = analysis.combinations.count
        VStack(alignment: .leading, spacing: 18) {
            Heading(title: all == 0 ? "None of the named patterns." : "\(all) named pattern\(all == 1 ? "" : "s"), \(good) of them kind.",
                    line: "When planets stand in certain ways the old books give the shape a name. This app checks 34. These are the ones really in your chart.")
            ForEach(analysis.combinations) { one in
                if let found = Library.shared.combination(one.key) {
                    HStack(spacing: 28) {
                        Arrive { SkyRing(longitudes: analysis.chart.longitudes, start: Double(analysis.first * 30), lit: one.grahas, progress: $0) }.frame(width: 230, height: 230)
                        VStack(alignment: .leading, spacing: 8) {
                            Text(found.name).font(.system(size: 28, weight: .bold)).tracking(-0.4)
                            Text(one.rule).font(.system(size: 15, weight: .semibold)).foregroundStyle(one.isHelpful ? Ink.good : Ink.mild).fixedSize(horizontal: false, vertical: true)
                            Text(found.passage.text).font(.system(size: 17)).lineSpacing(3).fixedSize(horizontal: false, vertical: true).padding(.top, 4)
                            Text(found.passage.source).font(.system(size: 12, weight: .medium)).foregroundStyle(Ink.soft)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .panel().rises()
                }
            }
            Small("The old texts speak of kings and ministers. Read them as praise in the style of their time.\(analysis.countsFromMoon ? " Patterns that need a rising sign can't be checked without a birth time." : "")")
        }
    }
}

// MARK: 9. Checks

struct ChecksChapter: View {
    let analysis: ChartAnalysis
    let depth: Depth
    let now: Date

    /// All seven on one side of the line between Rahu and Ketu.
    private var isHemmed: Bool {
        let rahu = analysis.chart.longitudes[.rahu]!
        let sides = Graha.allCases.prefix(7).map { (analysis.chart.longitudes[$0]! - rahu + 360).truncatingRemainder(dividingBy: 360) < 180 }
        return Set(sides).count == 1
    }

    var body: some View {
        let counted = depth.mars.filter(\.counts), visit = depth.saturn.first { $0.kind == .sadeSati && $0.window.contains(now) }
        let following = depth.saturn.first { $0.kind == .sadeSati && $0.window.start > now }
        VStack(alignment: .leading, spacing: 0) {
            Heading(title: "Three things people worry about.", line: "Families ask about these before a wedding, and salespeople know it. Here is what your chart says, without the fear.")
            check("Mangal dosha", counted.isEmpty ? "Not in your chart" : depth.marsEased.isEmpty ? "Mars counts from \(counted.count) of \(depth.mars.count)" : "Present, and eased", counted.isEmpty || !depth.marsEased.isEmpty,
                  "Mars in six of the twelve houses is said to make a marriage stormy. That is half of all houses, so most people have it from somewhere.\(depth.marsEased.isEmpty || counted.isEmpty ? "" : " Commonly let off here because " + depth.marsEased.joined(separator: " and ") + ".")")
            HStack(spacing: 18) { ForEach(depth.mars) { one in Arrive { MarsRing(check: one, progress: $0) } } }.panel().rises()

            check("Kala Sarpa", isHemmed ? "All seven on one side" : "Not in your chart", !isHemmed,
                  "All seven planets on one side of the line from Rahu to Ketu. It is much feared today, but isn't in any of the old books read for this app.").padding(.top, 60)
            Arrive { NodeAxis(longitudes: analysis.chart.longitudes, progress: $0) }.frame(height: 340).frame(maxWidth: .infinity).panel().rises()

            check("Sade Sati", visit != nil ? "You are in it" : "Not now", visit == nil,
                  visit.map { "Saturn stays beside your birth Moon until \(month($0.window.end)). It comes to everyone, about every 30 years." } ?? following.map { "Saturn next comes beside your birth Moon in \(month($0.window.start)). It comes to everyone, about every 30 years, for seven or eight at a time." } ?? "Saturn beside the birth Moon, seven or eight years at a time.").padding(.top, 60)
            Arrive { SaturnLife(visits: depth.saturn, birth: analysis.chart.details.instant(), now: now, progress: $0) }.frame(height: 210).panel().rises()
            if let visit {
                HStack(spacing: 12) {
                    ForEach(visit.parts) { part in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(part.house == 12 ? "Sign before" : part.house == 1 ? "On your Moon" : "Sign after").font(.system(size: 13, weight: .medium)).foregroundStyle(Ink.soft)
                            Text(Names.signsEnglish[part.sign]).font(.system(size: 18, weight: .bold)); Text("until \(month(part.window.end))").font(.system(size: 13)).foregroundStyle(Ink.soft)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading).panel(16).opacity(part.window.end < now ? 0.5 : 1)
                    }
                }
                .padding(.top, 14)
            }
            Small("Tradition, not a forecast. None of the three has been shown to change how a life or a marriage goes, and none needs a paid ritual.")
        }
    }

    private func month(_ date: Date) -> String { date.formatted(.dateTime.month(.wide).year()) }

    private func check(_ name: String, _ answer: String, _ calm: Bool, _ line: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(name).font(.system(size: 16, weight: .semibold)).foregroundStyle(Ink.soft)
            Label { Text(answer).font(.system(size: 30, weight: .bold)).tracking(-0.5) } icon: { Image(systemName: calm ? "checkmark.circle.fill" : "exclamationmark.circle.fill").font(.system(size: 26)).foregroundStyle(calm ? Ink.good : Ink.mild) }
            Text(line).font(.system(size: 17)).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.bottom, 20)
    }
}

// MARK: 10. Life

struct LifeChapter: View {
    let analysis: ChartAnalysis
    let now: Date

    var body: some View {
        let periods = analysis.periods, here = periods.first { $0.window.contains(now) } ?? periods[0], at = analysis[here.lord], part = analysis.chart.parts(at: now).first { $0.window.contains(now) }
        VStack(alignment: .leading, spacing: 0) {
            Heading(title: "\(here.lord.english) has the floor until \(here.window.end.formatted(.dateTime.year())).", line: "Nine planets take turns over 120 years. Your birth star decides who goes first.\(part.map { " Inside it, \($0.lord.english) is speaking now, until \($0.window.end.formatted(.dateTime.month(.wide).year()))." } ?? "")")
            LifeRing(periods: periods, now: now).frame(height: 460).rises()
            Section2("Every part of every period", "Each row is one planet's turn, and inside it all nine take a smaller one. Point at a piece for its dates.")
            Arrive { LifeMap(chart: analysis.chart, periods: periods, now: now, progress: $0) }.panel().rises()
            if let texts = Library.shared.period(here.lord) {
                let strong = [.exalted, .own, .moolatrikona].contains(at.dignity) || at.house == 1, weak = !strong && ([6, 8, 12].contains(at.house) || [.debilitated, .enemy].contains(at.dignity))
                Section2("What a \(here.lord.english) period brings", strong ? "\(here.lord.english) stands strong in your chart, so the first is nearer." : weak ? "\(here.lord.english) has a harder seat in your chart, so the second is nearer." : "\(here.lord.english) is in between in your chart, so expect some of both.")
                HStack(alignment: .top, spacing: 18) {
                    PassageView(label: "Well placed", icon: "sun.max.fill", colour: Ink.good, passage: texts.strong).opacity(weak ? 0.55 : 1)
                    PassageView(label: "Not so well", icon: "cloud.fill", colour: Ink.mild, passage: texts.weak).opacity(strong ? 0.55 : 1)
                }
                .rises()
            }
        }
    }
}

// MARK: 11. The birthday year

struct YearChapter: View {
    let analysis: ChartAnalysis
    let depth: Depth
    let now: Date
    @Environment(\.chartStyle) private var style

    var body: some View {
        let year = depth.year, here = year.parts.first { $0.window.contains(now) } ?? year.parts[0]
        VStack(alignment: .leading, spacing: 0) {
            Heading(title: year.age == 0 ? "Your first year." : "The year you turned \(year.age).", line: "On \(year.window.start.formatted(.dateTime.day().month(.wide).year())) the Sun came back to the exact spot it held when you were born. The sky at that minute is read as the year's own chart.")
            HStack(spacing: 40) {
                KundliChart(style: style, first: year.first ?? year.places[.moon]!, hasLagna: year.first != nil, places: Graha.allCases.map { ($0, year.places[$0]!) }).frame(maxWidth: 400)
                VStack(alignment: .leading, spacing: 22) {
                    if let first = year.first { Fact(label: "Rising at your return", value: Names.signsEnglish[first]) }
                    if let muntha = year.muntha, let house = year.munthaHouse {
                        Fact(label: "The year's pointer, the muntha", value: "\(Names.signsEnglish[muntha]), house \(house)")
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 4) { ForEach(1...12, id: \.self) { Capsule().fill($0 == house ? House.hue(house) : Color.white.opacity(0.13)).frame(height: 8) } }
                            Text("It moves one sign each birthday. This year it points at \(HouseName.all[house - 1].title.lowercased()).").font(.system(size: 16)).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .rises()
            Section2("\(here.lord.english) leads until \(here.window.end.formatted(.dateTime.day().month(.wide))).", "The nine share the year in the same order and proportion as a whole life.")
            Arrive { progress in
                VStack(spacing: 14) {
                    GeometryReader { geo in
                        let whole = year.window.end.timeIntervalSince(year.window.start)
                        HStack(spacing: 3) {
                            ForEach(year.parts, id: \.window.start) { part in
                                RoundedRectangle(cornerRadius: 10, style: .continuous).fill(part.lord.tint.opacity(part == here ? 1 : 0.38))
                                    .frame(width: max(4, (geo.size.width - 24) * part.window.end.timeIntervalSince(part.window.start) / whole * progress))
                            }
                        }
                        Capsule().fill(.white).frame(width: 3, height: 74).offset(x: geo.size.width * min(max(now.timeIntervalSince(year.window.start) / whole, 0), 1), y: -7).opacity(progress)
                    }
                    .frame(height: 60)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: 3), spacing: 12) {
                        ForEach(year.parts, id: \.window.start) { part in
                            HStack(spacing: 9) {
                                SmallSphere(graha: part.lord, size: 22)
                                Text(part.lord.english).font(.system(size: 15, weight: part == here ? .bold : .medium))
                                Text("from \(part.window.start.formatted(.dateTime.day().month(.abbreviated)))").font(.system(size: 14)).foregroundStyle(Ink.soft).monospacedDigit()
                            }
                            .opacity(part.window.end < now ? 0.5 : 1)
                        }
                    }
                }
            }
            .panel(28).rises()
            Small("The annual chart comes from the Tajika school. It is cast for your birthplace here; some astrologers use where you live. These rules are from general knowledge, not from a page that was opened.")
        }
    }
}

// MARK: 12. The sky now

struct NowChapter: View {
    let reading: DayReading
    let depth: Depth
    let now: Date

    var body: some View {
        let moving = Dictionary(uniqueKeysWithValues: reading.transits.map { ($0.graha, Double($0.sign * 30) + $0.degrees) }), good = reading.transits.filter { Library.passesWell($0.graha, $0.house) }
        VStack(alignment: .leading, spacing: 0) {
            Heading(title: "\(["None", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine"][good.count]) of nine \(good.count == 1 ? "is" : "are") kind to you today.", line: "Inside, your birth sky. Outside, where everyone is today. The old rule counts each one from your birth Moon.")
            Arrive { SkyRing(longitudes: reading.chart.longitudes, start: reading.chart.ascendant ?? Double(reading.chart.moonSign * 30), outer: moving, progress: $0) }.frame(height: 580).frame(maxWidth: .infinity).rises()
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                ForEach(reading.transits, id: \.graha) { one in
                    let well = Library.passesWell(one.graha, one.house)
                    HStack(spacing: 12) {
                        SmallSphere(graha: one.graha, size: 34)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("\(one.graha.english) in \(Names.signsEnglish[one.sign])").font(.system(size: 14, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
                            Text("\(one.house.ordinal), \(HouseName.all[one.house - 1].short.lowercased())").font(.system(size: 13)).foregroundStyle(Ink.soft)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: well ? "checkmark.circle.fill" : "circle").foregroundStyle(well ? Ink.good : Ink.line).accessibilityLabel(well ? "Kind" : "Not counted as kind")
                    }
                    .panel(14)
                }
            }
            .padding(.top, 20).rises()
            Section2("The slow ones, for six years", "Green is a good stretch, orange asks for patience. Each block is a sign, and the part of life it touches.")
            Arrive { Ahead(stays: depth.next, now: now, progress: $0) }.panel().rises()
            if let saturn = reading.transits.first(where: { $0.graha == .saturn }), let passage = Self.saturn[saturn.house] { PassageView(label: "Saturn, \(saturn.house.ordinal) from your Moon", graha: .saturn, passage: passage).padding(.top, 18) }
            Small("Good houses for each planet are from Phaladeepika 26.2 to 26.8.")
        }
    }

    static let saturn: [Int: Passage] = [
        12: Passage(text: "Loss of money through rivals, tiring and fruitless work, and strain in the family.", source: "Phaladeepika 26.23", isTrimmed: true),
        1: Passage(text: "A testing time in which old duties press heavily.", source: "Phaladeepika 26.22", isChecked: false, isTrimmed: true),
        2: Passage(text: "Worry over money and over children.", source: "Phaladeepika 26.22", isTrimmed: true),
    ]
}

// MARK: 13. Lal Kitab

struct LalKitabChapter: View {
    let analysis: ChartAnalysis

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Heading(title: "The red book reads it its own way.", line: "Lal Kitab is a set of Urdu books printed in Punjab between 1939 and 1952. It keeps the planets, drops the signs, and answers with small everyday deeds.")
            if analysis.countsFromMoon {
                Text("It needs a rising sign, so it can't be read without your birth time.").font(.system(size: 18, weight: .semibold))
            } else {
                KundliChart(style: .north, first: 0, places: analysis.placements.map { ($0.graha, $0.house - 1) }).frame(width: 340, height: 340).frame(maxWidth: .infinity).padding(.bottom, 14).rises()
                HStack(alignment: .top, spacing: 18) { column(0); column(1) }
                Small("The leaf marks the small deed the tradition suggests. Only harmless ones are shown. These lines follow a modern English version, which was not compared with the Urdu books.")
            }
        }
    }

    private func column(_ side: Int) -> some View {
        VStack(spacing: 18) {
            ForEach(analysis.placements.filter { $0.graha.rawValue % 2 == side }) { one in
                PassageView(label: "\(one.graha.english) in house \(one.house)", graha: one.graha, passage: Library.shared.lalKitab(one.graha, in: one.house)).rises()
            }
        }
    }
}

// MARK: 14. Numbers

struct NumbersChapter: View {
    let analysis: ChartAnalysis
    let depth: Depth

    var body: some View {
        let birth = analysis.chart.details, opened = birth.place.calendar.component(.year, from: depth.year.window.start), lord = Names.signLords[analysis.first]
        VStack(alignment: .leading, spacing: 0) {
            Heading(title: "Your numbers are \(birth.birthNumber), \(birth.destinyNumber) and \(birth.yearNumber(opened)).", line: "Add up the digits of a date until one is left. Each number belongs to a planet.")
            HStack(spacing: 18) {
                number("Birth number", birth.birthNumber, "From the day"); number("Destiny number", birth.destinyNumber, "From the whole date"); number("This year", birth.yearNumber(opened), "Since your last birthday")
            }
            .rises()
            HStack(alignment: .top, spacing: 18) {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Your digits in the old square").font(.system(size: 18, weight: .bold)); DigitSquare(digits: birth.digits)
                    Text("Every line of the full square adds to 15. Dark places are digits your date doesn't have. It came from China, not from India.").font(.system(size: 14)).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true)
                }
                .panel()
                VStack(alignment: .leading, spacing: 16) {
                    Text("Your ruler, \(lord.english)").font(.system(size: 18, weight: .bold))
                    Gem(graha: lord, turn: 0.06).frame(height: 190)
                    HStack { Fact(label: "Stone", value: lord.stone); if let day = lord.weekday { Fact(label: "Day", value: day) }; Fact(label: "Number", value: "\(lord.number)") }
                    Text("It rules \(analysis.countsFromMoon ? "the sign your Moon is in" : "your rising sign").").font(.system(size: 14)).foregroundStyle(Ink.soft)
                }
                .panel()
            }
            .padding(.top, 18).rises()
            Section2("Nine stones", "Listed because people ask. Nothing needs buying, and there is no evidence that a stone changes a life.")
            HStack(spacing: 8) {
                ForEach(Graha.allCases, id: \.self) { graha in
                    VStack(spacing: 10) {
                        Gem(graha: graha, turn: 0.06).frame(width: 58, height: 58)
                        Text(graha.stone).font(.system(size: 12, weight: .semibold)).multilineTextAlignment(.center).lineLimit(2, reservesSpace: true).minimumScaleFactor(0.8)
                        SmallSphere(graha: graha, size: 18)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .panel(20).rises()
            Small("The stones are from Phaladeepika 2.29. The numbers are modern numerology, which the old books don't have.")
        }
    }

    private func number(_ label: String, _ n: Int, _ line: String) -> some View {
        let graha = Graha.number(n)
        return VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .top) { Text("\(n)").font(.system(size: 96, weight: .bold)).monospacedDigit().foregroundStyle(graha.tint); Spacer(); SmallSphere(graha: graha, size: 40).padding(.top, 14) }
            Text(label).font(.system(size: 18, weight: .bold)); Text("\(line). \(graha.english)'s.").font(.system(size: 14)).foregroundStyle(Ink.soft)
        }
        .panel(20)
    }
}

// MARK: 15. Sources

struct SourcesChapter: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Heading(title: "Where all this comes from.", line: "Every book used, what was left out, and where they disagree. The positions are astronomy. The meanings are tradition, and there is no scientific evidence that they predict a life.")
            ForEach(Self.books, id: \.0) { book in
                Link(destination: URL(string: book.3)!) {
                    HStack(alignment: .top, spacing: 16) {
                        Image(systemName: "book.closed.fill").font(.system(size: 18)).frame(width: 26).padding(.top, 2)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(book.0).font(.system(size: 18, weight: .semibold))
                            Text(book.1).font(.system(size: 14)).foregroundStyle(Ink.soft)
                            Text(book.2).font(.system(size: 14)).foregroundStyle(Color(nsColor: .linkColor))
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "arrow.up.right").font(.system(size: 12, weight: .bold)).foregroundStyle(Ink.soft)
                    }
                    .multilineTextAlignment(.leading).padding(20).background(Color(nsColor: .quaternarySystemFill), in: .rect(cornerRadius: 24, style: .continuous)).contentShape(.rect(cornerRadius: 24))
                }
                .buttonStyle(Press())
            }
            Section2("How the words were made")
            points(["Each line is a short paraphrase of a verse, written for this app. Nothing is made up by an AI while you read.",
                    "The English translations were read, not the Sanskrit, and from scans that have errors."])
            Section2("What was left out")
            points(["Lines about death, lifespan, illness, caste, sex, crime and a partner's character. Wherever that happened, the source line says “part left out”.",
                    "Paid rituals and health remedies. Stones are listed, never advised.",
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
        ("Phaladeepika", "Mantreswara. Translated by V. Subrahmanya Sastri, 1950", "Planets in houses, combinations, rising signs, transits, stones", "https://archive.org/details/Phaladeepika2ndEd.1950ByVSubrahmanyaSastri"),
        ("Brihat Parashara Hora Shastra", "English text after R. Santhanam", "House rulers, life periods, dignities, the sixteen charts", "https://archive.org/details/ParasharaHoraSastra"),
        ("Brihat Jataka", "Varahamihira, 6th century. Translated by V. Subrahmanya Sastri, and N. Chidambaram Iyer, 1885", "Birth stars, Moon signs, planetary friendships, ashtakavarga", "https://archive.org/details/BrihatJataka2ndEd.ByVSubrahmanyaSastri"),
        ("Brihat Samhita", "Varahamihira. Translated by N. Chidambaram Iyer, 1884", "Deities of the stars", "https://archive.org/details/b29353130"),
        ("Jataka Parijata", "Vaidyanatha. Translated by V. Subrahmanya Sastri", "Second opinions on combinations", "https://archive.org/details/JatakaParijataVolIOfIIByVSubrahmanyaSastri"),
        ("Lal Kitab", "Five Urdu books, 1939 to 1952, usually credited to Roop Chand Joshi. Read in AstroSage's English version", "The Lal Kitab chapter", "https://en.wikipedia.org/wiki/Lal_Kitab"),
        ("Surya Siddhanta", "Translated by E. Burgess", "How near the Sun hides a planet", "https://archive.org/details/dli.bengal.10689.17955"),
        ("Day tables", "TTD Tirukanitha Panchangam 2022, Muhurta Chintamani and Drik Panchang, all read through open copies", "Amirtha yogam, soolam, nokku, Choghadiya, Siddhi yogas", "https://github.com/saitec/naadi-notch/blob/main/docs/sources.md"),
        ("Swiss Ephemeris", "Astrodienst, built on NASA JPL data", "Every position in this app", "https://www.astro.com/swisseph/"),
    ]
}
