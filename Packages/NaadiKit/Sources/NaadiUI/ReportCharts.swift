//
//  ReportCharts.swift
//  NaadiUI
//
//  The drawings in the in-depth report. Swift Charts where there is an axis,
//  shapes where there is a circle, lit spheres wherever there is a planet.
//

import Charts
import NaadiKit
import SwiftUI

extension Graha { var tint: Color { Color(colour) } }

/// The length of a year, for spans of time on a chart.
private let yearSeconds = 365.25 * 86400

extension House {
    var name: HouseName { HouseName.all[number - 1] }
}

// MARK: - Arriving

/// Draws itself in once it has been scrolled into view: 0, then 1.
struct Arrive<Content: View>: View {
    @ViewBuilder let content: (Double) -> Content
    @State private var shown = false
    @Environment(\.naadiStill) private var still
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        content(shown || still || reduceMotion ? 1 : 0)
            .animation(Glide.drift, value: shown)
            .onGeometryChange(for: Bool.self) { $0.frame(in: .scrollView).minY < ($0.bounds(of: .scrollView)?.height ?? 900) * 0.8 } action: { if $0 { shown = true } }
    }
}

private struct Rise: ViewModifier {
    @Environment(\.naadiStill) private var still
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let calm = still || reduceMotion
        content.scrollTransition(.animated(Glide.turn).threshold(.visible(0.12))) { view, phase in
            view.opacity(calm || phase != .bottomTrailing ? 1 : 0).offset(y: calm || phase != .bottomTrailing ? 0 : 36).scaleEffect(calm || phase != .bottomTrailing ? 1 : 0.97)
        }
    }
}

extension View {
    /// Comes up from below as it scrolls in.
    func rises() -> some View { modifier(Rise()) }
    /// One quiet surface for everything that needs one.
    func panel(_ padding: CGFloat = 24) -> some View {
        modifier(Panel(padding: padding))
    }
}

private struct Panel: ViewModifier {
    let padding: CGFloat
    @Environment(\.fillsRow) private var fills
    func body(content: Content) -> some View {
        content.padding(padding).frame(maxHeight: fills ? .infinity : nil, alignment: .topLeading).background(Ink.wash, in: .corner(Corner.large)).environment(\.fillsRow, false)
    }
}

/// Panels side by side that end on the same line.
struct Level<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        HStack(alignment: .top, spacing: 16) { content }.environment(\.fillsRow, true).fixedSize(horizontal: false, vertical: true)
    }
}

private struct FillsRowKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    /// A panel in a `Level` takes the height of its row.
    fileprivate var fillsRow: Bool {
        get { self[FillsRowKey.self] }
        set { self[FillsRowKey.self] = newValue }
    }
}

// MARK: - A ring of sky

// MARK: - Five measures

/// A soft pentagon: how far out each corner reaches is how strong that measure is.
struct Radar: View {
    let measures: [Measure]
    let colour: Color
    let progress: Double

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height), r = side * 0.34, n = measures.count
            let centre = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            ZStack {
                ForEach([1.0, 0.66, 0.33], id: \.self) { ring in
                    Corners(values: Array(repeating: ring, count: n), progress: 1).stroke(Ink.line.opacity(ring == 1 ? 1 : 0.5), lineWidth: 1).frame(width: 2 * r, height: 2 * r)
                }
                Corners(values: measures.map { max($0.value, 0.06) }, progress: progress).fill(colour.opacity(0.32)).frame(width: 2 * r, height: 2 * r)
                Corners(values: measures.map { max($0.value, 0.06) }, progress: progress).stroke(colour, style: StrokeStyle(lineWidth: 2.5, lineJoin: .round)).frame(width: 2 * r, height: 2 * r)
                ForEach(Array(measures.enumerated()), id: \.offset) { i, one in
                    let a = Double(i) / Double(n) * 2 * .pi - .pi / 2
                    VStack(spacing: 0) {
                        Text(one.kind.name).type(.note, .semibold)
                        Text(one.text).type(.caption).foregroundStyle(Ink.soft).monospacedDigit()
                    }
                    .fixedSize().help(one.kind.line)
                    .position(x: centre.x + cos(a) * r * 1.38, y: centre.y + sin(a) * r * 1.26)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(measures.map { "\($0.kind.name) \($0.text)" }.joined(separator: ", "))
    }
}

