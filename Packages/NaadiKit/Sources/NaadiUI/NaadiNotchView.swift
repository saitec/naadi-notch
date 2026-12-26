//
//  NaadiNotchView.swift
//  NaadiUI
//
//  What fills the open notch: about 578 x 136 points. Three pages, one per tab.
//  Shapes first. Every shape explains itself on hover, so the page itself can
//  stay close to wordless.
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
    let openReport: () -> Void

    public init(store: NaadiStore = .shared, page: NaadiPage = .today, openSettings: @escaping () -> Void, openReport: @escaping () -> Void = {}) {
        (self.store, self.page, self.openSettings, self.openReport) = (store, page, openSettings, openReport)
    }

    public var body: some View { content.naadi(store).alwaysActive() }

    @ViewBuilder private var content: some View {
        Group {
            if let reading = store.reading {
                switch page {
                case .today: TodayPage(reading: reading, now: store.now)
                case .chart: ChartPage(reading: reading, now: store.now, openReport: openReport)
                case .tactical: TacticalPage(reading: reading, now: store.now)
                }
            } else {
                setup
            }
        }
        .foregroundStyle(Ink.words)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.top, 6)
    }

    private var setup: some View {
        HStack(spacing: 24) {
            Sphere(elongation: 70).frame(width: 150, height: 136)
            VStack(alignment: .leading, spacing: 12) {
                Text(store.errorText == nil ? "When were you born?" : "No reading today")
                    .font(.system(size: 22, weight: .bold))
                Button(action: openSettings) {
                    Text(store.errorText == nil ? "Begin" : "Open settings")
                }
                .buttonStyle(BigButton())
                    .help(store.errorText ?? "")
            }
        }
    }
}

extension DayReading {
    /// Three zones, read at a glance.
    var zone: Color { score >= 60 ? Ink.good : score >= 40 ? Ink.mild : Ink.bad }
}

// MARK: - Shapes

/// A ring that fills, as in Activity.
struct RingGauge<Center: View>: View {
    let value: Double
    let colour: Color
    var size: CGFloat = 108
    var line: CGFloat = 9
    @ViewBuilder let center: Center

    var body: some View {
        ZStack {
            Circle().stroke(colour.opacity(0.22), lineWidth: line)
            Circle().trim(from: 0, to: min(max(value, 0), 1)).stroke(colour, style: StrokeStyle(lineWidth: line, lineCap: .round)).rotationEffect(.degrees(-90))
            center
        }
        .padding(line / 2).frame(width: size, height: size)
        .animation(.smooth(duration: 0.6), value: value)
    }
}

/// The three columns every page of the notch shares. Pictures sit flush with the
/// tabs above on the left, and with the settings button on the right.
enum NotchGrid {
    static let picture: CGFloat = 116
    static let gap: CGFloat = 24
}

// MARK: - Today

struct TodayPage: View {
    let reading: DayReading
    let now: Date
    @Environment(\.tradition) private var tradition

