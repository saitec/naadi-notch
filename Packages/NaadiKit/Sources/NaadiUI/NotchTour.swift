//
//  NotchTour.swift
//  NaadiUI
//
//  What the app does, shown rather than told: the top of a MacBook whose notch
//  opens onto the real pages, filled with an example person's morning.
//

import NaadiKit
import SwiftUI

public struct NotchTour: View {
    public enum Scene: Int, CaseIterable {
        case day, chart, hours

        var name: String { ["Your day", "Your chart", "Good hours"][rawValue] }
        var icon: String { ["moon.stars.fill", "square.split.diagonal.2x2.fill", "clock.fill"][rawValue] }
        var says: String {
            ["A new reading every morning, with your colours and numbers.",
             "The planets when you were born. Point at one to see it close.",
             "When to go ahead, and when to wait."][rawValue]
        }
    }

    @State private var scene: Scene
    @State private var open = false
    @State private var looking: Graha?
    /// Plays by itself until someone picks.
    @State private var playing = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.naadiStill) private var still

    public init(scene: Scene = .day) { _scene = State(initialValue: scene) }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            MockMac(open: open || still) { page }
                .padding(.horizontal, -24)
                .frame(maxHeight: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Example of the open notch: \(scene.name)")
            Text(scene.says).type(.lead, .medium).foregroundStyle(Ink.words)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .topLeading)
                .id(scene).transition(.opacity)
                .padding(.top, 16)
            GlassTabs(Scene.allCases, picked: Binding(get: { scene }, set: { playing = false; show($0) }), height: 32) { Text($0.name) }
            .padding(.top, 8)
        }
        .task {
            guard !still else { return }
            guard !reduceMotion else { open = true; return }
            try? await Task.sleep(for: .seconds(1.1))
            withAnimation(Glide.open) { open = true }
        }
        .task(id: scene) {
            guard !still, !reduceMotion else { return }
            do {
                try await Task.sleep(for: .seconds(scene == .day ? 5.5 : 2.2))
                if scene == .chart {
                    withAnimation(Glide.turn) { looking = .saturn }
                    try await Task.sleep(for: .seconds(3))
                } else if scene == .hours { try await Task.sleep(for: .seconds(2.5)) }
                if playing { show(Scene(rawValue: (scene.rawValue + 1) % Scene.allCases.count)!) }
            } catch {}
        }
    }

    private func show(_ next: Scene) {
        withAnimation(Glide.quick) { (scene, looking) = (next, nil) }
    }

    @ViewBuilder private var page: some View {
        if let reading = Self.example {
            switch scene {
            case .day: TodayPage(reading: reading, now: Self.morning).transition(.blurReplace)
            case .chart: ChartPage(reading: reading, now: Self.morning, looking: looking).id(looking).transition(.blurReplace)
            case .hours: TacticalPage(reading: reading, now: Self.morning).transition(.blurReplace)
            }
        }
    }

    // A made-up person in Delhi, on today's real sky, at half past nine.
    static let delhi = Place(name: "New Delhi", latitude: 28.6358, longitude: 77.2245, timeZoneID: "Asia/Kolkata")
    static let morning = delhi.calendar.date(bySettingHour: 9, minute: 30, second: 0, of: Date()) ?? Date()
    static let example = try? Naadi.reading(at: morning, place: delhi, birth: BirthDetails(year: 1995, month: 1, day: 12, hour: 6, minute: 0, place: delhi), ayanamsa: .lahiri)
}

/// The top half of a MacBook screen. The pointer goes to the notch and it opens.
struct MockMac<Page: View>: View {
    let open: Bool
    /// The real open notch is 640 by 200 points.
    var scale: CGFloat = 0.70
    @ViewBuilder let page: Page
    @Environment(\.naadiStill) private var still
    @State private var pointed = false

    var body: some View {
        ZStack(alignment: .top) {
            Wallpaper()
            HStack(spacing: 8) {
                Image(systemName: "apple.logo")
                Text("Finder").fontWeight(.semibold)
                Text("File"); Text("Edit")
                Spacer()
                Image(systemName: "wifi"); Image(systemName: "battery.75percent")
                Text("9:30").opacity(open ? 0 : 1)
            }
            .type(.caption).foregroundStyle(.white.opacity(0.8)).padding(.horizontal, 16).frame(height: 24)
            UnevenRoundedRectangle(bottomLeadingRadius: open ? 20 : 8, bottomTrailingRadius: open ? 20 : 8, style: .continuous)
                .fill(.black)
                .frame(width: open ? 640 * scale : 130, height: open ? 200 * scale : 22)
                .overlay(alignment: .top) {
                    if open {
                        VStack(spacing: 0) {
                            header.frame(height: 40)
                            page.foregroundStyle(Ink.words).frame(width: 576, height: 136)
                        }
                        .frame(width: 640, height: 200, alignment: .top)
                        .scaleEffect(scale, anchor: .top)
                        .frame(width: 640 * scale, height: 200 * scale, alignment: .top)
                        .transition(.opacity)
                    }
                }
                .clipped()
            Image(systemName: "cursorarrow").type(.lead, .semibold)
                .foregroundStyle(.black, .white).shadow(color: .black.opacity(0.4), radius: 4, y: 1) // drawn
                .offset(x: pointed ? 44 : 150, y: pointed ? 12 : 150)
                .opacity(open ? 0 : 1)
        }
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 16, topTrailingRadius: 16, style: .continuous))
        .padding(8)
        .background(.black, in: UnevenRoundedRectangle(topLeadingRadius: 16, topTrailingRadius: 16, style: .continuous))
        .overlay { UnevenRoundedRectangle(topLeadingRadius: 16, topTrailingRadius: 16, style: .continuous).strokeBorder(Color(white: 0.32), lineWidth: 1) } // drawn
        .safeAreaInset(edge: .bottom, spacing: 0) {
            UnevenRoundedRectangle(bottomLeadingRadius: 8, bottomTrailingRadius: 8, style: .continuous).fill(Color(white: 0.46)).frame(height: 10) // drawn
                .overlay(alignment: .top) { UnevenRoundedRectangle(bottomLeadingRadius: 4, bottomTrailingRadius: 4).fill(Color(white: 0.32)).frame(width: 72, height: 4) } // drawn
                .padding(.horizontal, -8)
        }
        .allowsHitTesting(false).environment(\.isBehind, true)
        .onAppear { withAnimation(Glide.drift.delay(0.3)) { pointed = true } }
    }

    private var header: some View {
        HStack(spacing: 16) {
            ForEach(["moon.stars.fill", "square.split.diagonal.2x2.fill", "clock.fill", "music.note"], id: \.self) { Image(systemName: $0) }
            Spacer()
            Image(systemName: "gearshape.fill")
        }
        .type(.note, .medium).foregroundStyle(Ink.soft).padding(.horizontal, 32)
    }
}
