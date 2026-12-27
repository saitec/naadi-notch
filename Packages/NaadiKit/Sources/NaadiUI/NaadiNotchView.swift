//
//  NaadiNotchView.swift
//  NaadiUI
//
//  What fills the open notch: about 576 x 136 points. Three pages, one per tab.
//  Each is a short menu: the chosen row's picture on the left, the rows on the
//  right, all of it on black.
//

import NaadiKit
import SwiftUI

public enum NaadiPage: String, CaseIterable, Identifiable, Sendable {
    /// How the day is, the birth chart, and what to do about it.
    case today, chart, tactical
    public var id: String { rawValue }
}

public struct NaadiNotchView: View {
    @ObservedObject var store: NaadiStore
    let page: NaadiPage
    let openSettings: () -> Void
    let openLife: () -> Void

    /// `holds` is told while the pointer is over the rows, when a swipe is theirs.
    let holds: (Bool) -> Void

    public init(store: NaadiStore = .shared, page: NaadiPage = .today, openSettings: @escaping () -> Void, openLife: @escaping () -> Void = {}, holds: @escaping (Bool) -> Void = { _ in }) {
        (self.store, self.page, self.openSettings, self.openLife, self.holds) = (store, page, openSettings, openLife, holds)
    }

    public var body: some View { content.naadi(store).environment(\.holdsNotch, holds).alwaysActive() }