    var body: some View {
        let star = Panchang.current(reading.panchang.nakshatras, at: now).index, side = NotchGrid.picture
        HStack(spacing: NotchGrid.gap) {
            // The drawing keeps a fifth of its frame for glow, so it is drawn larger and let hang over.
            Sphere(elongation: reading.panchang.elongation(at: now), stars: false).frame(width: side * 1.25, height: side * 1.25).frame(width: side, height: side)
            VStack(alignment: .leading, spacing: 0) {
                Text(tradition.dateLine(reading.panchang, at: now)).font(.system(size: 12, weight: .medium)).foregroundStyle(Ink.soft).lineLimit(1).minimumScaleFactor(0.7)
                    .help(tradition.dateLineLatin(reading.panchang, at: now)).accessibilityLabel(tradition.dateLineLatin(reading.panchang, at: now))
                Word(tradition.star(star), 40)
                    .help("Today's star is \(tradition.starLatin(star))").accessibilityLabel(tradition.starLatin(star))
                Text(reading.headline).font(.system(size: 15, weight: .semibold)).foregroundStyle(reading.zone)
                    .lineLimit(1).minimumScaleFactor(0.75).help(reading.meaning).padding(.top, 1)
                HStack(spacing: 6) {
                    ForEach(reading.colours, id: \.self) { colour in
                        Circle().fill(Color(colour)).frame(width: 24, height: 24)
                            .help("Wear \(colour.name.lowercased())").accessibilityLabel("Wear \(colour.name)")
                    }
                    Divider().frame(height: 16).padding(.horizontal, 6)
                    ForEach(reading.numbers, id: \.self) { number in
                        Text("\(number)").font(.system(size: 13, weight: .semibold)).monospacedDigit()
                            .frame(width: 24, height: 24).background(.quaternary, in: Circle())
                            .help("Number for today").accessibilityLabel("Number \(number)")
                    }
                }
                .padding(.top, 12)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            RingGauge(value: Double(reading.score) / 100, colour: reading.zone, size: side) {
                VStack(spacing: -1) {
                    Text("\(reading.score)").font(.system(size: 32, weight: .bold)).monospacedDigit()
                    Text(reading.strength.short).font(.system(size: 12, weight: .semibold)).foregroundStyle(reading.zone)
                }
            }
            .help(reading.reasons.joined(separator: "\n"))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Day score \(reading.score) out of 100, \(reading.strength.label)")
        }
    }
}

// MARK: - Chart

public struct ChartPage: View {
    public enum Mode: String, CaseIterable { case birth = "Birth", today = "Today" }
    let reading: DayReading
    let now: Date
    @State private var mode: Mode
    /// The planet under the pointer, shown large.
    @State private var looking: Graha?
    let openReport: () -> Void
    @Environment(\.tradition) private var tradition
    @Environment(\.chartStyle) private var style

    public init(reading: DayReading, now: Date, mode: Mode = .birth, looking: Graha? = nil, openReport: @escaping () -> Void = {}) {
        self.openReport = openReport
        self.reading = reading
        self.now = now
        _mode = State(initialValue: mode)
        _looking = State(initialValue: looking)
    }

    public var body: some View {
        HStack(spacing: NotchGrid.gap) {
            KundliChart(style: style, first: first, hasLagna: reading.chart.lagnaSign != nil, places: places, looking: $looking)
                .frame(width: 130, height: 130)
                .help(reading.chart.lagnaSign == nil ? "Counted from your Moon, because the birth time is unknown" : "Point at a planet")
            ZStack {
                if let looking { close(looking).transition(.blurReplace) } else {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack {
                            GlassTabs(Mode.allCases, picked: $mode, height: 26) { Text($0.rawValue) }
                            Spacer()
                            Button(action: openReport) {
                                Label("Full report", systemImage: "book.pages").font(.system(size: 12, weight: .semibold)).padding(.horizontal, 12).frame(height: 26)
                                    .glass(Capsule(), interactive: true).contentShape(Capsule())
                            }
                            .buttonStyle(.plain).help("Opens in its own window")
                        }
                        Spacer(minLength: 0)
                        if mode == .birth { birth } else { today }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 2)
                    .transition(.blurReplace)
                }
            }
            .animation(.smooth(duration: 0.25), value: looking)
        }
    }

    private var first: Int { reading.chart.lagnaSign ?? reading.chart.moonSign }
    /// The Moon's own light, at birth or now.
    private var elongation: Double {
        guard mode == .birth else { return reading.panchang.elongation(at: now) }
        let gap = reading.chart.longitudes[.moon]! - reading.chart.longitudes[.sun]!
        return gap < 0 ? gap + 360 : gap
    }

