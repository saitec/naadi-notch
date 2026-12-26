//
//  AnatomyChapter.swift
//  NaadiUI
//
//  The report's first real chapter. The chart stands still on the left as an
//  instrument and comes apart as you scroll; each piece is explained beside it,
//  with a small drawing of its own and its reasons in a toggle.
//

import NaadiKit
import SwiftUI

struct AnatomyChapter: View {
    let analysis: ChartAnalysis
    let depth: Depth
    let now: Date
    let height: CGFloat
    /// Pictures only: which step to stand on.
    let fixed: Double?
    private let anatomy: Anatomy
    @State private var passed: [Double]
    @State private var column: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(analysis: ChartAnalysis, depth: Depth, now: Date, height: CGFloat, fixed: Double? = nil) {
        (self.analysis, self.depth, self.now, self.height, self.fixed) = (analysis, depth, now, height, fixed)
        anatomy = Anatomy(analysis, depth, now: now)
        _passed = State(initialValue: Array(repeating: 0, count: anatomy.pieces.count))
    }

    var body: some View {
        let raw = fixed ?? passed.dropFirst().reduce(0, +), step = reduceMotion ? raw.rounded() : raw
        let age = now.timeIntervalSince(analysis.chart.details.instant()) / 86400 / 365.25, run = max(column - height, 0)
        HStack(alignment: .top, spacing: 8) {
            Instrument(analysis: analysis, anatomy: anatomy, age: age, at: step)
                .animation(reduceMotion ? nil : Glide.quick, value: step)
                .frame(height: height)
                .visualEffect { view, proxy in view.offset(y: fixed != nil ? 0 : min(max(-proxy.frame(in: .scrollView).minY, 0), run)) }
            VStack(spacing: 0) {
                ForEach(Array(anatomy.pieces.enumerated()), id: \.offset) { i, piece in
                    if fixed == nil || Int(fixed!.rounded()) == i {
                        PieceCard(piece: piece, number: i, analysis: analysis, anatomy: anatomy, depth: depth, now: now, opened: fixed != nil && fixed! != fixed!.rounded())
                            .padding(.vertical, 72).frame(minHeight: height)
                            .onGeometryChange(for: Double.self) { proxy in
                                let tall = proxy.bounds(of: .scrollView)?.height ?? 800
                                return min(max((tall * 0.86 - proxy.frame(in: .scrollView).minY) / (tall * 0.62), 0), 1)
                            } action: { passed[i] = $0 }
                    }
                }
            }
            .frame(width: 408)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { column = $0 }
        }
        .padding(.leading, 24).padding(.trailing, 48).frame(maxWidth: 1240).frame(maxWidth: .infinity)
    }
}

private struct PieceCard: View {
    let piece: Anatomy.Piece
    let number: Int
    let analysis: ChartAnalysis
    let anatomy: Anatomy
    let depth: Depth
    let now: Date
    @State private var opened: Bool

    init(piece: Anatomy.Piece, number: Int, analysis: ChartAnalysis, anatomy: Anatomy, depth: Depth, now: Date, opened: Bool) {
        (self.piece, self.number, self.analysis, self.anatomy, self.depth, self.now) = (piece, number, analysis, anatomy, depth, now)
        _opened = State(initialValue: opened)
    }

    private var elongation: Double { (analysis.chart.longitudes[.moon]! - analysis.chart.longitudes[.sun]! + 360).truncatingRemainder(dividingBy: 360) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if case .planet(let graha) = piece.kind { SmallSphere(graha: graha, elongation: elongation, size: 64).padding(.leading, graha == .saturn ? 24 : 0) }
            Text(piece.title).type(.large, .bold).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            ForEach(piece.text, id: \.self) { Text($0).type(.lead).lineSpacing(4).foregroundStyle(.white.opacity(0.8)).fixedSize(horizontal: false, vertical: true) }
            Arrive { AnatomyFigure(kind: piece.kind, analysis: analysis, anatomy: anatomy, depth: depth, now: now, progress: $0) }.padding(.vertical, 4)
            VStack(alignment: .leading, spacing: 4) {
                Text("In your life").type(.note, .semibold).foregroundStyle(Ink.soft)
                Text(piece.life).type(.lead, .semibold).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading).panel(16)
            DisclosureGroup(isExpanded: $opened) {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(piece.reasons) { reason in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(reason.text).type(.body).lineSpacing(4)
                            Text(reason.source + (reason.isTrimmed ? ", part left out" : "") + (reason.isChecked ? "" : ", not checked")).type(.note).foregroundStyle(Ink.soft)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 16).padding(.leading, 16)
            } label: { Text("Why we say this").type(.body, .semibold) }
                .disclosureGroupStyle(Reveal())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The whole line opens it, and it answers like every other button.
private struct Reveal: DisclosureGroupStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { withAnimation(Glide.quick) { configuration.isExpanded.toggle() } } label: {
                HStack(spacing: 8) {
                    Image(systemName: "chevron.right").type(.note, .bold).foregroundStyle(Ink.soft).rotationEffect(.degrees(configuration.isExpanded ? 90 : 0)).frame(width: 8)
                    configuration.label
                }
                .frame(height: 32).contentShape(Rectangle())
            }
            .buttonStyle(Press()).accessibilityValue(configuration.isExpanded ? "Open" : "Closed")
            if configuration.isExpanded { configuration.content.transition(.opacity) }
        }
    }
}

