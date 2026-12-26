//
//  NaadiNotchView.swift
//  NaadiUI
//
//  What fills the open notch: about 576 x 136 points. Three pages, one per tab.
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
        .padding(.top, 8)
    }

    private var setup: some View {
        HStack(spacing: 24) {
            Sphere(elongation: 70).frame(width: 152, height: 136)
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

/// The three columns every page of the notch shares. Pictures sit flush with the
/// tabs above on the left, and with the settings button on the right.
enum NotchGrid {
    static let picture: CGFloat = 120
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
                Text(tradition.dateLine(reading.panchang, at: now)).type(.note, .medium).foregroundStyle(Ink.soft).lineLimit(1).minimumScaleFactor(0.7)
                    .help(tradition.dateLineLatin(reading.panchang, at: now)).accessibilityLabel(tradition.dateLineLatin(reading.panchang, at: now))
                Word(tradition.star(star), 40)
                    .help("Today's star is \(tradition.starLatin(star))").accessibilityLabel(tradition.starLatin(star))
                Text(reading.headline).type(.body, .semibold).foregroundStyle(reading.zone)
                    .lineLimit(1).minimumScaleFactor(0.75).help(reading.meaning)
                HStack(spacing: 8) {
                    ForEach(reading.colours, id: \.self) { colour in
                        Circle().fill(Color(colour)).frame(width: 24, height: 24)
                            .help("Wear \(colour.name.lowercased())").accessibilityLabel("Wear \(colour.name)")
                    }
                    Divider().frame(height: 16).padding(.horizontal, 8)
                    ForEach(reading.numbers, id: \.self) { number in
                        Text("\(number)").type(.note, .semibold).monospacedDigit()
                            .frame(width: 24, height: 24).background(Ink.raised, in: Circle())
                            .help("Number for today").accessibilityLabel("Number \(number)")
                    }
                }
                .padding(.top, 16)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            RingGauge(value: Double(reading.score) / 100, colour: reading.zone, size: side) {
                VStack(spacing: 0) {
                    Text("\(reading.score)").type(.large, .bold).monospacedDigit().frame(height: 36) // drawn
                    Text(reading.strength.short).type(.note, .semibold).foregroundStyle(reading.zone)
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
                .frame(width: NotchGrid.picture, height: NotchGrid.picture)
                .help(reading.chart.lagnaSign == nil ? "Counted from your Moon, because the birth time is unknown" : "Point at a planet")
            ZStack {
                if let looking { close(looking).transition(.blurReplace) } else {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack {
                            GlassTabs(Mode.allCases, picked: $mode, height: 24) { Text($0.rawValue) }
                            Spacer()
                            Button(action: openReport) {
                                Label("Full report", systemImage: "book.pages").type(.note, .semibold).padding(.horizontal, 16).frame(height: 24)
                                    .glass(Capsule(), interactive: true).contentShape(Capsule())
                            }
                            .buttonStyle(Press()).help("Opens in its own window")
                        }
                        Spacer(minLength: 0)
                        if mode == .birth { birth } else { today }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 4)
                    .transition(.blurReplace)
                }
            }
            .animation(Glide.quick, value: looking)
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
        return HStack(spacing: 24) {
            Sphere(graha, elongation: elongation).frame(width: 160, height: 160).padding(-16)
            VStack(alignment: .leading, spacing: tradition.isPlain ? 0 : -4) {
                Word(tradition.graha(graha), 46)
                Text(tradition.isPlain ? "in \(Names.signsEnglish[sign])" : "\(graha.english) in \(Names.signsEnglish[sign])").type(.body, .semibold)
                Text("House \((sign - first + 12) % 12 + 1)").type(.note).foregroundStyle(Ink.soft).padding(.top, 8)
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
        return VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 16) {
                fact("Star", chart.isMoonCertain ? tradition.star(chart.nakshatra) : "?",
                     chart.isMoonCertain ? "\(tradition.starLatin(chart.nakshatra)), pada \(chart.pada)" : "Could be \(chart.possibleNakshatras.map { Names.nakshatras[$0] }.joined(separator: " or ")). Add your birth time.")
                fact("Moon", tradition.sign(chart.moonSign), Names.signsEnglish[chart.moonSign])
                fact("Rising", chart.lagnaSign.map { tradition.sign($0) } ?? "?", chart.lagnaSign.map { Names.signsEnglish[$0] } ?? "Needs a birth time")
            }
            if let dasha = reading.dashas.first {
                let part = now.timeIntervalSince(dasha.window.start) / dasha.window.end.timeIntervalSince(dasha.window.start)
                HStack(spacing: 8) {
                    SmallSphere(graha: dasha.lord, size: 24)
                    Text("\(dasha.lord.english) period").type(.note, .semibold)
                    Capsule().fill(Ink.raised).frame(height: 8)
                        .overlay(alignment: .leading) {
                            GeometryReader { Capsule().fill(Color(dasha.lord.colour)).frame(width: max(8, $0.size.width * min(max(part, 0), 1))) }
                        }
                    Text(dasha.window.end.formatted(.dateTime.year())).type(.note, .semibold).foregroundStyle(Ink.soft)
                }
                .help((reading.dashas.dropFirst().first.map { "\(dasha.lord.name) period, \($0.lord.name) within it" } ?? "") + (reading.sadeSati.map { "\n\($0)" } ?? ""))
            }
        }
    }

    private func fact(_ label: String, _ value: String, _ help: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label).type(.caption).foregroundStyle(Ink.soft)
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
                VStack(spacing: 8) {
                    RingGauge(value: now.timeIntervalSince(limb.1.start) / limb.1.end.timeIntervalSince(limb.1.start), colour: limb.3, size: 40, line: 4) { EmptyView() }
                    Text(limb.2).type(.caption, .semibold).lineLimit(1).minimumScaleFactor(0.7)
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
                HStack(spacing: 16) {
                    Text("Skip today").foregroundStyle(Ink.soft)
                    Spacer()
                    ForEach(notes) { note in
                        HStack(spacing: 4) {
                            Circle().fill(note.tone.colour).frame(width: 8, height: 8)
                            Text(note.word)
                        }
                        .help("\(note.latin). \(note.english). \(note.why).").accessibilityLabel("\(note.latin), \(note.english)")
                    }
                }
                .type(.note, .medium).lineLimit(1).padding(.top, 8).padding(.bottom, 8)
                GlassGroup(spacing: 8) { HStack(spacing: 8) {
                    ForEach(skips, id: \.self) { caution in
                        let live = caution.window?.contains(now) ?? false
                        HStack(spacing: 8) {
                            Image(systemName: caution.icon).symbolRenderingMode(.hierarchical).type(.body, .semibold).foregroundStyle(live ? .white : Ink.bad)
                            Text(caution.short).type(.note, .semibold).lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .padding(.horizontal, 8)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .glass(RoundedRectangle(cornerRadius: 16, style: .continuous), tint: live ? Ink.bad : nil)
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
                Text(moment.word).type(.heading, .bold)
                Text(Self.span(moment.until.timeIntervalSince(now))).type(.note, .semibold).foregroundStyle(Ink.soft).monospacedDigit()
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
                HStack(spacing: 4) {
                    Capsule().fill(.white.opacity(0.24)).frame(width: max(0, x(p.sunset) - 1))
                    Capsule().fill(Ink.raised)
                }
                .frame(height: 8).offset(y: 4)
                // Good windows last, so one inside a long red stretch still shows.
                ForEach(key.sorted { !$0.kind.isGood && $1.kind.isGood }) { muhurta in
                    let from = x(muhurta.window.start), to = x(muhurta.window.end)
                    Capsule().fill(muhurta.kind.isGood ? Ink.good : Ink.bad)
                        .overlay { Capsule().stroke(.black, lineWidth: muhurta.kind.isGood ? 2 : 0) }
                        .frame(width: max(8, to - from), height: 8).offset(x: from, y: 4)
                        .help("\(muhurta.kind.name), \(clock.range(muhurta.window))\n\(muhurta.kind.advice)")
                }
                Capsule().fill(.white).frame(width: 4, height: 16).overlay(Capsule().stroke(.black, lineWidth: 2).padding(-2)) // drawn
                    .offset(x: min(x(now), geo.size.width - 4))
                ForEach(marks(x), id: \.at) { mark in
                    HStack(spacing: 4) {
                        if let icon = mark.icon { Image(systemName: icon) }
                        Text(mark.text).monospacedDigit()
                    }
                    .type(.caption, .semibold).foregroundStyle(mark.colour).fixedSize().offset(x: mark.at, y: 20)
                }
            }
        }
        .frame(height: 32)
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