    @ViewBuilder private var content: some View {
        Group {
            if let reading = store.reading {
                switch page {
                case .today: TodayPage(reading: reading, now: store.now, openLife: openLife)
                case .chart: ChartPage(reading: reading, now: store.now, openLife: openLife)
                case .tactical: TacticalPage(reading: reading, now: store.now)
                }
            } else {
                setup
            }
        }
        .foregroundStyle(Ink.words)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.top, 8)
    }

    private var setup: some View {
        HStack(spacing: 24) {
            Sphere(elongation: 70, stars: false).frame(width: 152, height: 136)
            VStack(alignment: .leading, spacing: 16) {
                Text(store.errorText == nil ? "When were you born?" : "No reading today")
                    .type(.heading, .bold)
                Button(action: openSettings) {
                    Text(store.errorText == nil ? "Begin" : "Open settings")
                }
                .buttonStyle(BigButton())
                    .help(store.errorText ?? "")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension DayReading {
    /// Three zones, read at a glance.
    var zone: Color { score >= 60 ? Ink.good : score >= 40 ? .yellow : Ink.bad }
}

// MARK: - Shapes

/// A ring that fills, as in Activity.
struct RingGauge<Center: View>: View {
    let value: Double
    let colour: Color
    var size: CGFloat = 108
    var line: CGFloat = 8
    @ViewBuilder let center: Center

    var body: some View {
        ZStack {
            Circle().stroke(colour.opacity(0.22), lineWidth: line)
            Circle().trim(from: 0, to: min(max(value, 0), 1)).stroke(colour, style: StrokeStyle(lineWidth: line, lineCap: .round)).rotationEffect(.degrees(-90))
            center
        }
        .padding(line / 2).frame(width: size, height: size)
        .animation(Glide.turn, value: value)
    }
}

// MARK: - The menu in the notch

private struct HoldsKey: EnvironmentKey { static let defaultValue: (Bool) -> Void = { _ in } }
extension EnvironmentValues {
    /// Told when the pointer is over the rows, so a swipe there moves them and doesn't close the notch.
    var holdsNotch: (Bool) -> Void {
        get { self[HoldsKey.self] }
        set { self[HoldsKey.self] = newValue }
    }
}

/// What the chosen row is about, on the left. The rows on the right. All of it on black.
struct NotchBar: View {
    let items: [BarItem]
    @Binding var at: Int
    @Environment(\.holdsNotch) private var holds
    @Environment(\.menuRow) private var row
    @Environment(\.isBehind) private var isBehind
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let size = CGSize(width: 576, height: 136), picture: CGFloat = 256

    var body: some View {
        let here = min(at, items.count - 1), item = items[here], slot = Self.size.height / 2
        HStack(spacing: 24) {
            ZStack { item.stage().id(item.group ?? item.id).transition(.opacity) }
                .frame(width: Self.picture, height: Self.size.height).animation(reduceMotion ? nil : Glide.fade, value: item.id)
            ZStack(alignment: .topLeading) {
                FocusPill().frame(width: BarSize.notch.pill.width, height: BarSize.notch.pill.height).offset(y: slot - BarSize.notch.pill.height / 2)
                BarColumn(items: items, at: here, size: .notch, slot: slot, height: Self.size.height) { i in
                    if i != here { at = i } else if case .run(_, let act) = item.act { act() }
                }
            }
            .background { Wheel(isOn: !isBehind) { _, down in move(down) } }
            .onHover { if !isBehind { holds($0) } }
        }
        .foregroundStyle(.white)
        .onAppear { if row > 0 { at = row } }
        .onDisappear { holds(false) }
        .accessibilityAdjustableAction { move($0 == .increment ? 1 : -1) }
    }

    private func move(_ by: Int) {
        let next = min(max(at + by, 0), items.count - 1)
        if next != at { at = next }
    }
}

/// A large number or word with a small one under it, beside a picture.
private struct Beside<Picture: View>: View {
    let word: String
    let line: String
    @ViewBuilder let picture: Picture
    var body: some View {
        HStack(spacing: 16) {
            picture.frame(width: 136, height: 136)
            VStack(alignment: .leading, spacing: 0) {
                Text(word).type(.large, .bold).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
                Text(line).type(.note, .semibold).foregroundStyle(.white.opacity(0.96)).lineLimit(2).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Today

struct TodayPage: View {
    let reading: DayReading
    let now: Date
    var openLife: () -> Void = {}
    @State private var at = 0
    @Environment(\.tradition) private var tradition

    var body: some View { NotchBar(items: items, at: $at) }

    private var items: [BarItem] {
        let p = reading.panchang, clock = Clock(p), elongation = p.elongation(at: now), star = Panchang.current(p.nakshatras, at: now), moment = Moment(reading, at: now)
        var out = [
            BarItem("day", .moon(elongation), reading.headline, tradition.dateLine(p, at: now)) {
                Beside(word: "\(reading.score)", line: reading.strength.label) {
                    RingGauge(value: Double(reading.score) / 100, colour: reading.zone, size: 136, line: 8) {
                        // The drawing keeps a fifth of its frame for glow.
                        Sphere(elongation: elongation, stars: false).frame(width: 136, height: 136).frame(width: 104, height: 104)
                    }
                }
                .help(reading.meaning + "\n" + reading.reasons.joined(separator: "\n"))
                .accessibilityElement(children: .ignore).accessibilityLabel("Day score \(reading.score) out of 100, \(reading.strength.label)")
            },
            BarItem("now", .symbol(moment.symbol), "\(moment.word) until \(clock.time(moment.until))", moment.said) {
                DayDial(reading: reading, now: now) {
                    VStack(spacing: 0) {
                        Text(moment.word).type(.heading, .bold)
                        Text(TacticalPage.span(moment.until.timeIntervalSince(now))).type(.note, .semibold).monospacedDigit().foregroundStyle(.white.opacity(0.8))
                    }
                }
            },
            BarItem("wear", .colours(reading.colours), "Wear \(reading.colours.prefix(2).map { $0.name.lowercased() }.joined(separator: " or "))", "Numbers \(reading.numbers.map(String.init).joined(separator: ", "))") {
                Orbs(colours: reading.colours, numbers: reading.numbers, size: 80)
            },
            BarItem("star", .symbol("star.fill"), tradition.star(star.index), "The Moon's star until \(clock.time(star.end))") { Limbs(reading: reading, now: now) },
        ]
        out.append(BarItem("life", .symbol("circle.grid.3x3.fill"), "Your life", "Press to open it", act: .run("Open", openLife)) {
            LifePicture(chart: BoardChart(ChartAnalysis(reading.chart)))
        })
        // A bad hour comes first while it runs, as it does in the window.
        if moment.running?.kind.isGood == false, let wait = out.firstIndex(where: { $0.id == "now" }) { out.insert(out.remove(at: wait), at: 0) }
        return out
    }
}

extension DayReading {
    /// What to leave alone today, once each. Rahu Kaal and Bhadra are left out: they have a place on the dial.
    func skips(at now: Date) -> [Caution] {
        cautions.filter { ($0.window.map { $0.end > now } ?? true) && !["New starts", "Launches"].contains($0.short) }
            .reduce(into: [Caution]()) { list, one in if !list.contains(where: { $0.short == one.short }) { list.append(one) } }
    }
}

private extension String {
    /// All the notch has room for. The rest is on hover.
    var firstSentence: String { components(separatedBy: ". ").first.map { $0.hasSuffix(".") ? $0 : $0 + "." } ?? self }
}

/// Four directions, one of them to leave alone.
private struct Compass: View {
    let barred: String
    var body: some View {
        ZStack {
            Circle().stroke(Ink.raised, lineWidth: 8)
            ForEach(Array(["north", "east", "south", "west"].enumerated()), id: \.offset) { i, name in
                let bad = name == barred, turn = Angle.degrees(Double(i) * 90)
                if bad { Circle().trim(from: 0.375, to: 0.625).rotation(.degrees(Double(i) * 90 + 90)).stroke(Ink.bad, style: StrokeStyle(lineWidth: 8, lineCap: .round)) }
                Text(name.prefix(1).uppercased()).type(.heading, .bold).foregroundStyle(bad ? Ink.bad : Ink.soft).rotationEffect(-turn).offset(y: -40).rotationEffect(turn)
            }
        }
        .padding(4).accessibilityElement(children: .ignore).accessibilityLabel("Avoid \(barred)")
    }
}

/// The day's colours as lit balls, and its numbers under them.
struct Orbs: View {
    let colours: [DayColour]
    let numbers: [Int]
    let size: CGFloat
    var body: some View {
        VStack(spacing: size * 0.18) {
            HStack(spacing: size * -0.12) {
                ForEach(colours.prefix(3), id: \.self) { colour in
                    Circle().fill(Color(colour))
                        .overlay { Circle().fill(RadialGradient(colors: [.white.opacity(0.64), .white.opacity(0), .black.opacity(0.4)], center: UnitPoint(x: 0.34, y: 0.26), startRadius: 0, endRadius: size * 0.9)) }
                        .frame(width: size, height: size).lifts().help(colour.name).accessibilityLabel(colour.name)
                }
            }
            HStack(spacing: 8) {
                ForEach(numbers.prefix(4), id: \.self) { number in
                    Text("\(number)").font(.step(size > 96 ? .heading : .note, .bold)).monospacedDigit().frame(width: size > 96 ? 48 : 24, height: size > 96 ? 48 : 24).background(.white.opacity(0.24), in: Circle())
                }
            }
        }
    }
}

/// The four parts of the almanac's day, each as how much of it has gone.
struct Limbs: View {
    let reading: DayReading
    let now: Date
    var size: CGFloat = 48
    @Environment(\.tradition) private var tradition

    var body: some View {
        let p = reading.panchang, clock = Clock(p)
        let all: [(String, Span, String)] = [
            (tradition.isPlain ? "Moon day" : "Tithi", Panchang.current(p.tithis, at: now), tradition.tithi(Panchang.current(p.tithis, at: now).index)),
            (tradition.isPlain ? "Star" : "Nakshatra", Panchang.current(p.nakshatras, at: now), tradition.star(Panchang.current(p.nakshatras, at: now).index)),
            ("Yoga", Panchang.current(p.yogas, at: now), tradition.yoga(Panchang.current(p.yogas, at: now).index)),
            ("Karana", Panchang.current(p.karanas, at: now), tradition.karana(Panchang.current(p.karanas, at: now).index)),
        ]
        return HStack(spacing: 0) {
            ForEach(all, id: \.0) { limb in
                let part = now.timeIntervalSince(limb.1.start) / limb.1.end.timeIntervalSince(limb.1.start)
                VStack(spacing: 8) {
                    RingGauge(value: part, colour: .white, size: size, line: size > 48 ? 8 : 4) { Text("\(Int(part * 100))%").font(.step(size > 48 ? .body : .caption, .semibold)).monospacedDigit() }
                    Text(limb.2).font(.step(size > 48 ? .body : .caption, .semibold)).lineLimit(1).minimumScaleFactor(0.7)
                    Text(limb.0).font(.step(size > 48 ? .note : .caption)).foregroundStyle(Ink.soft).lineLimit(1)
                    if size > 48 { Text("to \(clock.time(limb.1.end))").type(.note).foregroundStyle(Ink.soft).lineLimit(1).minimumScaleFactor(0.8) }
                }
                .frame(maxWidth: .infinity).help("\(limb.0) \(limb.2), until \(clock.time(limb.1.end))")
                .accessibilityElement(children: .ignore).accessibilityLabel("\(limb.0) \(limb.2), until \(clock.time(limb.1.end))")
            }
        }
    }
}

// MARK: - Chart

public struct ChartPage: View {
    let reading: DayReading
    let now: Date
    let openLife: () -> Void
    @State private var at: Int
    @Environment(\.tradition) private var tradition
    @Environment(\.chartStyle) private var style

    /// The rows are the chart itself, then the nine planets in order.
    public init(reading: DayReading, now: Date, looking: Graha? = nil, openLife: @escaping () -> Void = {}) {
        (self.reading, self.now, self.openLife) = (reading, now, openLife)
        _at = State(initialValue: looking.map { $0.rawValue + 1 } ?? 0)
    }

    public var body: some View { NotchBar(items: items, at: $at) }

    private var first: Int { reading.chart.lagnaSign ?? reading.chart.moonSign }
    private var birth: [(Graha, Int)] { Graha.allCases.map { ($0, Int(reading.chart.longitudes[$0]! / 30)) } }
    private var elongation: Double {
        let gap = reading.chart.longitudes[.moon]! - reading.chart.longitudes[.sun]!
        return gap < 0 ? gap + 360 : gap
    }

    private var items: [BarItem] {
        let chart = reading.chart
        var out = [
            BarItem("chart", .symbol("square.split.diagonal.2x2.fill"), chart.lagnaSign.map { tradition.isPlain ? "\(tradition.sign($0)) rising" : "Rising: \(tradition.sign($0))" } ?? "Your birth chart",
                    chart.isMoonCertain ? (tradition.isPlain ? "Moon in \(tradition.sign(chart.moonSign)), beside \(tradition.star(chart.nakshatra))" : "Moon: \(tradition.sign(chart.moonSign)) · \(tradition.star(chart.nakshatra))") : "Add your birth time to be sure of the star", group: "chart") { picture(nil, birth) },
        ]
        for (graha, sign) in birth {
            out.append(BarItem(graha.english, .planet(graha), "\(tradition.graha(graha))\(tradition.isPlain ? " in " : " · ")\(tradition.sign(sign))", HouseName.all[(sign - first + 12) % 12].title, group: "chart") { picture(graha, birth) })
        }
        out.append(BarItem("now", .symbol("globe.asia.australia.fill"), "The sky today", "Today's planets, your chart", group: "chart") { picture(nil, reading.transits.map { ($0.graha, $0.sign) }) })
        if let period = reading.dashas.first {
            let whole = period.window.end.timeIntervalSince(period.window.start), part = min(max(now.timeIntervalSince(period.window.start) / whole, 0), 1)
            out.append(BarItem("period", .planet(period.lord), "Your \(period.lord.english) years", "Until \(period.window.end.formatted(.dateTime.year()))" + (reading.sadeSati.map { ". \($0)" } ?? "")) {
                Beside(word: "\(Int(part * 100))%", line: "gone") { RingGauge(value: part, colour: .white, size: 136) { SmallSphere(graha: period.lord, size: 88) } }
            })
        }
        out.append(BarItem("life", .symbol("circle.grid.3x3.fill"), "Your life", "Press to open it", act: .run("Open", openLife)) { LifePicture(chart: BoardChart(ChartAnalysis(chart))) })
        return out
    }

    /// The board, with the chosen planet's house up. Press a house and the rows go to who lives there.
    private func picture(_ graha: Graha?, _ places: [(Graha, Int)]) -> some View {
        let table = BoardChart(first: first, hasLagna: reading.chart.lagnaSign != nil, signs: places.sorted { $0.0.rawValue < $1.0.rawValue }.map(\.1), elongation: elongation)
        return Board(table, style: style, picked: graha.map { table.house($0.rawValue) }, small: true, proud: graha, press: { house in
            if let one = Graha.allCases.first(where: { table.house($0.rawValue) == house && $0 != graha }) { at = one.rawValue + 1 }
        })
        // Up close the board is wider than its place, so it goes dark at the sides.
        .overlay {
            HStack(spacing: 0) {
                LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: 48)
                Spacer()
                LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing).frame(width: 48)
            }
            .opacity(graha == nil ? 0 : 1).allowsHitTesting(false)
        }
        .overlay {
            VStack(spacing: 0) {
                LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 16)
                Spacer()
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 16)
            }
            .opacity(graha == nil ? 0 : 1).allowsHitTesting(false)
        }
        .help(reading.chart.lagnaSign == nil ? "Counted from your Moon, because the birth time is unknown" : "Press a house")
    }
}

/// The board at rest, where a row leads to Life.
private struct LifePicture: View {
    let chart: BoardChart
    @Environment(\.chartStyle) private var style
    var body: some View { Board(chart, style: style, small: true).allowsHitTesting(false).accessibilityHidden(true) }
}

// MARK: - Tactical

/// Go, wait or clear: what the clock says right now, and until when.
struct Moment {
    /// The window running now. One to avoid comes before one to use.
    let running: Muhurta?
    /// The next one to avoid.
    let next: Muhurta?
    let until: Date
    /// How much of it is left, 1 to 0.
    let left: Double

    init(_ reading: DayReading, at now: Date) {
        let key = reading.panchang.muhurtas.filter(\.kind.isOnDial), active = key.filter { $0.window.contains(now) }
        running = active.first { !$0.kind.isGood } ?? active.first
        next = key.filter { !$0.kind.isGood && $0.window.start > now }.min { $0.window.start < $1.window.start }
        until = running?.window.end ?? next?.window.start ?? reading.panchang.nextSunrise
        let from = running?.window.start ?? key.filter { $0.window.end <= now }.map(\.window.end).max() ?? reading.panchang.sunrise
        left = until.timeIntervalSince(now) / max(until.timeIntervalSince(from), 1)
    }

    var word: String { running.map { $0.kind.isGood ? "Go" : "Wait" } ?? "Clear" }
    var colour: Color { running.map { $0.kind.isGood ? Ink.good : Ink.bad } ?? Ink.good }
    var symbol: String { running?.kind.isGood == false ? "hand.raised.fill" : "checkmark.circle.fill" }
    /// The advice, with the name people know the hour by.
    var said: String { running.map { "\($0.kind.name): \($0.kind.advice.prefix(1).lowercased() + $0.kind.advice.dropFirst())" } ?? advice }
    var advice: String { running?.kind.advice ?? next.map { "Free until \($0.kind.name)" } ?? "Free until sunrise" }
}

/// The whole day as a clock face, sunrise at the top. Red to avoid, green to use, and a hand for now.
struct DayDial<Center: View>: View {
    let reading: DayReading
    let now: Date
    /// The stretch being read about. The others step back.
    var chosen: String?
    var size: CGFloat = 136
    var line: CGFloat = 8
    @ViewBuilder let center: Center

    var body: some View {
        let p = reading.panchang, length = p.nextSunrise.timeIntervalSince(p.sunrise)
        let part = { (date: Date) in min(max(date.timeIntervalSince(p.sunrise) / length, 0), 1) }
        ZStack {
            arc(0, part(p.sunset), .white.opacity(0.32))
            arc(part(p.sunset), 1, .white.opacity(0.16))
            ForEach(p.muhurtas.filter(\.kind.isOnDial).sorted { !$0.kind.isGood && $1.kind.isGood }) { one in
                arc(part(one.window.start), part(one.window.end), one.kind.isGood ? Ink.good : Ink.bad).opacity(chosen == nil || chosen == one.id ? 1 : 0.4)
                    .help("\(one.kind.name), \(Clock(p).range(one.window))\n\(one.kind.advice)")
            }
            Circle().fill(.white).overlay { Circle().stroke(.black.opacity(0.4), lineWidth: 1) }.frame(width: line * 1.6, height: line * 1.6)
                .offset(y: -(size - line * 1.6) / 2).rotationEffect(.degrees(part(now) * 360))
            center.padding(line * 2.5)
        }
        .frame(width: size, height: size)
    }

    private func arc(_ from: Double, _ to: Double, _ colour: Color) -> some View {
        Circle().trim(from: from + 0.004, to: max(to - 0.004, from + 0.006)).stroke(colour, style: StrokeStyle(lineWidth: line, lineCap: .butt)).rotationEffect(.degrees(-90)).padding(line * 0.8)
    }
}

struct TacticalPage: View {
    let reading: DayReading
    let now: Date
    @State private var at = 0
    @Environment(\.tradition) private var tradition

    var body: some View { NotchBar(items: items, at: $at) }

    private var items: [BarItem] {
        let p = reading.panchang, clock = Clock(p), moment = Moment(reading, at: now)
        var out = [BarItem("now", .symbol(moment.symbol), "\(moment.word) until \(clock.time(moment.until))", moment.said, group: "dial") {
            dial(nil, moment.word, Self.span(moment.until.timeIntervalSince(now)))
        }]
        for one in p.muhurtas.filter({ $0.kind.isOnDial && $0.window.end > now && $0.id != moment.running?.id }).sorted(by: { $0.window.start < $1.window.start }) {
            let live = one.window.contains(now)
            out.append(BarItem(one.id, .symbol(one.kind.isGood ? "checkmark.circle.fill" : "hand.raised.fill"), one.kind.name, clock.range(one.window), group: "dial") {
                dial(one.id, live ? "Now" : "Starts in", Self.span((live ? one.window.end : one.window.start).timeIntervalSince(now)))
            })
        }
        // The direction to avoid has a row of its own in English, where both read the same.
        for note in p.notes(tradition, at: now).filter({ !tradition.isPlain || !$0.word.hasPrefix("Not ") }).prefix(2) {
            out.append(BarItem(note.id, .symbol(note.tone == .care ? "exclamationmark.circle.fill" : note.tone == .good ? "checkmark.circle.fill" : "info.circle.fill"), note.word, tradition.isPlain ? note.why : "\(note.english). \(note.why)", group: "dial") {
                dial(nil, moment.word, Self.span(moment.until.timeIntervalSince(now)))
            })
        }
        for one in reading.skips(at: now).prefix(3) {
            out.append(BarItem("skip " + one.short, .symbol(one.icon), one.title, one.detail.firstSentence) {
                Group {
                    if one.short.hasPrefix("Going") { Beside(word: p.shool.capitalized, line: "Not today") { Compass(barred: p.shool) } }
                    else { dial(nil, one.window == nil ? "All day" : "Until", one.window.map { clock.short($0.end) } ?? "Leave it") }
                }
                .help(one.why)
            })
        }
        return out
    }

    private func dial(_ chosen: String?, _ word: String, _ line: String) -> some View {
        let p = reading.panchang, clock = Clock(p)
        return HStack(spacing: 16) {
            DayDial(reading: reading, now: now, chosen: chosen) {
                VStack(spacing: 0) {
                    Text(word).type(.heading, .bold)
                    Text(line).type(.note, .semibold).monospacedDigit().foregroundStyle(.white.opacity(0.8))
                }
                .lineLimit(1).minimumScaleFactor(0.7)
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) { Text(clock.short(p.sunrise)); Image(systemName: "sunrise.fill") }.accessibilityLabel("Sunrise \(clock.time(p.sunrise))")
                HStack(spacing: 8) { Text(clock.short(p.sunset)); Image(systemName: "sunset.fill") }.accessibilityLabel("Sunset \(clock.time(p.sunset))")
            }
            .type(.body, .semibold).monospacedDigit().foregroundStyle(.white.opacity(0.8)).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    static func span(_ seconds: TimeInterval) -> String {
        let minutes = max(1, Int((seconds / 60).rounded(.up)))
        return minutes < 60 ? "\(minutes)m" : "\(minutes / 60)h \(minutes % 60)m"
    }
}

// MARK: - Closed notch

/// Two small marks either side of the camera: tonight's Moon, and the day's
/// number on its colour. In Rahu Kaal the number becomes a draining ring. On a
/// screen with no camera to go around, the gap holds the day's star instead.
public struct NaadiClosedView: View {
    @ObservedObject var store: NaadiStore
    let notchWidth: CGFloat
    let height: CGFloat
    let hasCamera: Bool

    public init(store: NaadiStore = .shared, notchWidth: CGFloat, height: CGFloat, hasCamera: Bool = true) {
        self.hasCamera = hasCamera
        self.store = store
        self.notchWidth = notchWidth
        self.height = height
    }

    public var body: some View {
        let side = max(0, height - (hasCamera ? 12 : 8))
        if let reading = store.reading {
            HStack {
                MoonDisc(elongation: reading.panchang.elongation(at: store.now))
                    .frame(width: side, height: side)
                Rectangle().fill(.black).frame(width: notchWidth - 20).overlay {
                    if !hasCamera {
                        Text(store.tradition.star(Panchang.current(reading.panchang.nakshatras, at: store.now).index))
                            .font(.system(size: min(13, height * 0.48), weight: .semibold)).foregroundStyle(Ink.words).lineLimit(1).minimumScaleFactor(0.6)
                    }
                }
                mark(reading).frame(width: side, height: side)
            }
            .frame(height: height, alignment: .center)
        }
    }

    @ViewBuilder
    private func mark(_ reading: DayReading) -> some View {
        if let rahu = reading.panchang.muhurtas.first(where: { $0.kind == .rahu })?.window, rahu.contains(store.now) {
            RingGauge(value: rahu.end.timeIntervalSince(store.now) / rahu.end.timeIntervalSince(rahu.start), colour: Ink.bad, size: height - (hasCamera ? 12 : 8), line: 2) { EmptyView() }
                .accessibilityLabel("Rahu Kaal is on")
        } else {
            ZStack {
                Circle().fill(Color(reading.colours[0]))
                Text("\(reading.numbers[0])").font(.system(size: hasCamera ? 11 : min(12, height * 0.5), weight: .bold)).foregroundStyle(.black)
            }
            .accessibilityLabel("Today's colour \(reading.colours[0].name), number \(reading.numbers[0])")
        }
    }
}