// MARK: - A drawing for each piece

private struct AnatomyFigure: View {
    let kind: Anatomy.Piece.Kind
    let analysis: ChartAnalysis
    let anatomy: Anatomy
    let depth: Depth
    let now: Date
    let progress: Double

    var body: some View {
        let chart = analysis.chart
        switch kind {
        case .chart: LetterKey()
        case .apart: LayerStack()
        case .planet(.sun): HeightWave(graha: .sun, measure: height(.sun), progress: progress)
        case .planet(.moon): PhaseRow(angle: apart(.moon))
        case .planet(.mars): Gauge180(value: anatomy.strength[.mars] ?? 0, tint: Graha.mars.tint, progress: progress)
        case .planet(.mercury): Tether(degrees: min(apart(.mercury), 360 - apart(.mercury)), limit: analysis[.mercury].isRetrograde ? 12 : 14, progress: progress)
        case .planet(.jupiter): GiftFan(house: analysis[.jupiter].house, progress: progress)
        case .planet(.venus): Ladder(dignity: analysis[.venus].dignity, tint: Graha.venus.tint)
        case .planet(.saturn): SaturnLaps(age: now.timeIntervalSince(chart.details.instant()) / 86400 / 365.25, progress: progress)
        case .planet(.rahu): Crossing(progress: progress)
        case .planet(.ketu): Seesaw(rahu: analysis[.rahu].house, ketu: analysis[.ketu].house, progress: progress)
        case .glances: LookTally(looks: anatomy.looks, progress: progress)
        case .strength: Lollipops(strength: anatomy.strength, progress: progress)
        case .signs: SlideRule(sign: chart.lagnaSign ?? chart.moonSign, degrees: (chart.ascendant ?? chart.longitudes[.moon]!).truncatingRemainder(dividingBy: 30), progress: progress)
        case .stars: StarStrip(star: chart.nakshatra, pada: chart.pada)
        case .houses: Rose(houses: analysis.houses, progress: progress)
        case .clock: LifeStrip(periods: analysis.periods, now: now, progress: progress)
        case .whole: Badges(analysis: analysis, anatomy: anatomy)
        }
    }

    private func apart(_ graha: Graha) -> Double { (analysis.chart.longitudes[graha]! - analysis.chart.longitudes[.sun]! + 360).truncatingRemainder(dividingBy: 360) }
    private func height(_ graha: Graha) -> Double { depth.measures[graha]?.first { $0.kind == .height }?.value ?? 0 }
}

/// Which letter is which planet.
private struct LetterKey: View {
    @Environment(\.tradition) private var words
    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: 3), spacing: 16) {
            ForEach(Graha.allCases, id: \.self) { g in
                HStack(spacing: 8) {
                    SmallSphere(graha: g, size: 24)
                    Text(words.letter(g)).type(.body, .bold).frame(minWidth: 24, alignment: .leading)
                    Text(g.english).type(.note).foregroundStyle(Ink.soft)
                }
            }
        }
    }
}