private struct Corners: Shape {
    let values: [Double]
    var progress: Double
    var animatableData: Double { get { progress } set { progress = newValue } }

    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.addLines(values.enumerated().map { i, v in
            let a = Double(i) / Double(values.count) * 2 * .pi - .pi / 2, r = rect.width / 2 * v * progress
            return CGPoint(x: rect.midX + cos(a) * r, y: rect.midY + sin(a) * r)
        })
        p.closeSubpath()
        return p
    }
}

// MARK: - Ashtakavarga

/// Every planet's points in every house, as dots that grow.
struct PointsGrid: View {
    let depth: Depth
    let first: Int
    let progress: Double

    var body: some View {
        Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            ForEach(Graha.allCases.prefix(7), id: \.self) { graha in
                GridRow {
                    HStack(spacing: 8) { SmallSphere(graha: graha, size: 20); Text(graha.english).type(.note, .medium); Spacer(minLength: 0) }.frame(width: 96)
                    ForEach(0..<12, id: \.self) { house in
                        cell(graha, house)
                    }
                }
            }
            GridRow {
                Text("House").type(.note).foregroundStyle(Ink.soft).frame(width: 96, alignment: .leading)
                ForEach(1...12, id: \.self) { Text("\($0)").type(.note).foregroundStyle(Ink.soft).monospacedDigit() }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Points of the seven planets in the twelve houses")
    }

    private func cell(_ graha: Graha, _ house: Int) -> some View {
        let n = depth.points[graha]![(first + house) % 12]
        return RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Ink.wash)
            .overlay { Text("\(n)").type(.note, .semibold).monospacedDigit().foregroundStyle(Ink.words).padding(.bottom, 4) }
            .overlay(alignment: .bottomLeading) { GeometryReader { geo in Capsule().fill(graha.tint).frame(width: geo.size.width * Double(n) / 8 * progress, height: 4).frame(maxHeight: .infinity, alignment: .bottomLeading) }.padding(4) }
            .frame(height: 40).help("\(graha.english) has \(n) of 8 points in your \((house + 1).ordinal) house")
    }
}

/// All seven together, house by house, against the average.
struct TotalBars: View {
    let depth: Depth
    let first: Int
    let progress: Double

    var body: some View {
        Chart {
            // Behind the bars, so no number has a line through it.
            RuleMark(y: .value("Average", 28)).lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 4])).foregroundStyle(Ink.soft)
            ForEach(0..<12, id: \.self) { house in
                let n = depth.total[(first + house) % 12]
                BarMark(x: .value("House", "\(house + 1)"), y: .value("Points", Double(n) * progress), width: .ratio(0.72))
                    .foregroundStyle(Color(white: n >= 28 ? 0.8 : 0.32)).clipShape(.rect(cornerRadius: 8, style: .continuous))
                    .annotation(position: .overlay, alignment: .top, spacing: 0) { Text("\(n)").type(.note, .bold).monospacedDigit().foregroundStyle(n >= 28 ? Color.black : Ink.words).padding(.top, 8).opacity(progress) }
            }
        }
        .chartYScale(domain: 0...46).chartYAxis(.hidden)
        .chartXAxis { AxisMarks { value in AxisValueLabel { if let n = value.as(String.self), let i = Int(n) { Text(n).type(.note, .semibold).foregroundStyle(Ink.soft).help(HouseName.all[i - 1].title).accessibilityLabel(HouseName.all[i - 1].title) } } } }
    }
}

// MARK: - Who looks at whom

/// Seven planets round a table. A line is a glance, or a shared sign when dashed; its colour is how the first feels.
struct GlanceWeb: View {
    let analysis: ChartAnalysis
    let depth: Depth
    let progress: Double
    @State private var under: Graha?

