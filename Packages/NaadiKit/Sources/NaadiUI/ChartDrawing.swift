//
//  ChartDrawing.swift
//  NaadiUI
//
//  The birth chart as it is printed: white lines and letters, no colour.
//  South: twelve signs hold still in a ring and the rising sign is marked.
//  North: twelve houses hold still and the first is at the top.
//

import NaadiKit
import SwiftUI

public struct KundliChart: View {
    let style: ChartStyle
    let first: Int
    /// False when there is no birth time and the first house is only the Moon's.
    let hasLagna: Bool
    let places: [(Graha, Int)]
    @Binding var looking: Graha?
    /// Written in the empty middle of a southern chart.
    var middle: String?
    /// Dots in place of letters, where only the shape is being chosen.
    var dots = false
    /// Small planets in place of letters.
    var spheres = false
    @Environment(\.tradition) private var tradition

    public init(style: ChartStyle, first: Int, hasLagna: Bool = true, places: [(Graha, Int)], looking: Binding<Graha?> = .constant(nil), middle: String? = nil, dots: Bool = false, spheres: Bool = false) {
        (self.style, self.first, self.hasLagna, self.places, self.middle, self.dots, self.spheres) = (style, first, hasLagna, places, middle, dots, spheres)
        _looking = looking
    }