/// The six plates in order, seen from the side.
private struct LayerStack: View {
    private let names = ["Your chart", "Nine planets", "Twelve signs", "27 stars", "Twelve parts of life", "A clock of 120 years"]
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(names.enumerated()), id: \.offset) { i, name in
                HStack(spacing: 16) {
                    Path { p in p.addLines([CGPoint(x: 26, y: 0), CGPoint(x: 52, y: 11), CGPoint(x: 26, y: 22), CGPoint(x: 0, y: 11)]); p.closeSubpath() }
                        .fill(.white.opacity(0.62 - Double(i) * 0.09)).frame(width: 56, height: 24)
                    Text(name).type(.body, .medium)
                }
            }
        }
    }
}

/// How near its highest point a planet is, on the long swell it rides round the year.
private struct HeightWave: View {
    let graha: Graha
    let measure, progress: Double
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { geo in
                let w = geo.size.width, h = geo.size.height - 16
                // Height falls evenly from the best point to the worst; the wave is only that, rounded.
                let x = (1 - measure) * w, y = { (v: Double) in 8 + h * (1 - (1 + cos(v * .pi)) / 2) }
                Path { p in for i in 0...60 { let v = Double(i) / 60, q = CGPoint(x: v * w, y: y(v)); i == 0 ? p.move(to: q) : p.addLine(to: q) } }
                    .trim(from: 0, to: progress).stroke(.white.opacity(0.32), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                Path { p in p.move(to: CGPoint(x: x, y: y(1 - measure))); p.addLine(to: CGPoint(x: x, y: 8 + h)) }.stroke(.white.opacity(0.24), style: StrokeStyle(lineWidth: 1, dash: [3, 4])).opacity(progress)
                SmallSphere(graha: graha, size: 32).bloom(graha.tint, 8).position(x: x, y: y(1 - measure)).opacity(progress)
            }
            .frame(height: 96)
            HStack { Text("Highest"); Spacer(); Text("\(Int((measure * 60).rounded())) of 60").foregroundStyle(.white).fontWeight(.semibold); Spacer(); Text("Lowest") }.type(.note).foregroundStyle(Ink.soft)
        }
    }
}