    private var lines: [(from: Graha, to: Graha)] {
        Graha.allCases.prefix(7).flatMap { a in Graha.allCases.filter { b in
            b != a && ChartAnalysis.glances(a).contains((analysis[b].sign - analysis[a].sign + 12) % 12 + 1)
        }.map { (a, $0) } }
    }

    /// Rahu and Ketu are looked at, but nobody has a view of them.
    private func regard(_ from: Graha, _ to: Graha) -> Regard { to.rawValue < 7 ? depth.regard(from, to) : .neutral }

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height), r = side * 0.36, centre = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            let at = { (graha: Graha) -> CGPoint in
                let a = Double(graha.rawValue) / 9 * 2 * .pi - .pi / 2
                return CGPoint(x: centre.x + cos(a) * r, y: centre.y + sin(a) * r)
            }
            ZStack {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    let on = under == nil || under == line.from, a = at(line.from), b = at(line.to)
                    let pull = CGPoint(x: (a.x + b.x) * 0.275 + centre.x * 0.45, y: (a.y + b.y) * 0.275 + centre.y * 0.45)
                    let width: CGFloat = on && under != nil ? 4 : 3
                    Path { p in p.move(to: a); p.addQuadCurve(to: b, control: pull) }
                        .trim(from: 0, to: progress).stroke(regard(line.from, line.to).tint.opacity(on ? 0.95 : 0.1), style: StrokeStyle(lineWidth: width, lineCap: .round))
                }
                ForEach(Graha.allCases, id: \.self) { graha in
                    VStack(spacing: 8) {
                        SmallSphere(graha: graha, size: side * 0.10).scaleEffect(under == graha ? 1.12 : 1)
                        Text(graha.english).type(.note, .semibold)
                    }
                    .padding(8).background(Ink.page, in: .rect(cornerRadius: 16))
                    .onHover { under = $0 ? graha : nil }
                    .position(at(graha))
                }
            }
            .animation(Glide.quick, value: under)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lines.map { "\($0.from.english) looks at \($0.to.english), \(regard($0.from, $0.to).label)" }.joined(separator: ". "))
    }
}

/// What the five colours of opinion mean.
struct RegardKey: View {
    var body: some View {
        HStack(spacing: 8) { ForEach([Regard.great, .friend, .neutral, .rival, .bitter], id: \.self) { one in HStack(spacing: 4) { Image(systemName: one.symbol).type(.caption, .bold).foregroundStyle(one.tint); Text(one.label).type(.note).lineLimit(1) } } }
    }
}

extension Regard {
    /// Colour is never the only sign.
    var symbol: String {
        switch self {
        case .great: return "heart.fill"
        case .friend: return "plus"
        case .neutral: return "circle"
        case .rival: return "minus"
        case .bitter: return "xmark"
        }
    }

    var tint: Color {
        switch self {
        case .great: return Ink.good
        case .friend: return Color(nsColor: .systemMint)
        case .neutral: return Color(nsColor: .systemGray)
        case .rival: return Ink.mild
        case .bitter: return Ink.bad
        }
    }
}

/// Pick a planet and read whom it likes. The names are always there, because small planets look alike.
struct Friends: View {
    let depth: Depth
    @State private var picked = Graha.sun

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 0) {
                ForEach(Graha.allCases.prefix(7), id: \.self) { one in
                    Button { withAnimation(Glide.quick) { picked = one } } label: {
                        VStack(spacing: 4) {
                            SmallSphere(graha: one, size: 24).frame(height: 24)
                            Text(one.english).type(.caption, .semibold).foregroundStyle(one == picked ? Ink.words : Ink.soft).lineLimit(1).fixedSize()
                        }
                        .frame(maxWidth: .infinity).frame(height: 56).background(one == picked ? Ink.raised : .clear, in: .rect(cornerRadius: 8, style: .continuous)).contentShape(Rectangle())
                    }
                    .buttonStyle(Press()).accessibilityAddTraits(one == picked ? .isSelected : [])
                }
            }
            FriendTable(graha: picked, depth: depth)
        }
    }
}

