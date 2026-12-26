//
//  Summary.swift
//  NaadiUI
//
//  The cards on Home: today as three rings, the newest medals, and the twelve
//  parts of a life at a glance. Each has a name, one picture, and somewhere to go.
//

import NaadiKit
import SwiftUI

/// The name of a card, and the arrow that says it opens.
struct CardName: View {
    let title: String
    var opens = true
    var body: some View {
        HStack {
            Text(title).font(.system(size: 18, weight: .bold)).tracking(-0.2)
            Spacer()
            if opens { Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)).foregroundStyle(Ink.soft).frame(width: 26, height: 26).background(.white.opacity(0.10), in: Circle()) }
        }
        .foregroundStyle(Ink.words)
    }
}

/// A big number in its own colour, its unit small and high.
struct Figure: View {
    let name: String
    let value: String
    let unit: String
    let colour: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(name).font(.system(size: 14, weight: .medium)).foregroundStyle(Ink.words)
            (Text(value).font(.system(size: 32, weight: .semibold, design: .rounded)) + Text(unit).font(.system(size: 15, weight: .semibold, design: .rounded))).foregroundStyle(colour).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Today as rings: how strong the day is, how much clear daylight is left, and how full the Moon is.
struct RingsPane: View {
    let reading: DayReading
    let now: Date
    @State private var drawn = false
    @Environment(\.naadiStill) private var still
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Daylight outside the hours people wait through, in hours: what is left, and the whole of it.
    static func clear(_ reading: DayReading, _ now: Date) -> (left: Double, all: Double) {
        let day = reading.panchang, bad = day.muhurtas.filter { $0.kind.isOnDial && !$0.kind.isGood }.map(\.window).sorted { $0.start < $1.start }
        func hours(from start: Date) -> Double {
            var at = min(max(start, day.sunrise), day.sunset), sum = 0.0
            for one in bad where one.end > at && one.start < day.sunset {
                sum += max(0, one.start.timeIntervalSince(at))
                at = min(max(at, one.end), day.sunset)
            }
            return (sum + day.sunset.timeIntervalSince(at)) / 3600
        }
        return (hours(from: now), hours(from: day.sunrise))
    }

    var body: some View {
        let clear = Self.clear(reading, now), lit = (1 - cos(reading.panchang.elongation(at: now) * .pi / 180)) / 2, on = drawn || still || reduceMotion
        VStack(alignment: .leading, spacing: 14) {
            CardName(title: "Your day", opens: false)
            HStack(spacing: 32) {
                ZStack {
                    ring(Double(reading.score) / 100, .pink, 176, on)
                    ring(clear.left / max(clear.all, 0.1), .green, 132, on)
                    ring(lit, .cyan, 88, on)
                }
                .frame(width: 176, height: 176).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 9) {
                    Figure(name: "Strength", value: "\(reading.score)/100", unit: "", colour: .pink)
                    Figure(name: "Clear daylight left", value: "\(Self.short(clear.left))/\(Self.short(clear.all))", unit: "HRS", colour: .green)
                    Figure(name: "Moon", value: "\(Int((lit * 100).rounded()))", unit: "% LIT", colour: .cyan)
                }
                Spacer(minLength: 0)
            }
            .frame(maxHeight: .infinity)
        }
        .pane()
        .help(reading.reasons.joined(separator: "\n"))
        .onAppear { withAnimation(.spring(response: 0.9, dampingFraction: 1).delay(0.15)) { drawn = true } }
    }

    private static func short(_ hours: Double) -> String { hours.formatted(.number.precision(.fractionLength(0...1))) }
    private func ring(_ value: Double, _ colour: Color, _ size: CGFloat, _ on: Bool) -> some View {
        RingGauge(value: on ? value : 0, colour: colour, size: size, line: 20) { EmptyView() }
    }
}

/// The three newest medals.
struct AwardsPane: View {
    let awards: [Award]
    let see: () -> Void