/// The Moon's month in nine steps, the birth Moon in its own place among them.
private struct PhaseRow: View {
    let angle: Double
    var body: some View {
        let mine = Int((angle / 45).rounded())
        HStack(alignment: .center, spacing: 0) {
            ForEach(0..<9, id: \.self) { i in
                VStack(spacing: 8) {
                    MoonDisc(elongation: i == mine ? angle : Double(i) * 45).frame(width: i == mine ? 48 : 24, height: i == mine ? 48 : 24).opacity(i == mine ? 1 : 0.45)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 64)
        .overlay(alignment: .bottom) { Text("\(Int((1 - cos(angle * .pi / 180)) * 50))% lit, \(angle < 180 ? "growing" : "shrinking")").type(.note, .semibold).foregroundStyle(Ink.soft).offset(y: 20) }
        .padding(.bottom, 24)
    }
}

/// Mars as a pressure gauge.
private struct Gauge180: View {
    let value: Double
    let tint: Color
    let progress: Double
    var body: some View {
        HStack(alignment: .bottom, spacing: 16) {
            Text("Quiet").type(.note).foregroundStyle(Ink.soft)
            Canvas { context, size in
                let c = CGPoint(x: size.width / 2, y: size.height - 10), r = size.width / 2 - 10
                func arc(_ to: Double) -> Path { Path { $0.addArc(center: c, radius: r, startAngle: .degrees(180), endAngle: .degrees(180 + 180 * to), clockwise: false) } }
                func way(_ v: Double, _ far: Double) -> CGPoint { let a = (180 + 180 * v) * .pi / 180; return CGPoint(x: c.x + cos(a) * far, y: c.y + sin(a) * far) }
                context.stroke(arc(1), with: .color(Ink.raised), style: StrokeStyle(lineWidth: 16, lineCap: .round))
                context.stroke(arc(max(value * progress, 0.001)), with: .color(tint), style: StrokeStyle(lineWidth: 16, lineCap: .round))
                for i in 0...20 { let v = Double(i) / 20; context.stroke(Path { $0.move(to: way(v, r - 13)); $0.addLine(to: way(v, r - (i % 5 == 0 ? 25 : 18))) }, with: .color(.white.opacity(0.48)), lineWidth: 1.5) }
                context.stroke(Path { $0.move(to: way(value * progress, -12)); $0.addLine(to: way(value * progress, r - 28)) }, with: .color(.white), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                context.fill(Path(ellipseIn: CGRect(x: c.x - 7, y: c.y - 7, width: 16, height: 16)), with: .color(.white))
            }
            .frame(width: 208, height: 120)
            Text("Loud").type(.note).foregroundStyle(Ink.soft)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore).accessibilityLabel("Strength \(Int(value * 100)) of 100")
    }
}

/// Mercury never strays far from the Sun. Too near and it is lost in the light.
private struct Tether: View {
    let degrees, limit, progress: Double
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { geo in
                let from = 26.0, unit = (geo.size.width - from - 24) / 28, y = geo.size.height / 2, x = from + min(degrees, 28) * unit * progress
                Capsule().fill(Graha.sun.tint.opacity(0.22)).frame(width: limit * unit + 26, height: 56).position(x: from + (limit * unit - 26) / 2 + 13, y: y)
                Path { p in p.move(to: CGPoint(x: from, y: y)); p.addLine(to: CGPoint(x: from + 28 * unit, y: y)) }.stroke(.white.opacity(0.24), style: StrokeStyle(lineWidth: 1.5, dash: [2, 5]))
                Path { p in p.move(to: CGPoint(x: from, y: y)); p.addLine(to: CGPoint(x: x, y: y)) }.stroke(.white.opacity(0.8), lineWidth: 2)
                SmallSphere(graha: .sun, size: 48).position(x: from, y: y)
                SmallSphere(graha: .mercury, size: 24).position(x: x, y: y)
            }
            .frame(height: 56)
            Text("\(Int(degrees.rounded()))° from the Sun. It never gets past 28°. Inside the glow, it can't be seen.").type(.note).foregroundStyle(Ink.soft)
        }
    }
}

/// Jupiter, and the three parts of life it looks at.
private struct GiftFan: View {
    let house: Int
    let progress: Double
    var body: some View {
        let seen = ChartAnalysis.glances(.jupiter).map { (house + $0 - 2) % 12 + 1 }
        HStack(spacing: 24) {
            Canvas { context, size in
                let c = CGPoint(x: size.width / 2, y: size.height / 2), r = size.width / 2 - 12
                func spot(_ n: Int) -> CGPoint { let a = Double(n - 1) * 30 * .pi / 180; return CGPoint(x: c.x - sin(a) * r, y: c.y - cos(a) * r) }
                for n in seen {
                    let a = spot(house), b = spot(n), end = CGPoint(x: a.x + (b.x - a.x) * progress, y: a.y + (b.y - a.y) * progress)
                    context.stroke(Path { p in p.move(to: a); p.addLine(to: end) }, with: .color(Graha.jupiter.tint.opacity(0.75)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                }
                for n in 1...12 {
                    let on = seen.contains(n) || n == house, s = on ? 11.0 : 7, p = spot(n)
                    context.fill(Path(ellipseIn: CGRect(x: p.x - s, y: p.y - s, width: 2 * s, height: 2 * s)), with: .color(on ? Graha.jupiter.tint : Ink.raised))
                    context.draw(Text("\(n)").font(.system(size: on ? 11 : 9, weight: .bold)).foregroundStyle(on ? .black : .white.opacity(0.64)), at: p)
                }
            }
            .frame(width: 152, height: 152)
            VStack(alignment: .leading, spacing: 8) {
                Text("From \(HouseName.all[house - 1].short.lowercased()), it helps").type(.note).foregroundStyle(Ink.soft)
                ForEach(seen, id: \.self) { n in Label(HouseName.all[n - 1].title, systemImage: HouseName.all[n - 1].icon).type(.body, .semibold) }
            }
        }
    }
}

/// Seven rungs, from a planet's weakest sign to its best.
private struct Ladder: View {
    let dignity: Dignity
    let tint: Color
    private let rungs: [(Dignity, String)] = [(.debilitated, "Weakest"), (.enemy, "Rival's"), (.neutral, "Neutral"), (.friend, "Friend's"), (.own, "Own"), (.moolatrikona, "Best own"), (.exalted, "Highest")]
    var body: some View {
        HStack(alignment: .bottom, spacing: 4) {
            ForEach(Array(rungs.enumerated()), id: \.offset) { i, rung in
                let on = rung.0 == dignity
                VStack(spacing: 8) {
                    if on { SmallSphere(graha: .venus, size: 24) }
                    RoundedRectangle(cornerRadius: 8, style: .continuous).fill(on ? tint : Ink.raised).frame(height: 16 + CGFloat(i) * 11)
                    Text(rung.1).type(.caption, on ? .bold : .regular).foregroundStyle(on ? Color.white : Ink.soft).lineLimit(1).minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 136, alignment: .bottom)
    }
}

/// Saturn takes about 29 and a half years to come round. A life is three laps of it.
private struct SaturnLaps: View {
    let age, progress: Double
    private static let lap = 29.46
    var body: some View {
        HStack(spacing: 24) {
            Canvas { context, size in
                let c = CGPoint(x: size.width / 2, y: size.height / 2), full = size.width / 2 - 10
                func spot(_ years: Double) -> CGPoint { let a = years / Self.lap * 2 * .pi - .pi / 2, r = full * (0.26 + 0.74 * years / (3 * Self.lap)); return CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r) }
                func arc(_ to: Double) -> Path { Path { p in let n = max(2, Int(to * 2)); for i in 0...n { let q = spot(to * Double(i) / Double(n)); i == 0 ? p.move(to: q) : p.addLine(to: q) } } }
                context.stroke(arc(3 * Self.lap), with: .color(Ink.raised), style: StrokeStyle(lineWidth: 7, lineCap: .round))
                context.stroke(arc(min(age, 3 * Self.lap) * progress), with: .color(Graha.saturn.tint), style: StrokeStyle(lineWidth: 7, lineCap: .round))
                for k in 1...3 { let p = spot(Double(k) * Self.lap); context.fill(Path(ellipseIn: CGRect(x: p.x - 5, y: p.y - 5, width: 10, height: 10)), with: .color(.white)) }
            }
            .frame(width: 144, height: 144)
            VStack(alignment: .leading, spacing: 8) {
                Text("Saturn comes back to where it was").type(.note).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true)
                ForEach(1...3, id: \.self) { k in
                    Text("At \(Int((Double(k) * Self.lap).rounded()))").type(.body, .semibold).foregroundStyle(age > Double(k) * Self.lap ? Ink.soft : .white)
                }
            }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("Saturn returns to its birth place at about 29, 59 and 88")
    }
}

/// Two paths across the sky, and the point where they meet going up.
private struct Crossing: View {
    let progress: Double
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { geo in
                let w = geo.size.width, h = geo.size.height
                Path { p in p.move(to: CGPoint(x: 0, y: h / 2)); p.addLine(to: CGPoint(x: w, y: h / 2)) }.stroke(Graha.sun.tint.opacity(0.8), lineWidth: 2)
                Path { p in for i in 0...80 { let v = Double(i) / 80, q = CGPoint(x: v * w, y: h / 2 + sin((v - 0.25) * 2 * .pi) * -h * 0.38); i == 0 ? p.move(to: q) : p.addLine(to: q) } }
                    .trim(from: 0, to: progress).stroke(Ink.moon, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                SmallSphere(graha: .rahu, size: 32).position(x: w * 0.25, y: h / 2)
                SmallSphere(graha: .ketu, size: 24).opacity(0.5).position(x: w * 0.75, y: h / 2)
            }
            .frame(height: 104)
            HStack(spacing: 16) {
                Label("The Sun's path", systemImage: "circle.fill").foregroundStyle(Graha.sun.tint); Label("The Moon's path", systemImage: "circle.fill").foregroundStyle(Ink.moon)
            }
            .type(.note).imageScale(.small)
        }
    }
}

/// The two crossings are always opposite, so they are read as a pair.
private struct Seesaw: View {
    let rahu, ketu: Int
    let progress: Double
    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom) { end(.rahu, "Reach for", rahu); Spacer(); end(.ketu, "Let go of", ketu) }
            ZStack(alignment: .top) {
                Capsule().fill(.white.opacity(0.64)).frame(height: 5)
                Path { p in p.addLines([CGPoint(x: 18, y: 0), CGPoint(x: 36, y: 30), CGPoint(x: 0, y: 30)]); p.closeSubpath() }.fill(.white.opacity(0.24)).frame(width: 40, height: 32).offset(y: 5)
            }
        }
        .rotationEffect(.degrees(5 * (1 - progress) - 2.5)).padding(.vertical, 8)
    }
    private func end(_ graha: Graha, _ word: String, _ house: Int) -> some View {
        VStack(spacing: 4) {
            Text(word).type(.note).foregroundStyle(Ink.soft)
            Text(HouseName.all[house - 1].short).type(.lead, .bold)
            SmallSphere(graha: graha, size: 32)
        }
        .frame(width: 104)
    }
}