/// One planet and the other six: what it thinks of each, and what each thinks of it.
struct FriendTable: View {
    let graha: Graha
    let depth: Depth

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) { Spacer(); Text("Its view").frame(width: 112, alignment: .leading); Text("Their view").frame(width: 112, alignment: .leading) }.type(.body).foregroundStyle(Ink.soft)
            ForEach(Graha.allCases.prefix(7).filter { $0 != graha }, id: \.self) { other in
                HStack(spacing: 16) {
                    SmallSphere(graha: other, size: 24).frame(width: 32)
                    Text(other.english).type(.lead, .medium)
                    Spacer(minLength: 0)
                    HStack(spacing: 0) { said(depth.regard(graha, other)); said(depth.regard(other, graha)) }
                }
                .frame(height: 40).accessibilityElement(children: .combine)
            }
        }
    }

    private func said(_ one: Regard) -> some View { Text(one.label).type(.body, .semibold).foregroundStyle(one.tint).frame(width: 112, alignment: .leading) }
}

// MARK: - Mars, and the nodes

/// Twelve houses in a ring, the six that matter for Mars marked, and Mars where it is.
struct MarsRing: View {
    let check: MarsCheck
    let progress: Double

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                ForEach(1...12, id: \.self) { house in
                    let watched = [1, 2, 4, 7, 8, 12].contains(house), here = house == check.house
                    Circle().trim(from: 0.008, to: 1.0 / 12 - 0.008)
                        .stroke(here ? (watched ? Ink.bad : Ink.good) : watched ? Ink.bad.opacity(0.28) : Ink.raised, style: StrokeStyle(lineWidth: side * 0.085, lineCap: .butt))
                        .rotationEffect(.degrees(Double(house - 1) * 30 - 105)).padding(side * 0.12)
                }
                let a = Double(check.house - 1) / 12 * 2 * .pi - .pi / 2, r = side * 0.38 * (2 - progress)
                SmallSphere(graha: .mars, size: side * 0.17).opacity(progress).offset(x: cos(a) * r, y: sin(a) * r)
                VStack(spacing: 0) {
                    Text("\(check.house)").font(.system(size: side * 0.2, weight: .bold)).monospacedDigit()
                    Text("from \(check.from.lowercased() == "moon" ? "Moon" : check.from.lowercased() == "venus" ? "Venus" : "rising")").type(.note).foregroundStyle(Ink.soft)
                }
            }
            .frame(width: side, height: side).frame(maxWidth: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .ignore).accessibilityLabel("Mars is in house \(check.house) from the \(check.from)")
    }
}

/// Where things go on a circle of signs.
private enum SkyRing {
    /// From the centre, in parts of the radius.
    static func point(_ longitude: Double, _ start: Double) -> CGPoint {
        let a = (longitude - start) * .pi / 180
        return CGPoint(x: -cos(a), y: sin(a))
    }

    /// Neighbours closer than a planet's width step inwards, one behind another.
    static func steps(_ longitudes: [Graha: Double], _ apart: Double) -> [Graha: Int] {
        var out: [Graha: Int] = [:], last: [Double] = []
        for (graha, at) in longitudes.sorted(by: { ($0.value, $0.key.rawValue) < ($1.value, $1.key.rawValue) }) {
            let step = last.firstIndex { at - $0 >= apart } ?? last.count
            if step == last.count { last.append(at) } else { last[step] = at }
            out[graha] = step
        }
        return out
    }
}

/// Rahu to Ketu as a line through the sky, and which side everything else is on.
struct NodeAxis: View {
    let longitudes: [Graha: Double]
    let progress: Double

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height), r = side * 0.40, rahu = longitudes[.rahu]!
            let steps = SkyRing.steps(longitudes, 13)
            ZStack {
                Circle().stroke(Ink.line, lineWidth: 1).frame(width: 2 * r, height: 2 * r)
                Rectangle().fill(.white.opacity(0.48)).frame(width: 2 * r * progress, height: 1.5)
                ForEach(Graha.allCases, id: \.self) { graha in
                    let p = SkyRing.point(longitudes[graha]!, rahu), at = r - CGFloat(steps[graha]!) * side * 0.10
                    SmallSphere(graha: graha, size: side * (graha.rawValue >= 7 ? 0.14 : 0.095)).offset(x: p.x * at, y: p.y * at).opacity(progress).help(graha.english)
                }
            }
            .frame(width: side, height: side).frame(maxWidth: .infinity)
        }
        .aspectRatio(1, contentMode: .fit).accessibilityHidden(true)
    }
}