    /// One from each family where it can, so the card is never three of the same.
    private var few: [Award] {
        let mine = awards.filter(\.isEarned)
        var out = Award.Family.allCases.compactMap { family in mine.first { $0.family == family } }
        out += mine.filter { one in !out.contains { $0.id == one.id } }
        return Array(out.prefix(4))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button(action: see) { CardName(title: "Awards").contentShape(Rectangle()) }.buttonStyle(Press())
            HStack(spacing: 4) {
                ForEach(few) { one in
                    Door(room: .award(one.id)) {
                        VStack(spacing: 4) {
                            SmallMedal(award: one, size: 118)
                            Text(one.title).font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.words).lineLimit(1).minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity).contentShape(Rectangle())
                    }
                    .buttonStyle(Press())
                }
            }
            .frame(minHeight: 146)
        }
        .pane()
    }
}

/// The twelve parts of a life, and how well the chart supports each.
struct LifePane: View {
    let houses: [House]
    let read: () -> Void

    var body: some View {
        Button(action: read) {
            VStack(alignment: .leading, spacing: 18) {
                CardName(title: "Parts of your life")
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .leading), count: 4), alignment: .leading, spacing: 18) {
                    ForEach(houses, id: \.number) { one in
                        HStack(spacing: 11) {
                            Image(systemName: HouseName.all[one.number - 1].icon).font(.system(size: 15, weight: .semibold)).foregroundStyle(one.level.glow)
                                .frame(width: 40, height: 40).background(one.level.glow.opacity(0.18), in: Circle())
                            VStack(alignment: .leading, spacing: 1) {
                                Text(HouseName.all[one.number - 1].short).font(.system(size: 14, weight: .medium)).foregroundStyle(Ink.words)
                                Text(one.level.label).font(.system(size: 16, weight: .semibold, design: .rounded)).foregroundStyle(one.level.glow)
                            }
                            .lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .pane(presses: true)
        }
        .buttonStyle(Press()).accessibilityHint("Opens the report")
    }
}

extension House.Level {
    var glow: Color {
        switch self {
        case .strong: return .green
        case .steady: return .cyan
        case .mixed: return .yellow
        case .care: return .orange
        }
    }
}

// MARK: - The bar

/// The way between pages, floating at the foot of the window with everything passing beneath it.
struct TabBar: View {
    @Binding var page: SettingsPage
    @Namespace private var space
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 2) {
            ForEach(SettingsPage.allCases) { one in
                Button { withAnimation(reduceMotion ? nil : Glide.quick) { page = one } } label: {
                    VStack(spacing: 3) {
                        Image(systemName: one.icon).font(.system(size: 18, weight: .semibold)).frame(height: 21)
                        Text(one.title).font(.system(size: 11, weight: .semibold)).lineLimit(1)
                    }
                    .foregroundStyle(page == one ? Ink.accent : Ink.words)
                    .frame(width: 82, height: 50)
                    .background { if page == one { Capsule().fill(.white.opacity(0.13)).matchedGeometryEffect(id: "here", in: space) } }
                    .contentShape(.capsule)
                }
                .buttonStyle(Press()).keyboardShortcut(KeyEquivalent(Character("\(one.rawValue + 1)")), modifiers: .command)
                .accessibilityAddTraits(page == one ? .isSelected : [])
            }
        }
        .padding(5).modifier(BarGlass())
        .accessibilityElement(children: .contain).accessibilityLabel("Pages")
    }
}

/// Content runs under the bar, so it is always something you can read on: glass, or a dark frost where there is none.
private struct BarGlass: ViewModifier {
    @Environment(\.naadiStill) private var still
    @Environment(\.accessibilityReduceTransparency) private var solid

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *), !still, !solid { content.glassEffect(.regular.tint(.black.opacity(0.35)).interactive(), in: .capsule) } else { frosted(content) }
        #else
        frosted(content)
        #endif
    }

    private func frosted(_ content: Content) -> some View {
        content.background {
            if !still, !solid { Capsule().fill(.regularMaterial) }
            Capsule().fill(Color(white: 0.11).opacity(still || solid ? 0.96 : 0.5))
            RoundedRectangle(cornerRadius: 30, style: .circular).strokeBorder(.white.opacity(0.16), lineWidth: 1)
        }
    }
}