    public var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack(alignment: .topLeading) {
                if style == .south { south(side) } else { north(side) }
            }
            .frame(width: side, height: side)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(places.map { "\($0.0.english) in \(Names.signsEnglish[$0.1])" }.joined(separator: ", "))
    }

    private func here(_ sign: Int) -> [Graha] { places.filter { $0.1 == sign }.map(\.0) }

    // MARK: South

    /// Column and row of each sign. Pisces is top left and they run clockwise.
    static let cells: [(Int, Int)] = [(1, 0), (2, 0), (3, 0), (3, 1), (3, 2), (3, 3), (2, 3), (1, 3), (0, 3), (0, 2), (0, 1), (0, 0)]

    @ViewBuilder private func south(_ side: CGFloat) -> some View {
        let cell = side / 4, corner = min(side * 0.07, 22)
        Path { p in
            p.addRoundedRect(in: CGRect(x: 0, y: 0, width: side, height: side), cornerSize: CGSize(width: corner, height: corner), style: .continuous)
            p.addRect(CGRect(x: cell, y: cell, width: 2 * cell, height: 2 * cell))
            for i in 1...3 {
                let at = CGFloat(i) * cell, inner = i == 2
                for (from, to) in inner ? [(0, cell), (3 * cell, side)] : [(0, cell), (3 * cell, side)] {
                    p.move(to: CGPoint(x: at, y: from)); p.addLine(to: CGPoint(x: at, y: to))
                    p.move(to: CGPoint(x: from, y: at)); p.addLine(to: CGPoint(x: to, y: at))
                }
            }
        }
        .stroke(.white.opacity(0.42), lineWidth: max(1, side / 260))
        // The rising sign carries a stroke across its corner, as in print.
        if hasLagna {
            let (c, r) = Self.cells[first], x = CGFloat(c) * cell, y = CGFloat(r) * cell, cut = cell * (spheres ? 0.2 : 0.34)
            Path { p in p.move(to: CGPoint(x: x, y: y + cut)); p.addLine(to: CGPoint(x: x + cut, y: y)) }
                .stroke(.white, lineWidth: max(1.2, side / 180))
                .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous).path(in: CGRect(x: 0, y: 0, width: side, height: side)))
        }
        ForEach(0..<12, id: \.self) { sign in
            let (c, r) = Self.cells[sign]
            cluster(here(sign), lagna: hasLagna && sign == first && !tradition.isPlain, width: cell, height: cell, size: side * 0.082)
                .contentShape(Rectangle())
                .offset(x: CGFloat(c) * cell, y: CGFloat(r) * cell)
                .help(Names.signsEnglish[sign])
        }
        if let middle {
            Word(middle, side * 0.13).foregroundStyle(.white.opacity(0.85)).padding(.horizontal, cell * 0.12)
                .frame(width: 2 * cell, height: 2 * cell).offset(x: cell, y: cell)
        }
    }

    // MARK: North

    /// Centre and room of each house, as parts of the side.
    private static let rooms: [(x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat)] = [
        (0.5, 0.25, 0.30, 0.26), (0.25, 0.088, 0.33, 0.14), (0.088, 0.25, 0.15, 0.33), (0.25, 0.5, 0.30, 0.26), (0.088, 0.75, 0.15, 0.33), (0.25, 0.912, 0.33, 0.14),
        (0.5, 0.75, 0.30, 0.26), (0.75, 0.912, 0.33, 0.14), (0.912, 0.75, 0.15, 0.33), (0.75, 0.5, 0.30, 0.26), (0.912, 0.25, 0.15, 0.33), (0.75, 0.088, 0.33, 0.14)]
    /// The sign's number sits in the corner nearest the crossing lines.
    private static let numbers: [(CGFloat, CGFloat)] = [
        (0.5, 0.435), (0.25, 0.20), (0.20, 0.25), (0.435, 0.5), (0.20, 0.75), (0.25, 0.80), (0.5, 0.565), (0.75, 0.80), (0.80, 0.75), (0.565, 0.5), (0.80, 0.25), (0.75, 0.20)]

    @ViewBuilder private func north(_ side: CGFloat) -> some View {
        let corner = min(side * 0.07, 22), inset = corner * 0.29
        Path { p in
            p.addRoundedRect(in: CGRect(x: 0, y: 0, width: side, height: side), cornerSize: CGSize(width: corner, height: corner), style: .continuous)
            p.move(to: CGPoint(x: inset, y: inset)); p.addLine(to: CGPoint(x: side - inset, y: side - inset))
            p.move(to: CGPoint(x: side - inset, y: inset)); p.addLine(to: CGPoint(x: inset, y: side - inset))
            p.addLines([CGPoint(x: side / 2, y: 0), CGPoint(x: side, y: side / 2), CGPoint(x: side / 2, y: side), CGPoint(x: 0, y: side / 2)])
            p.closeSubpath()
        }
        .stroke(.white.opacity(0.42), lineWidth: max(1, side / 260))
        ForEach(0..<12, id: \.self) { house in
            let sign = (first + house) % 12, number = Self.numbers[house]
            // A full side triangle stacks against the outer edge, where it is tallest.
            let room = here(sign).count > 3 && Self.rooms[house].h > 0.3 ? (x: Self.rooms[house].x < 0.5 ? 0.056 : 0.944, y: Self.rooms[house].y, w: CGFloat(0.10), h: CGFloat(0.41)) : Self.rooms[house]
            if side > 200 {
                Text("\(sign + 1)").font(.system(size: side * 0.032, weight: .medium)).foregroundStyle(Ink.soft).position(x: number.0 * side, y: number.1 * side)
            }
            cluster(here(sign), lagna: false, width: room.w * side, height: room.h * side, size: side * 0.080)
                .contentShape(Rectangle())
                .position(x: room.x * side, y: room.y * side)
                .help("House \(house + 1), \(Names.signsEnglish[sign])")
        }
    }

    // MARK: Letters

    /// Up to nine short names, wrapped and shrunk to stay inside their room.
    private func cluster(_ here: [Graha], lagna: Bool, width: CGFloat, height: CGFloat, size: CGFloat) -> some View {
        let count = here.count + (lagna ? 1 : 0), wide = width > height * 1.6, tall = height > width * 1.6
        let perLine = tall ? 1 : wide ? (count > 4 ? 4 : max(count, 1)) : count > 6 ? 3 : 2
        let lines = max(1, (count + perLine - 1) / perLine)
        let unit = tradition == .tamil ? 1.75 : tradition.isPlain ? 1.62 : 1.35
        let fit = min(size, (height * 0.92) / (CGFloat(lines) * 1.16), (width * 0.92) / (CGFloat(min(perLine, max(count, 1))) * unit))
        let marks: [Graha?] = (lagna ? [nil] : []) + here.map { Optional($0) }
        return VStack(spacing: -fit * 0.06) {
            ForEach(0..<lines, id: \.self) { line in
                HStack(spacing: fit * 0.26) {
                    ForEach(Array(marks.dropFirst(line * perLine).prefix(perLine).enumerated()), id: \.offset) { _, graha in
                        if let graha { mark(graha, fit) } else {
                            Text(tradition.lagnaLetter).font(.system(size: fit, weight: .bold)).foregroundStyle(Ink.soft).help("Rising sign")
                        }
                    }
                }
            }
        }
        .frame(width: width, height: height)
    }

    @ViewBuilder private func mark(_ graha: Graha, _ size: CGFloat) -> some View {
        if dots { Circle().fill(.white).frame(width: size * 0.64, height: size * 0.64).frame(height: size) } else if spheres { SmallSphere(graha: graha, size: size * 1.2).frame(width: size * 1.2, height: size * 1.16).help(graha.english) } else { letter(graha, size) }
    }

    private func letter(_ graha: Graha, _ size: CGFloat) -> some View {
        Text(tradition.letter(graha)).font(.system(size: size, weight: .semibold)).foregroundStyle(.white)
            .fixedSize()
            .shadow(color: .white.opacity(looking == graha ? 0.9 : 0), radius: 6)
            .scaleEffect(looking == graha ? 1.25 : 1).animation(.easeOut(duration: 0.1), value: looking)
            .contentShape(Rectangle().inset(by: -2))
            .onHover { if $0 { looking = graha } else if looking == graha { looking = nil } }
            .help(graha.english)
    }
}

private struct ChartStyleKey: EnvironmentKey { static let defaultValue = ChartStyle.south }
extension EnvironmentValues {
    public var chartStyle: ChartStyle {
        get { self[ChartStyleKey.self] }
        set { self[ChartStyleKey.self] = newValue }
    }
}

extension View {
    /// Words, script and chart as the person picked them.
    public func naadi(_ store: NaadiStore) -> some View {
        environment(\.tradition, store.tradition).environment(\.chartStyle, store.chartStyle).environment(\.birthMoon, store.birth == nil ? 110 : store.reading?.chart.moonAngle ?? 110)
    }
}