/// Looks given to the left, looks received to the right.
private struct LookTally: View {
    let looks: [Anatomy.Look]
    let progress: Double
    var body: some View {
        VStack(spacing: 4) {
            HStack { Text("Looks at others").frame(maxWidth: .infinity, alignment: .trailing); Color.clear.frame(width: 32, height: 1); Text("Is looked at").frame(maxWidth: .infinity, alignment: .leading) }.type(.note).foregroundStyle(Ink.soft)
            ForEach(Graha.allCases, id: \.self) { g in
                HStack(spacing: 8) {
                    dots(looks.filter { $0.from == g }.map(\.to), .trailing)
                    SmallSphere(graha: g, size: 20)
                    dots(looks.filter { $0.to == g }.map(\.from), .leading)
                }
            }
        }
    }
    private func dots(_ others: [Graha], _ side: Alignment) -> some View {
        HStack(spacing: 4) { ForEach(others, id: \.self) { Capsule().fill($0.tint).frame(width: 16 * progress, height: 8).help($0.english) } }.frame(maxWidth: .infinity, minHeight: 8, alignment: side)
    }
}

/// The seven in order of strength.
private struct Lollipops: View {
    let strength: [Graha: Double]
    let progress: Double
    var body: some View {
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(strength.sorted { ($0.value, $1.key.rawValue) > ($1.value, $0.key.rawValue) }, id: \.key) { g, v in
                VStack(spacing: 0) {
                    Text("\(Int((v * 100).rounded()))").type(.note, .semibold).monospacedDigit().padding(.bottom, 4)
                    SmallSphere(graha: g, size: 32)
                    Capsule().fill(g.tint).frame(width: 4, height: 104 * v * progress)
                    Text(g.english).type(.caption).foregroundStyle(Ink.soft).padding(.top, 4)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 176, alignment: .bottom)
    }
}

/// Thirty degrees of one sign, with a cursor where the rising point stood.
private struct SlideRule: View {
    let sign: Int
    let degrees, progress: Double
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, inset = 12.0, unit = (w - 2 * inset) / 30
            RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Ink.wash)
            Path { p in for i in 0...30 { let x = inset + Double(i) * unit; p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: i % 10 == 0 ? 22 : i % 5 == 0 ? 16 : 10)) } }.stroke(.white.opacity(0.48), lineWidth: 1)
            ForEach([0, 10, 20, 30], id: \.self) { Text("\($0)°").type(.caption).foregroundStyle(Ink.soft).position(x: min(max(inset + Double($0) * unit, 18), w - 18), y: 33) }
            Text(Names.signsEnglish[sign]).type(.lead, .bold).position(x: w / 2, y: 56)
            Capsule().fill(Color(nsColor: .systemOrange)).frame(width: 4, height: 88).position(x: inset + degrees * unit * progress, y: 38)
        }
        .frame(height: 80).padding(.vertical, 8)
        .accessibilityElement(children: .ignore).accessibilityLabel("\(Int(degrees)) degrees of \(Names.signsEnglish[sign])")
    }
}