// MARK: - Time

/// Saturn's visits across a hundred years, one line for each kind.
struct SaturnLife: View {
    let visits: [SaturnVisit]
    let birth: Date
    let now: Date
    let progress: Double

    static func name(_ kind: SaturnVisit.Kind) -> String { kind == .sadeSati ? "Sade Sati" : kind == .fourth ? "Fourth from Moon" : "Eighth from Moon" }

    var body: some View {
        Chart {
            ForEach(visits) { visit in
                RectangleMark(xStart: .value("From", visit.window.start), xEnd: .value("To", visit.window.start + visit.window.end.timeIntervalSince(visit.window.start) * progress), y: .value("Kind", Self.name(visit.kind)), height: .fixed(24))
                    .foregroundStyle(visit.kind == .sadeSati ? Color(nsColor: .systemIndigo) : Color(nsColor: .systemTeal))
                    .opacity(visit.window.end < now ? 0.45 : 1).cornerRadius(7)
            }
            RuleMark(x: .value("Now", now)).foregroundStyle(.white).lineStyle(StrokeStyle(lineWidth: 2))
                .annotation(position: .top) { Text("Now").type(.note, .semibold) }
        }
        .chartXScale(domain: birth...(birth + 100 * yearSeconds))
        .chartYAxis { AxisMarks(position: .leading) { AxisValueLabel().font(.step(.note)).foregroundStyle(Ink.soft) } }
        .chartXAxis { AxisMarks(values: .stride(by: .year, count: 20)) { AxisGridLine().foregroundStyle(Ink.line.opacity(0.4)); AxisValueLabel(format: .dateTime.year()).font(.step(.note)).foregroundStyle(Ink.soft) } }
    }
}

/// One period, cut into the nine smaller turns inside it.
struct PartsBar: View {
    let chart: BirthChart
    let period: LifePeriod
    let now: Date

    var body: some View {
        let middle = period.window.start + period.window.end.timeIntervalSince(period.window.start) / 2, whole = period.window.end.timeIntervalSince(period.window.start)
        let parts = chart.parts(at: middle).filter { $0.window.end > period.window.start }, live = period.window.contains(now)
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { geo in
                ForEach(parts, id: \.window.start) { part in
                    let from = max(part.window.start, period.window.start).timeIntervalSince(period.window.start) / whole, to = part.window.end.timeIntervalSince(period.window.start) / whole, here = part.window.contains(now)
                    RoundedRectangle(cornerRadius: 4, style: .continuous).fill(.white.opacity(here ? 0.96 : 0.24))
                        .frame(width: max(2, geo.size.width * (to - from) - 2), height: 24).offset(x: geo.size.width * from)
                        .help("\(part.lord.english) part: \(part.window.start.formatted(.dateTime.month(.abbreviated).year())) to \(part.window.end.formatted(.dateTime.month(.abbreviated).year()))")
                    SmallSphere(graha: part.lord, size: 16).opacity(here || !live ? 1 : 0.64).position(x: geo.size.width * (from + to) / 2, y: 40)
                }
                // Now is a dark cut in the one bright block.
                if live { Rectangle().fill(.black).frame(width: 3, height: 24).offset(x: geo.size.width * now.timeIntervalSince(period.window.start) / whole - 1.5) }
            }
            .frame(height: 48).accessibilityHidden(true)
            if live, let one = parts.first(where: { $0.window.contains(now) }) { Text("\(one.lord.english)'s turn, until \(one.window.end.formatted(.dateTime.month(.wide).year()))").type(.body).foregroundStyle(Ink.soft) }
        }
    }
}

/// The slow planets, sign by sign, for the next six years.
struct Ahead: View {
    let stays: [Stay]
    /// The sign the parts of life are counted from.
    let first: Int
    let now: Date
    let progress: Double
    @State private var pointed: Stay?