    private func close(_ graha: Graha) -> some View {
        let sign = places.first { $0.0 == graha }!.1
        return HStack(spacing: 20) {
            Sphere(graha, elongation: elongation).frame(width: 160, height: 160).padding(-15)
            VStack(alignment: .leading, spacing: tradition.isPlain ? 2 : -4) {
                Word(tradition.graha(graha), 46)
                Text(tradition.isPlain ? "in \(Names.signsEnglish[sign])" : "\(graha.english) in \(Names.signsEnglish[sign])").font(.system(size: 15, weight: .semibold))
                Text("House \((sign - first + 12) % 12 + 1)").font(.system(size: 12)).foregroundStyle(Ink.soft).padding(.top, 7)
            }
            .lineLimit(1).minimumScaleFactor(0.6)
            Spacer(minLength: 0)
        }
    }

    private var places: [(Graha, Int)] {
        mode == .birth ? Graha.allCases.map { ($0, Int(reading.chart.longitudes[$0]! / 30)) } : reading.transits.map { ($0.graha, $0.sign) }
    }

    private var birth: some View {
        let chart = reading.chart
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                fact("Star", chart.isMoonCertain ? tradition.star(chart.nakshatra) : "?",
                     chart.isMoonCertain ? "\(tradition.starLatin(chart.nakshatra)), pada \(chart.pada)" : "Could be \(chart.possibleNakshatras.map { Names.nakshatras[$0] }.joined(separator: " or ")). Add your birth time.")
                fact("Moon", tradition.sign(chart.moonSign), Names.signsEnglish[chart.moonSign])
                fact("Rising", chart.lagnaSign.map { tradition.sign($0) } ?? "?", chart.lagnaSign.map { Names.signsEnglish[$0] } ?? "Needs a birth time")
            }
            if let dasha = reading.dashas.first {
                let part = now.timeIntervalSince(dasha.window.start) / dasha.window.end.timeIntervalSince(dasha.window.start)
                HStack(spacing: 10) {
                    SmallSphere(graha: dasha.lord, size: 24)
                    Text("\(dasha.lord.english) period").font(.system(size: 12, weight: .semibold))
                    Capsule().fill(.white.opacity(0.12)).frame(height: 6)
                        .overlay(alignment: .leading) {
                            GeometryReader { Capsule().fill(Color(dasha.lord.colour)).frame(width: max(8, $0.size.width * min(max(part, 0), 1))) }
                        }
                    Text(dasha.window.end.formatted(.dateTime.year())).font(.system(size: 12, weight: .semibold)).foregroundStyle(Ink.soft)
                }
                .help((reading.dashas.dropFirst().first.map { "\(dasha.lord.name) period, \($0.lord.name) within it" } ?? "") + (reading.sadeSati.map { "\n\($0)" } ?? ""))
            }
        }
    }

    private func fact(_ label: String, _ value: String, _ help: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label).font(.system(size: 11)).foregroundStyle(Ink.soft)
            Word(value, tradition.isPlain ? 26 : 28).accessibilityLabel(help)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .help(help)
    }

    private var today: some View {
        let p = reading.panchang, clock = Clock(p)
        let limbs: [(String, Span, String, Color)] = [
            (tradition.isPlain ? "Moon day" : "Tithi", Panchang.current(p.tithis, at: now), tradition.tithi(Panchang.current(p.tithis, at: now).index), Color(nsColor: .systemYellow)),
            (tradition.isPlain ? "Star" : "Nakshatra", Panchang.current(p.nakshatras, at: now), tradition.star(Panchang.current(p.nakshatras, at: now).index), Ink.mild),
            ("Yoga", Panchang.current(p.yogas, at: now), tradition.yoga(Panchang.current(p.yogas, at: now).index), Ink.good),
            ("Karana", Panchang.current(p.karanas, at: now), tradition.karana(Panchang.current(p.karanas, at: now).index), Color(nsColor: .systemPurple)),
        ]
        return HStack(spacing: 0) {
            ForEach(limbs, id: \.0) { limb in
                VStack(spacing: 7) {
                    RingGauge(value: now.timeIntervalSince(limb.1.start) / limb.1.end.timeIntervalSince(limb.1.start), colour: limb.3, size: 40, line: 4.5) { EmptyView() }
                    Text(limb.2).font(.system(size: 11, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity)
                .help("\(limb.0) \(limb.2), until \(clock.time(limb.1.end))")
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(limb.0) \(limb.2), until \(clock.time(limb.1.end))")
            }
        }
    }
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
    var advice: String { running?.kind.advice ?? next.map { "Free until \($0.kind.name)" } ?? "Free until sunrise" }
}

struct TacticalPage: View {
    let reading: DayReading
    let now: Date
    @Environment(\.tradition) private var tradition

    /// Only the windows people plan around get a place on the bar.
    private var key: [Muhurta] { reading.panchang.muhurtas.filter(\.kind.isOnDial) }

    var body: some View {
        HStack(spacing: NotchGrid.gap) {
            status
            VStack(alignment: .leading, spacing: 0) {
                timeline
                HStack(spacing: 14) {
                    Text("Skip today").foregroundStyle(Ink.soft)
                    Spacer()
                    ForEach(notes) { note in
                        HStack(spacing: 5) {
                            Circle().fill(note.tone.colour).frame(width: 6, height: 6)
                            Text(note.word)
                        }
                        .help("\(note.latin). \(note.english). \(note.why).").accessibilityLabel("\(note.latin), \(note.english)")
                    }
                }
                .font(.system(size: 12, weight: .medium)).lineLimit(1).padding(.top, 10).padding(.bottom, 7)
                GlassGroup(spacing: 8) { HStack(spacing: 8) {
                    ForEach(skips, id: \.self) { caution in
                        let live = caution.window?.contains(now) ?? false
                        HStack(spacing: 7) {
                            Image(systemName: caution.icon).symbolRenderingMode(.hierarchical).font(.system(size: 15, weight: .semibold)).foregroundStyle(live ? .white : Ink.bad)
                            Text(caution.short).font(.system(size: 13, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .padding(.horizontal, 10)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .glass(RoundedRectangle(cornerRadius: 14, style: .continuous), tint: live ? Ink.bad : nil)
                        .help("\(caution.title). \(caution.detail)\n\(caution.why)" + (caution.window.map { "\n" + Clock(reading.panchang).range($0) } ?? ""))
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Skip: \(caution.title)")
                    }
                } }
            }
        }
    }

    /// The direction to avoid has a tile of its own below, so its note is dropped in English, where both read the same.
    private var notes: [DayNote] {
        let list = reading.panchang.notes(tradition, at: now)
        return Array((tradition.isPlain ? list.filter { !$0.word.hasPrefix("Not ") } : list).prefix(2))
    }

    /// Rahu Kaal and Bhadra are already on the bar, so the tiles cover the rest.
    private var skips: [Caution] {
        let open = reading.cautions.filter { $0.window.map { $0.end > now } ?? true }
        let rest = open.filter { !["New starts", "Launches"].contains($0.short) }
        return Array(rest.reduce(into: [Caution]()) { list, c in if !list.contains(where: { $0.short == c.short }) { list.append(c) } }.prefix(3))
    }

    private var status: some View {
        let moment = Moment(reading, at: now), clock = Clock(reading.panchang)
        return RingGauge(value: moment.left, colour: moment.colour, size: NotchGrid.picture) {
            VStack(spacing: 0) {
                Text(moment.word).font(.system(size: 22, weight: .bold))
                Text(Self.span(moment.until.timeIntervalSince(now))).font(.system(size: 12, weight: .semibold)).foregroundStyle(Ink.soft).monospacedDigit()
            }
        }
        .help(moment.running.map { "\($0.kind.name) until \(clock.time($0.window.end)). \($0.kind.advice)." } ?? moment.next.map { "Clear until \($0.kind.name)" } ?? "Clear until sunrise")
    }

    static func span(_ seconds: TimeInterval) -> String {
        let minutes = max(1, Int((seconds / 60).rounded(.up)))
        return minutes < 60 ? "\(minutes)m" : "\(minutes / 60)h \(minutes % 60)m"
    }

    /// Sunrise to sunrise. Red to avoid, green to use, and each one's start beneath.
    private var timeline: some View {
        let p = reading.panchang, clock = Clock(p)
        let length = p.nextSunrise.timeIntervalSince(p.sunrise)
        return GeometryReader { geo in
            let x = { (date: Date) in geo.size.width * CGFloat(min(max(date.timeIntervalSince(p.sunrise) / length, 0), 1)) }
            ZStack(alignment: .topLeading) {
                HStack(spacing: 2) {
                    Capsule().fill(.tertiary).frame(width: max(0, x(p.sunset) - 1))
                    Capsule().fill(.quaternary)
                }
                .frame(height: 10).offset(y: 4)
                // Good windows last, so one inside a long red stretch still shows.
                ForEach(key.sorted { !$0.kind.isGood && $1.kind.isGood }) { muhurta in
                    let from = x(muhurta.window.start), to = x(muhurta.window.end)
                    Capsule().fill(muhurta.kind.isGood ? Ink.good : Ink.bad)
                        .overlay { Capsule().stroke(.black, lineWidth: muhurta.kind.isGood ? 1.5 : 0) }
                        .frame(width: max(10, to - from), height: 10).offset(x: from, y: 4)
                        .help("\(muhurta.kind.name), \(clock.range(muhurta.window))\n\(muhurta.kind.advice)")
                }
                Capsule().fill(.white).frame(width: 4, height: 18).overlay(Capsule().stroke(.black, lineWidth: 1.5).padding(-1.5))
                    .offset(x: min(x(now), geo.size.width - 4))
                ForEach(marks(x), id: \.at) { mark in
                    HStack(spacing: 3) {
                        if let icon = mark.icon { Image(systemName: icon) }
                        Text(mark.text).monospacedDigit()
                    }
                    .font(.system(size: 11, weight: .semibold)).foregroundStyle(mark.colour).fixedSize().offset(x: mark.at, y: 20)
                }
            }
        }
        .frame(height: 34)
    }

    /// Start times under the bar, each at its place or as near as the one before it allows.
    private func marks(_ x: (Date) -> CGFloat) -> [(at: CGFloat, text: String, colour: Color, icon: String?)] {
        let p = reading.panchang, clock = Clock(p)
        var list = key.filter { $0.kind == .rahu || $0.kind == .abhijit }.map { (at: x($0.window.start), text: clock.short($0.window.start), colour: $0.kind.isGood ? Ink.good : Ink.bad, icon: String?.none) }
        list.append((at: x(p.sunset), text: clock.short(p.sunset), colour: Ink.soft, icon: "sunset.fill"))
        list.sort { $0.at < $1.at }
        var free: CGFloat = 0
        return list.map { mark in
            let at = max(mark.at, free)
            free = at + (mark.icon == nil ? 40 : 56)
            return (at, mark.text, mark.colour, mark.icon)
        }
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
        let side = max(0, height - (hasCamera ? 12 : 6))
        if let reading = store.reading {
            HStack {
                MoonDisc(elongation: reading.panchang.elongation(at: store.now))
                    .padding(2).frame(width: side, height: side)
                Rectangle().fill(.black).frame(width: notchWidth - 20).overlay {
                    if !hasCamera {
                        Text(store.tradition.star(Panchang.current(reading.panchang.nakshatras, at: store.now).index))
                            .font(.system(size: min(13, height * 0.48), weight: .semibold)).foregroundStyle(Ink.words).lineLimit(1).minimumScaleFactor(0.6)
                    }
                }
                mark(reading).padding(1).frame(width: side, height: side)
            }
            .frame(height: height, alignment: .center)
        }
    }

    @ViewBuilder
    private func mark(_ reading: DayReading) -> some View {
        if let rahu = reading.panchang.muhurtas.first(where: { $0.kind == .rahu })?.window, rahu.contains(store.now) {
            RingGauge(value: rahu.end.timeIntervalSince(store.now) / rahu.end.timeIntervalSince(rahu.start), colour: Ink.bad, size: height - (hasCamera ? 14 : 8), line: 2.5) { EmptyView() }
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