/// The Moon's month as a strip of 27 frames.
private struct StarStrip: View {
    let star, pada: Int
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 4) {
                ForEach(0..<27, id: \.self) { i in RoundedRectangle(cornerRadius: 4, style: .continuous).fill(i == star ? Ink.moon : Ink.raised).frame(height: i == star ? 52 : 28) }
            }
            .frame(height: 56)
            HStack(spacing: 8) {
                Text("Quarter").type(.note).foregroundStyle(Ink.soft)
                ForEach(1...4, id: \.self) { q in Text("\(q)").type(.note, .bold).frame(width: 32, height: 24).background(q == pada ? Ink.moon : Ink.wash, in: .rect(cornerRadius: 8)).foregroundStyle(q == pada ? .black : .white.opacity(0.48)) }
            }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("Star \(star + 1) of 27, quarter \(pada)")
    }
}

/// Twelve petals, longer where life has more help.
private struct Rose: View {
    let houses: [House]
    let progress: Double
    var body: some View {
        Canvas { context, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2), full = size.height / 2 - 18
            for ring in [0.33, 0.66, 1.0] { let r = full * ring; context.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)), with: .color(Ink.raised), lineWidth: 1) }
            for house in houses {
                let a = -90 - Double(house.number - 1) * 30, r = full * house.fill * progress
                let petal = Path { p in p.move(to: c); p.addArc(center: c, radius: max(r, 1), startAngle: .degrees(a - 13.5), endAngle: .degrees(a + 13.5), clockwise: false); p.closeSubpath() }
                context.fill(petal, with: .color(([.care: Ink.mild, .mixed: .white.opacity(0.48), .steady: .white.opacity(0.8), .strong: Ink.good][house.level] ?? .white).opacity(0.9)))
                context.draw(Text("\(house.number)").type(.caption, .semibold).foregroundStyle(.white.opacity(0.64)), at: CGPoint(x: c.x + cos(a * .pi / 180) * (full + 10), y: c.y + sin(a * .pi / 180) * (full + 10)))
            }
        }
        .frame(height: 208)
        .accessibilityElement(children: .ignore).accessibilityLabel(houses.map { "\(HouseName.all[$0.number - 1].short): \($0.level.label)" }.joined(separator: ", "))
    }
}