    /// A slow planet steps back over a border and returns. Each sign is shown once, from when it arrives to stay.
    static func settled(_ stays: [Stay]) -> [Stay] {
        stays.reduce(into: []) { out, one in
            if out.count > 1, out[out.count - 2].sign == one.sign { out.removeLast() }
            if let last = out.last, last.sign == one.sign { out[out.count - 1] = Stay(graha: one.graha, sign: one.sign, house: one.house, window: .init(start: last.window.start, end: one.window.end)) } else { out.append(one) }
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            ForEach([Graha.saturn, .jupiter, .rahu, .ketu], id: \.self) { graha in
                let mine = Self.settled(stays.filter { $0.graha == graha }), whole = 6 * yearSeconds
                HStack(spacing: 16) {
                    SmallSphere(graha: graha, size: 32)
                    Text(graha.english).type(.body, .semibold).frame(width: 64, alignment: .leading)
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            ForEach(mine) { stay in
                                let from = stay.window.start.timeIntervalSince(now) / whole, width = geo.size.width * (min(stay.window.end, now + whole).timeIntervalSince(stay.window.start)) / whole
                                RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Ink.raised)
                                    .overlay(alignment: .bottom) { 
                                        if Library.passesWell(graha, stay.house), width > 30 { Capsule().fill(Ink.good).frame(height: 4).padding(4) }
                                        else if width > 30 { HStack(spacing: 4) { ForEach(0..<3, id: \.self) { _ in Circle().fill(Ink.mild).frame(width: 4, height: 4) } }.padding(4) }
                                    }
                                    .overlay {
                                        if width > 30 {
                                                Text(String(Names.signsEnglish[stay.sign].prefix(3))).type(.note, .semibold)
                                            .foregroundStyle(Ink.words).lineLimit(1).fixedSize().padding(.bottom, 8)
                                        }
                                    }
                                    .frame(width: max(2, width * progress - 3)).offset(x: geo.size.width * from).opacity(width < 8 ? 0 : 1).onHover { pointed = $0 ? stay : pointed == stay ? nil : pointed }
                                    .accessibilityLabel("\(graha.english) in \(Names.signsEnglish[stay.sign]), in \(HouseName.all[(stay.sign - first + 12) % 12].title.lowercased()), the \(stay.house.ordinal) from your Moon, until \(stay.window.end.formatted(.dateTime.day().month().year()))")
                            }
                        }
                    }
                    .frame(height: 48)
                }
            }
            // Each year is written where its first of January falls.
            GeometryReader { geo in
                let first = Calendar(identifier: .gregorian).component(.year, from: now) + 1
                ForEach(0..<6, id: \.self) { i in
                    if let start = Calendar(identifier: .gregorian).date(from: DateComponents(year: first + i)) {
                        let x = geo.size.width * start.timeIntervalSince(now) / (6 * yearSeconds)
                        if x < geo.size.width - 24 { Text(String(first + i)).type(.note).monospacedDigit().foregroundStyle(Ink.soft).fixedSize().offset(x: x) }
                    }
                }
            }
            .frame(height: 16).padding(.leading, 128)
            // The block under the pointer, or where Saturn is now.
            if let one = pointed ?? Self.settled(stays.filter { $0.graha == .saturn }).first {
                Text("\(one.graha.english) in \(Names.signsEnglish[one.sign]) until \(one.window.end.formatted(.dateTime.month(.wide).year())). \(HouseName.all[(one.sign - first + 12) % 12].title).")
                    .type(.body, .semibold).lineLimit(2, reservesSpace: true).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
            }
        }
    }
}

// MARK: - Stones and numbers

/// A cut stone from above, in its own colour.
struct Gem: View {
    let graha: Graha
    let turn: Double
    private static let colours = [0xE0215A, 0xEDE6DA, 0xFF6A4D, 0x16B364, 0xFFC233, 0xCFE8F7, 0x2A62F5, 0xB7793F, 0x3553B8]

