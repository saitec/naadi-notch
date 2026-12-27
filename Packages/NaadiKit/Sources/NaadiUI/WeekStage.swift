//
//  WeekStage.swift
//  NaadiUI
//
//  The week ahead.
//

import NaadiKit
import SwiftUI

/// Seven days, worked out from the sky ahead. Press one and the line beneath changes.
struct WeekStage: View {
    @ObservedObject var store: NaadiStore
    let today: DayReading
    @State private var days: [DayReading] = []
    /// Tomorrow first: today is already at the top of the page.
    @State private var picked = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var all: [DayReading] { days.first?.panchang.window == today.panchang.window ? days : [today] }

    var body: some View {
        let all = all, one = all[min(picked, all.count - 1)]
        VStack(alignment: .leading, spacing: 24) {
            HStack(alignment: .bottom, spacing: 8) { ForEach(0..<7, id: \.self) { i in bar(i, all) } }.frame(height: 280)
            VStack(alignment: .leading, spacing: 4) {
                Text(min(picked, all.count - 1) == 0 ? "Today" : picked == 1 ? "Tomorrow" : name(one, .wide)).type(.lead, .semibold).foregroundStyle(.white.opacity(0.96)).reads()
                Text(one.headline).type(.title, .bold).lineLimit(2).minimumScaleFactor(0.8)
            }
            .id(picked).transition(.opacity)
        }
        .task(id: "\(today.panchang.window.start)\(today.score)\(store.ayanamsa.rawValue)\(store.birth.hashValue)") {
            picked = 1
            guard let birth = store.birth, let place = store.todayPlace else { return }
            let ayanamsa = store.ayanamsa, now = store.now
            let found = await Task.detached(priority: .userInitiated) {
                (0..<7).compactMap { ahead in
                    place.calendar.date(byAdding: .day, value: ahead, to: now).flatMap { try? Naadi.reading(at: $0, place: place, birth: birth, ayanamsa: ayanamsa) }
                }
            }.value
            guard !Task.isCancelled, found.count == 7 else { return }
            withAnimation(reduceMotion ? nil : Glide.turn) { days = found }
        }
    }

    private func bar(_ i: Int, _ all: [DayReading]) -> some View {
        let day = i < all.count ? all[i] : nil, on = i == min(picked, all.count - 1)
        return Button { withAnimation(Glide.quick) { picked = i } } label: {
            VStack(spacing: 8) {
                Spacer(minLength: 0)
                Text(day.map { "\($0.score)" } ?? " ").type(.lead, .bold, .rounded).monospacedDigit().foregroundStyle(.white.opacity(on ? 1 : 0.64))
                // The pale track is a hundred, so a day can be read by itself.
                Capsule().fill(on ? Ink.raised : Ink.wash).overlay(alignment: .bottom) {
                    if let day { Capsule().fill(Color.white.opacity(on ? 0.96 : 0.48)).frame(height: max(32, 208 * CGFloat(day.score) / 100)) }
                }
                .frame(width: 32, height: 208)
                Text(day.map { name($0, .narrow) } ?? " ").type(.body, on ? .bold : .medium).foregroundStyle(.white.opacity(on ? 1 : 0.64))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
        }
        .buttonStyle(Press(card: true)).disabled(day == nil)
        .accessibilityLabel(day.map { "\(name($0, .wide)), \($0.score) out of 100, \($0.strength.label)" } ?? "").accessibilityAddTraits(on ? .isSelected : [])
    }

    private func name(_ day: DayReading, _ width: Date.FormatStyle.Symbol.Weekday) -> String {
        var style = Date.FormatStyle.dateTime.weekday(width)
        style.timeZone = day.panchang.place.timeZone
        return day.panchang.sunrise.formatted(style)
    }
}