/// One life, nine turns, and where you are in it.
private struct LifeStrip: View {
    let periods: [LifePeriod]
    let now: Date
    let progress: Double
    var body: some View {
        let start = periods.first!.window.start, whole = periods.last!.window.end.timeIntervalSince(start)
        GeometryReader { geo in
            ForEach(periods) { period in
                let x = period.window.start.timeIntervalSince(start) / whole * geo.size.width, w = period.window.end.timeIntervalSince(period.window.start) / whole * geo.size.width, live = period.window.contains(now)
                RoundedRectangle(cornerRadius: 8, style: .continuous).fill(period.lord.tint.opacity(live ? 1 : 0.38)).frame(width: max(w - 3, 2) * progress, height: 48).offset(x: x, y: 18)
                if w > 26 { Text(period.lord.english.prefix(2)).type(.note, .bold).foregroundStyle(.white.opacity(live ? 1 : 0.75)).position(x: x + w / 2 - 1, y: 40) }
                if w > 26 { Text("\(Int(period.ageFrom))").type(.caption).foregroundStyle(Ink.soft).position(x: x + 8, y: 74) }
            }
            let x = now.timeIntervalSince(start) / whole * geo.size.width
            Capsule().fill(.white).frame(width: 3, height: 56).position(x: x, y: 40)
            Text("Now").type(.caption, .bold).position(x: min(max(x, 14), geo.size.width - 14), y: 4)
        }
        .frame(height: 88)
        .accessibilityElement(children: .ignore).accessibilityLabel(periods.map { "\($0.lord.english) from age \(Int($0.ageFrom))" }.joined(separator: ", "))
    }
}

/// One thing to keep from each layer.
private struct Badges: View {
    let analysis: ChartAnalysis
    let anatomy: Anatomy
    var body: some View {
        let chart = analysis.chart, best = analysis.houses.max { $0.fill < $1.fill }!, top = anatomy.strength.max { ($0.value, $1.key.rawValue) < ($1.value, $0.key.rawValue) }!.key
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
            badge("Rising", chart.lagnaSign.map { Names.signsEnglish[$0] } ?? "Unknown") { Image(systemName: "sunrise.fill").type(.heading).foregroundStyle(Color(nsColor: .systemOrange)) }
            badge("Star", Names.nakshatras[chart.nakshatra]) { SmallSphere(graha: .moon, elongation: (chart.longitudes[.moon]! - chart.longitudes[.sun]! + 360).truncatingRemainder(dividingBy: 360), size: 32) }
            badge("Loudest", top.english) { SmallSphere(graha: top, size: 32) }
            badge("Best supported", HouseName.all[best.number - 1].short) { Image(systemName: HouseName.all[best.number - 1].icon).type(.lead).foregroundStyle(Ink.good) }
        }
    }
    private func badge(_ label: String, _ value: String, @ViewBuilder _ picture: () -> some View) -> some View {
        HStack(spacing: 16) {
            picture().frame(width: 32, height: 32)
            VStack(alignment: .leading, spacing: 0) { Text(label).type(.note).foregroundStyle(Ink.soft); Text(value).type(.body, .semibold).lineLimit(1).minimumScaleFactor(0.7) }
            Spacer(minLength: 0)
        }
        .panel(16)
    }
}
