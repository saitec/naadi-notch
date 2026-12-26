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
            Text(title).type(.lead, .bold)
            Spacer()
            if opens { Image(systemName: "chevron.right").type(.caption, .bold).foregroundStyle(Ink.soft).frame(width: 24, height: 24).background(Ink.raised, in: Circle()) }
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
            Text(name).type(.body, .medium).foregroundStyle(Ink.words).lineLimit(1).minimumScaleFactor(0.8)
            (Text(value).type(.large, .semibold, .rounded) + Text(unit).type(.body, .semibold, .rounded)).foregroundStyle(colour).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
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
        VStack(alignment: .leading, spacing: 16) {
            CardName(title: "Your day", opens: false)
            HStack(spacing: 24) {
                ZStack {
                    ring(Double(reading.score) / 100, .pink, 176, on)
                    ring(clear.left / max(clear.all, 0.1), .green, 128, on)
                    ring(lit, .cyan, 80, on)
                }
                .frame(width: 176, height: 176).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 8) {
                    Figure(name: "Strength", value: "\(reading.score)/100", unit: "", colour: .pink)
                    Figure(name: "Clear daylight left", value: "\(Self.short(clear.left))/\(Self.short(clear.all))", unit: " HRS", colour: .green)
                    Figure(name: "Moon", value: "\(Int((lit * 100).rounded()))", unit: "% LIT", colour: .cyan)
                }
                Spacer(minLength: 0)
            }
            .frame(maxHeight: .infinity)
        }
        .pane()
        .help(reading.reasons.joined(separator: "\n"))
        .onAppear { withAnimation(Glide.drift.delay(0.15)) { drawn = true } }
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
        VStack(alignment: .leading, spacing: 8) {
            Button(action: see) { CardName(title: "Awards").contentShape(Rectangle()) }.buttonStyle(Press())
            HStack(spacing: 4) {
                ForEach(few) { one in
                    Door(room: .award(one.id)) {
                        VStack(spacing: 4) {
                            SmallMedal(award: one, size: 120)
                            Text(one.title).type(.note, .semibold).foregroundStyle(Ink.words).lineLimit(1).minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity).contentShape(Rectangle())
                    }
                    .buttonStyle(Press())
                }
                // Places kept while the medals are struck, so nothing jumps when they come.
                if few.isEmpty { ForEach(0..<4, id: \.self) { _ in Circle().fill(Ink.wash).frame(width: 96, height: 96).frame(maxWidth: .infinity) } }
            }
            .frame(minHeight: 144)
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
            VStack(alignment: .leading, spacing: 16) {
                CardName(title: "Parts of your life")
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .leading), count: 4), alignment: .leading, spacing: 16) {
                    ForEach(houses, id: \.number) { one in
                        HStack(spacing: 8) {
                            Image(systemName: HouseName.all[one.number - 1].icon).type(.body, .semibold).foregroundStyle(one.level.glow)
                                .frame(width: 40, height: 40).background(one.level.glow.opacity(0.18), in: Circle())
                            VStack(alignment: .leading, spacing: 0) {
                                Text(HouseName.all[one.number - 1].short).type(.body, .medium).foregroundStyle(Ink.words)
                                Text(one.level.label).type(.lead, .semibold, .rounded).foregroundStyle(one.level.glow)
                            }
                            .lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .pane(presses: true)
        }
        .buttonStyle(Press(card: true)).accessibilityHint("Opens the report")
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
        HStack(spacing: 4) {
            ForEach(SettingsPage.allCases) { one in
                Button { withAnimation(reduceMotion ? nil : Glide.quick) { page = one } } label: {
                    VStack(spacing: 4) {
                        Image(systemName: one.icon).type(.lead, .semibold).frame(height: 24)
                        Text(one.title).type(.caption, .semibold).lineLimit(1)
                    }
                    .foregroundStyle(page == one ? Ink.accent : Ink.words)
                    .frame(width: 80, height: 48)
                    .background { if page == one { Capsule().fill(Ink.raised).matchedGeometryEffect(id: "here", in: space) } }
                    .contentShape(.capsule)
                }
                .buttonStyle(Press(onGlass: true)).keyboardShortcut(KeyEquivalent(Character("\(one.rawValue + 1)")), modifiers: .command)
                .accessibilityAddTraits(page == one ? .isSelected : [])
            }
        }
        .padding(4).glass(Capsule(style: .circular), .bar, interactive: true)
        .accessibilityElement(children: .contain).accessibilityLabel("Pages")
    }
}
