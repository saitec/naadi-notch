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

    public init(store: NaadiStore = .shared, page: NaadiPage = .today, openSettings: @escaping () -> Void) {
        self.store = store
        self.page = page
        self.openSettings = openSettings
    }

    public var body: some View { content.alwaysActive() }

    @ViewBuilder private var content: some View {
        Group {
            if let reading = store.reading {
                switch page {
                case .today: TodayPage(reading: reading, now: store.now)
                case .chart: ChartPage(reading: reading, now: store.now)
                case .tactical: TacticalPage(reading: reading, now: store.now)
                }
            } else {
                setup
            }
        }
        .foregroundStyle(Ink.words)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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

/// The system's circular gauge at any size. Drawn, because scaling the real one blurs it.
struct RingGauge<Center: View>: View {
    let value: Double
    let colour: Color
    var scale: CGFloat = 1
    @ViewBuilder let center: Center

    var body: some View {
        ZStack {
            Group {
                Circle().stroke(colour.opacity(0.28), lineWidth: 5.6 * scale)
                Circle().trim(from: 0, to: min(max(value, 0), 1)).stroke(colour, style: StrokeStyle(lineWidth: 5.6 * scale, lineCap: .round)).rotationEffect(.degrees(-90))
            }
            .frame(width: 52.4 * scale, height: 52.4 * scale)
            center
        }
        .animation(.smooth(duration: 0.6), value: value)
    }
}

// MARK: - Today

struct TodayPage: View {
    let reading: DayReading
    let now: Date

    var body: some View {
        HStack(spacing: 18) {
            Sphere(elongation: reading.panchang.elongation(at: now))
                .frame(width: 168)
                .padding(.vertical, -6)
            VStack(alignment: .leading, spacing: 9) {
                VStack(alignment: .leading, spacing: 0) {
                    let star = Panchang.current(reading.panchang.nakshatras, at: now).index
                    Text(Names.nakshatrasDevanagari[star]).font(.display(46)).lineLimit(1).minimumScaleFactor(0.5)
                        .help("Today's star is \(Names.nakshatras[star])").accessibilityLabel(Names.nakshatras[star])
                    Text(reading.headline).font(.system(size: 15, weight: .semibold)).foregroundStyle(reading.zone)
                        .lineLimit(1).minimumScaleFactor(0.75).help(reading.meaning)
                }
                GlassGroup(spacing: 4) { HStack(spacing: 8) {
                    ForEach(reading.colours, id: \.self) { colour in
                        Circle().fill(Color(colour)).frame(width: 32, height: 32)
                            .help("Wear \(colour.name.lowercased())")
                            .accessibilityLabel("Wear \(colour.name)")
                    }
                    Capsule().fill(.white.opacity(0.18)).frame(width: 2, height: 20).padding(.horizontal, 3)
                    ForEach(reading.numbers, id: \.self) { number in
                        Text("\(number)")
                            .font(.system(size: 16, weight: .bold))
                            .frame(width: 32, height: 32)
                            .background(Ink.wash, in: Circle())
                            .glass(Circle())
                            .help("Number for today")
                    }
                } }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            RingGauge(value: Double(reading.score) / 100, colour: reading.zone, scale: 2.15) {
                VStack(spacing: -2) {
                    Text("\(reading.score)").font(.system(size: 34, weight: .bold)).monospacedDigit()
                    Text(reading.strength.short).font(.system(size: 10, weight: .semibold)).foregroundStyle(reading.zone)
                }
            }
            .frame(width: 134, height: 134)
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

    public init(reading: DayReading, now: Date, mode: Mode = .birth, looking: Graha? = nil) {
        self.reading = reading
        self.now = now
        _mode = State(initialValue: mode)
        _looking = State(initialValue: looking)
    }

    public var body: some View {
        HStack(spacing: 28) {
            Kundli(first: first, places: places, looking: $looking)
                .frame(width: 138, height: 138)
                .help(reading.chart.lagnaSign == nil ? "Counted from your Moon, because the birth time is unknown" : "North Indian chart, counted from your rising sign")
            ZStack {
                if let looking { close(looking).transition(.blurReplace) } else {
                    VStack(alignment: .leading, spacing: 0) {
                        Picker("Chart", selection: $mode.animation(.smooth)) {
                            ForEach(Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented).labelsHidden().fixedSize()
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
            Sphere(graha, elongation: elongation).frame(width: 172, height: 172).padding(-17)
            VStack(alignment: .leading, spacing: -4) {
                Text(Names.grahaDevanagari(graha)).font(.display(46))
                Text("\(graha.english) in \(Names.signsEnglish[sign])").font(.system(size: 15, weight: .semibold))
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
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 0) {
                fact("Star", chart.isMoonCertain ? Names.nakshatrasDevanagari[chart.nakshatra] : "?",
                     chart.isMoonCertain ? "\(Names.nakshatras[chart.nakshatra]), pada \(chart.pada)" : "Could be \(chart.possibleNakshatras.map { Names.nakshatras[$0] }.joined(separator: " or ")). Add your birth time.")
                fact("Moon", Names.signsDevanagari[chart.moonSign], Names.signsEnglish[chart.moonSign])
                fact("Rising", chart.lagnaSign.map { Names.signsDevanagari[$0] } ?? "?", chart.lagnaSign.map { Names.signsEnglish[$0] } ?? "Needs a birth time")
            }
            if let dasha = reading.dashas.first {
                let part = now.timeIntervalSince(dasha.window.start) / dasha.window.end.timeIntervalSince(dasha.window.start)
                HStack(spacing: 10) {
                    SmallSphere(graha: dasha.lord, size: 24)
                    Text(dasha.lord.name).font(.system(size: 12, weight: .semibold))
                    Capsule().fill(.white.opacity(0.12)).frame(height: 8)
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
            Text(value).font(.display(30)).lineLimit(1).minimumScaleFactor(0.45).accessibilityLabel(help)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .help(help)
    }

    private var today: some View {
        let p = reading.panchang, clock = Clock(p)
        let limbs: [(String, Span, String, Color)] = [
            ("Tithi", Panchang.current(p.tithis, at: now), Names.tithi(Panchang.current(p.tithis, at: now).index), Ink.words),
            ("Nakshatra", Panchang.current(p.nakshatras, at: now), Names.nakshatras[Panchang.current(p.nakshatras, at: now).index], Ink.mild),
            ("Yoga", Panchang.current(p.yogas, at: now), Names.yogas[Panchang.current(p.yogas, at: now).index], Ink.good),
            ("Karana", Panchang.current(p.karanas, at: now), Names.karana(Panchang.current(p.karanas, at: now).index), Color(Graha.saturn.colour)),
        ]
        return HStack(spacing: 0) {
            ForEach(limbs, id: \.0) { limb in
                VStack(spacing: 7) {
                    RingGauge(value: now.timeIntervalSince(limb.1.start) / limb.1.end.timeIntervalSince(limb.1.start), colour: limb.3, scale: 0.85) { EmptyView() }
                        .frame(width: 50, height: 50)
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

/// North Indian kundli: houses hold still, first house top centre, counting
/// anticlockwise. Point at a planet to see it up close.
struct Kundli: View {
    let first: Int
    let places: [(Graha, Int)]
    @Binding var looking: Graha?

    private static let centres: [CGPoint] = [
        .init(x: 0.5, y: 0.26), .init(x: 0.25, y: 0.105), .init(x: 0.105, y: 0.25), .init(x: 0.26, y: 0.5), .init(x: 0.105, y: 0.75), .init(x: 0.25, y: 0.895),
        .init(x: 0.5, y: 0.74), .init(x: 0.75, y: 0.895), .init(x: 0.895, y: 0.75), .init(x: 0.74, y: 0.5), .init(x: 0.895, y: 0.25), .init(x: 0.75, y: 0.105),
    ]

    var body: some View {
        GeometryReader { geo in
            let side = geo.size.width
            ZStack {
                Path { p in
                    // First house, lit softly so the eye knows where to start.
                    p.addLines([CGPoint(x: side / 2, y: 0), CGPoint(x: side * 0.75, y: side * 0.25), CGPoint(x: side / 2, y: side / 2), CGPoint(x: side * 0.25, y: side * 0.25)])
                    p.closeSubpath()
                }
                .fill(.white.opacity(0.12))
                Path { p in
                    p.addRoundedRect(in: CGRect(x: 0, y: 0, width: side, height: side), cornerSize: CGSize(width: 16, height: 16), style: .continuous)
                    p.move(to: CGPoint(x: 4, y: 4)); p.addLine(to: CGPoint(x: side - 4, y: side - 4))
                    p.move(to: CGPoint(x: side - 4, y: 4)); p.addLine(to: CGPoint(x: 4, y: side - 4))
                    p.addLines([CGPoint(x: side / 2, y: 0), CGPoint(x: side, y: side / 2), CGPoint(x: side / 2, y: side), CGPoint(x: 0, y: side / 2)])
                    p.closeSubpath()
                }
                .stroke(Ink.line, lineWidth: 1)
                .background { RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Ink.wash) }
                ForEach(places, id: \.0) { graha, sign in
                    let house = (sign - first + 12) % 12
                    let group = places.filter { $0.1 == sign }.map(\.0)
                    SmallSphere(graha: graha, size: Self.size(group.count) * (graha == .saturn && group.count > 3 ? 0.72 : 1))
                        .scaleEffect(looking == graha ? 1.35 : 1).animation(.easeOut(duration: 0.12), value: looking)
                        .contentShape(Circle())
                        .onHover { if $0 { looking = graha } else if looking == graha { looking = nil } }
                        .position(spot(house, group.firstIndex(of: graha)!, of: group.count, side))
                        .help("\(graha.name) in \(Names.signs[sign]), house \(house + 1)")
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(places.map { "\($0.0.english) in \(Names.signsEnglish[$0.1])" }.joined(separator: ", "))
    }

    private static func size(_ count: Int) -> CGFloat { count > 4 ? 11.5 : count > 3 ? 13 : 16 }

    /// Packs a house. The eight triangles get their longest row along the outer edge.
    private func spot(_ house: Int, _ i: Int, of count: Int, _ side: CGFloat) -> CGPoint {
        let c = Self.centres[house], step = Self.size(count) + (count > 3 ? 1.5 : 2)
        let tall = [2, 4, 8, 10].contains(house), triangle = house % 3 != 0
        let perLine = count <= 3 ? 3 : count > 5 || !triangle ? 4 : 3
        let line = i / perLine, inLine = min(count - line * perLine, perLine), lines = (count + perLine - 1) / perLine
        let along = (CGFloat(i % perLine) - CGFloat(inLine - 1) / 2) * step
        guard triangle, count > 3 else {
            let across = (CGFloat(line) - CGFloat(lines - 1) / 2) * step
            return CGPoint(x: c.x * side + (tall ? across : along), y: c.y * side + (tall ? along : across))
        }
        let depth = 9 + CGFloat(line) * step
        if tall { return CGPoint(x: c.x < 0.5 ? depth : side - depth, y: c.y * side + along) }
        return CGPoint(x: c.x * side + along, y: c.y < 0.5 ? depth : side - depth)
    }
}

// MARK: - Tactical

struct TacticalPage: View {
    let reading: DayReading
    let now: Date

    /// Only the windows people plan around get a place on the bar.
    private var key: [Muhurta] { reading.panchang.muhurtas.filter(\.kind.isOnDial) }

    var body: some View {
        HStack(spacing: 24) {
            status.frame(width: 134, height: 134)
            VStack(alignment: .leading, spacing: 5) {
                timeline
                Text("Skip").font(.system(size: 11, weight: .semibold)).foregroundStyle(Ink.soft)
                GlassGroup(spacing: 4) { HStack(spacing: 8) {
                    ForEach(skips, id: \.self) { caution in
                        let live = caution.window?.contains(now) ?? false
                        VStack(spacing: 4) {
                            Image(systemName: caution.icon).font(.system(size: 18, weight: .medium)).foregroundStyle(live ? .white : Ink.bad).frame(height: 21)
                            Text(caution.short).font(.system(size: 12, weight: .medium)).lineLimit(1).minimumScaleFactor(0.75)
                        }
                        .padding(.horizontal, 8)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(live ? Ink.bad : Ink.wash, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .glass(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .help("\(caution.title). \(caution.detail)\n\(caution.why)" + (caution.window.map { "\n" + Clock(reading.panchang).range($0) } ?? ""))
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Skip: \(caution.title)")
                    }
                } }
            }
        }
    }

    /// Rahu Kaal and Bhadra are already on the bar, so the tiles cover the rest.
    private var skips: [Caution] {
        let open = reading.cautions.filter { $0.window.map { $0.end > now } ?? true }
        let rest = open.filter { !["New starts", "Launches"].contains($0.short) }
        return Array(rest.reduce(into: [Caution]()) { list, c in if !list.contains(where: { $0.short == c.short }) { list.append(c) } }.prefix(3))
    }

    private var status: some View {
        let active = key.filter { $0.window.contains(now) }
        let current = active.first { !$0.kind.isGood } ?? active.first
        let next = key.filter { !$0.kind.isGood && $0.window.start > now }.min { $0.window.start < $1.window.start }
        let colour = current.map { $0.kind.isGood ? Ink.good : Ink.bad } ?? Ink.words
        let until = current?.window.end ?? next?.window.start ?? reading.panchang.nextSunrise
        let from = current?.window.start ?? key.filter { $0.window.end <= now }.map(\.window.end).max() ?? reading.panchang.sunrise
        return RingGauge(value: until.timeIntervalSince(now) / max(until.timeIntervalSince(from), 1), colour: colour, scale: 2.15) {
            VStack(spacing: 0) {
                Text(current.map { $0.kind.isGood ? "Go" : "Wait" } ?? "Clear").font(.system(size: 22, weight: .bold))
                Text(Self.span(until.timeIntervalSince(now))).font(.system(size: 12, weight: .semibold)).foregroundStyle(colour).monospacedDigit()
            }
        }
        .help(current.map { "\($0.kind.name) until \(Clock(reading.panchang).time($0.window.end)). \($0.kind.advice)." } ?? next.map { "Clear until \($0.kind.name)" } ?? "Clear until sunrise")
    }

    static func span(_ seconds: TimeInterval) -> String {
        let minutes = max(1, Int((seconds / 60).rounded(.up)))
        return minutes < 60 ? "\(minutes)m" : "\(minutes / 60)h \(minutes % 60)m"
    }

    private var timeline: some View {
        let p = reading.panchang, clock = Clock(p)
        let length = p.nextSunrise.timeIntervalSince(p.sunrise)
        return GeometryReader { geo in
            let x = { (date: Date) in geo.size.width * CGFloat(min(max(date.timeIntervalSince(p.sunrise) / length, 0), 1)) }
            ZStack(alignment: .topLeading) {
                HStack(spacing: 3) {
                    Capsule().fill(.white.opacity(0.24)).frame(width: max(0, x(p.sunset) - 1.5))
                    Capsule().fill(.white.opacity(0.11))
                }
                .frame(height: 14).offset(y: 18)
                ForEach(key) { muhurta in
                    let from = x(muhurta.window.start), to = x(muhurta.window.end)
                    Capsule().fill(muhurta.kind.isGood ? Ink.good : Ink.bad)
                        .frame(width: max(14, to - from), height: 14).offset(x: from, y: 18)
                        .help("\(muhurta.kind.name), \(clock.range(muhurta.window))\n\(muhurta.kind.advice)")
                    // Avoid above the bar, good below, so neighbours don't collide.
                    if muhurta.kind == .rahu || muhurta.kind == .abhijit {
                        Text(clock.short(muhurta.window.start)).font(.system(size: 11, weight: .semibold)).monospacedDigit()
                            .foregroundStyle(muhurta.kind.isGood ? Ink.good : Ink.bad)
                            .fixedSize().offset(x: from, y: muhurta.kind.isGood ? 35 : 1)
                    }
                }
                Capsule().fill(.white).frame(width: 4, height: 24).overlay(Capsule().stroke(.black, lineWidth: 1.5).padding(-1.5))
                    .offset(x: min(x(now), geo.size.width - 4), y: 13)
                Image(systemName: "sunset.fill").font(.system(size: 11)).foregroundStyle(Ink.soft)
                    .offset(x: x(p.sunset) - 7, y: 1).help("Sunset \(clock.time(p.sunset))")
            }
        }
        .frame(height: 50)
    }
}

// MARK: - Closed notch

/// Two small marks either side of the camera: tonight's Moon, and the day's
/// number on its colour. In Rahu Kaal the number becomes a draining red ring.
public struct NaadiClosedView: View {
    @ObservedObject var store: NaadiStore
    let notchWidth: CGFloat
    let height: CGFloat

    public init(store: NaadiStore = .shared, notchWidth: CGFloat, height: CGFloat) {
        self.store = store
        self.notchWidth = notchWidth
        self.height = height
    }

    public var body: some View {
        let side = max(0, height - 12)
        if let reading = store.reading {
            HStack {
                MoonDisc(elongation: reading.panchang.elongation(at: store.now))
                    .padding(2).frame(width: side, height: side)
                Rectangle().fill(.black).frame(width: notchWidth - 20)
                mark(reading).padding(1).frame(width: side, height: side)
            }
            .frame(height: height, alignment: .center)
        }
    }

    @ViewBuilder
    private func mark(_ reading: DayReading) -> some View {
        if let rahu = reading.panchang.muhurtas.first(where: { $0.kind == .rahu })?.window, rahu.contains(store.now) {
            RingGauge(value: rahu.end.timeIntervalSince(store.now) / rahu.end.timeIntervalSince(rahu.start), colour: Ink.bad, scale: 0.34) { EmptyView() }
                .accessibilityLabel("Rahu Kaal is on")
        } else {
            ZStack {
                Circle().fill(Color(reading.colours[0]))
                Text("\(reading.numbers[0])").font(.system(size: 11, weight: .bold)).foregroundStyle(.black)
            }
            .accessibilityLabel("Today's colour \(reading.colours[0].name), number \(reading.numbers[0])")
        }
    }
}