    var body: some View {
        Canvas { context, size in
            let r = min(size.width, size.height) / 2 * 0.94, c = CGPoint(x: size.width / 2, y: size.height / 2), n = 8
            let hex = Self.colours[graha.rawValue]
            let base = NSColor(deviceRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
            func p(_ i: Double, _ part: CGFloat) -> CGPoint { let a = (i / Double(n) + turn) * 2 * .pi; return CGPoint(x: c.x + cos(a) * r * part, y: c.y + sin(a) * r * part) }
            func facet(_ points: [CGPoint]) {
                let m = points.reduce(CGPoint.zero) { CGPoint(x: $0.x + $1.x / CGFloat(points.count), y: $0.y + $1.y / CGFloat(points.count)) }
                // Light from the upper left; opposite facets throw some of it back.
                let a = atan2(m.y - c.y, m.x - c.x) + .pi * 0.75, light = 0.5 + 0.5 * cos(a) * 0.8 + 0.22 * cos(a * 3)
                let shade = light > 0.55 ? base.blended(withFraction: min((light - 0.55) * 1.1, 0.72), of: .white)! : base.blended(withFraction: min((0.55 - light) * 1.25, 0.66), of: .black)!
                var path = Path(); path.addLines(points); path.closeSubpath()
                context.fill(path, with: .color(Color(nsColor: shade))); context.stroke(path, with: .color(Ink.raised), lineWidth: 0.6)
            }
            for i in 0..<n {
                let i = Double(i)
                facet([p(i, 1), p(i + 0.5, 0.97), p(i + 0.5, 0.74)]); facet([p(i + 0.5, 0.97), p(i + 1, 1), p(i + 0.5, 0.74)])
                facet([p(i, 1), p(i + 0.5, 0.74), p(i, 0.52)]); facet([p(i + 1, 1), p(i + 0.5, 0.74), p(i + 1, 0.52)])
                facet([p(i, 0.52), p(i + 0.5, 0.74), p(i + 1, 0.52)])
            }
            var table = Path(); table.addLines((0..<n).map { p(Double($0), 0.52) }); table.closeSubpath()
            context.fill(table, with: .color(Color(nsColor: base.blended(withFraction: 0.3, of: .white)!)))
            var glint = Path(); glint.addLines([p(4.2, 0.5), p(5, 0.5), p(6, 0.5), p(6.6, 0.1)]); glint.closeSubpath()
            context.fill(glint, with: .color(.white.opacity(0.32)))
        }
        .accessibilityLabel(graha.stone)
    }
}

/// The digits of a birth date in the old three by three square.
struct DigitSquare: View {
    let digits: [Int]

    var body: some View {
        Grid(horizontalSpacing: 8, verticalSpacing: 8) {
            ForEach([[4, 9, 2], [3, 5, 7], [8, 1, 6]], id: \.self) { row in
                GridRow {
                    ForEach(row, id: \.self) { n in
                        let count = digits[n - 1], graha = Graha.number(n)
                        RoundedRectangle(cornerRadius: 16, style: .continuous).fill(count == 0 ? Color.clear : Ink.raised)
                            .overlay { RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Ink.raised, lineWidth: 1) }
                            .overlay {
                                HStack(alignment: .firstTextBaseline, spacing: 4) {
                                    Text("\(n)").type(.heading, .bold).monospacedDigit().foregroundStyle(count == 0 ? Ink.soft : Ink.words)
                                    if count > 1 { Text("×\(count)").type(.note, .semibold).foregroundStyle(Ink.soft) }
                                }
                            }
                            .overlay(alignment: .bottom) { if count > 0 { Capsule().fill(graha.tint).frame(width: 24, height: 4).padding(.bottom, 8) } }
                            .aspectRatio(1, contentMode: .fit)
                    }
                }
            }
        }
        .accessibilityLabel("Digits in your birth date: " + digits.enumerated().filter { $0.element > 0 }.map { "\($0.element) of \($0.offset + 1)" }.joined(separator: ", "))
    }
}

extension ChartAnalysis {
    /// The part of life with the most behind it: Life's headline, and the tile it raises.
    var strongest: House { houses.max { $0.fill < $1.fill }! }
}
