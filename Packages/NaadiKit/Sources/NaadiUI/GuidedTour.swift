//
//  GuidedTour.swift
//  NaadiUI
//
//  What the app can do, one stop at a time. The person leads: nothing moves on
//  by itself, and every stop has something real in it to touch.
//

import NaadiKit
import SwiftUI

public enum TourStop: Int, CaseIterable, Identifiable, Sendable {
    case day, chart, hours, planets, report, extras, sunrise
    public var id: Int { rawValue }

    var title: String { ["Your day", "Your chart", "Good hours", "Nine planets", "The report", "Extras", "At sunrise"][rawValue] }
    var icon: String { ["moon.stars.fill", "square.split.diagonal.2x2.fill", "clock.fill", "circle.hexagongrid.fill", "book.pages.fill", "square.grid.2x2.fill", "sunrise.fill"][rawValue] }
    var headline: String {
        ["Point at the notch. Your day is there.", "The sky you were born under.", "Know when to go, and when to wait.", "Pick one up and turn it.",
         "Everything your chart says, in one scroll.", "It can do more, if you want.", "One line, as your day begins."][rawValue]
    }
    var line: String {
        ["A fresh reading every sunrise: a score, your colours and your numbers.", "Twelve houses and nine planets, drawn from real astronomy.",
         "Green is good for starting. Red is worth sitting out.", "Turn any of them. The Moon is lit the way it is right now.",
         "\(ReportChapter.allCases.count) chapters of charts, in plain words, each with its source.", "Music, AirPlay, battery, a shelf for files. All off until you ask.",
         "A quiet note with the day's colours and the hour to avoid."][rawValue]
    }
    fileprivate var inNotch: Bool { rawValue < 3 }
}

struct GuidedTour: View {
    let reading: DayReading?
    let analysis: ChartAnalysis?
    let now: Date
    let done: () -> Void
    @State private var stop: TourStop
    /// 1 going on, -1 going back, so pages leave and arrive the right way.
    @State private var way: CGFloat = 1
    @State private var open = false
    @State private var up = false
    @State private var graha = Graha.moon
    @State private var icons: Set<String> = ["music.note"]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.naadiStill) private var still

    init(stop: TourStop, reading: DayReading?, analysis: ChartAnalysis?, now: Date, done: @escaping () -> Void) {
        (self.reading, self.analysis, self.now, self.done) = (reading, analysis, now, done)
        _stop = State(initialValue: stop)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            stage.frame(maxWidth: .infinity, maxHeight: .infinity).clipped()
            VStack(alignment: .leading, spacing: 8) {
                Text(stop.headline).font(.system(size: 32, weight: .bold)).tracking(-0.6).lineLimit(1).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader)
                Text(stop.line).font(.system(size: 17)).foregroundStyle(Ink.soft).lineLimit(2, reservesSpace: false)
            }
            .id(stop).transition(slide(26)).padding(.horizontal, 36).padding(.top, 20)
            HStack(spacing: 10) {
                steps
                Spacer()
                if stop != .day {
                    Button("Back") { go(-1) }.buttonStyle(Quiet()).keyboardShortcut(.leftArrow, modifiers: []).transition(.opacity)
                }
                Button(stop == TourStop.allCases.last ? "Done" : "Next") { go(1) }.buttonStyle(Quiet(main: true)).keyboardShortcut(.rightArrow, modifiers: [])
            }
            .padding(.horizontal, 36).padding(.top, 22).padding(.bottom, 28)
        }
        .foregroundStyle(Ink.words)
        .task {
            guard !still, !reduceMotion else { open = true; return }
            try? await Task.sleep(for: .seconds(0.9))
            withAnimation(.spring(duration: 0.5, bounce: 0.15)) { open = true }
        }
    }

    private func slide(_ far: CGFloat) -> AnyTransition {
        reduceMotion ? .opacity : .asymmetric(insertion: .offset(x: far * way).combined(with: .opacity), removal: .offset(x: -far * way).combined(with: .opacity))
    }

    private func go(_ step: Int) {
        guard let next = TourStop(rawValue: stop.rawValue + step) else { return done() }
        jump(next)
    }

    private func jump(_ next: TourStop) {
        way = next.rawValue >= stop.rawValue ? 1 : -1
        withAnimation(.spring(response: 0.38, dampingFraction: 1)) { stop = next }
    }

    /// Where you are, and a way to jump.
    private var steps: some View {
        HStack(spacing: 6) {
            ForEach(TourStop.allCases) { one in
                Button { jump(one) } label: {
                    Capsule().fill(.white.opacity(one == stop ? 1 : 0.24)).frame(width: one == stop ? 26 : 8, height: 8).padding(.vertical, 12).contentShape(Rectangle())
                }
                .buttonStyle(.plain).help(one.title).accessibilityLabel(one.title).accessibilityAddTraits(one == stop ? .isSelected : [])
            }
        }
    }

    // MARK: The stage

    @ViewBuilder private var stage: some View {
        if stop.inNotch {
            // One Mac for three stops: only what is in the notch changes.
            MockMac(open: open || still, scale: 1.12) { notchPage }.padding(.horizontal, 48).padding(.top, 48)
                .transition(slide(80)).accessibilityElement(children: .ignore).accessibilityLabel("Example of the open notch: \(stop.title)")
        } else {
            Group {
                switch stop {
                case .planets: planets
                case .report: PageFan(analysis: analysis ?? Self.example, now: now, side: 250, spread: true)
                case .extras: extras
                default: sunrise
                }
            }
            .padding(.top, stop == .sunrise ? 0 : 44).frame(maxWidth: .infinity, maxHeight: .infinity).transition(slide(80))
        }
    }

    private static let example = NotchTour.example.map { ChartAnalysis($0.chart) }

    @ViewBuilder private var notchPage: some View {
        if let reading = NotchTour.example {
            switch stop {
            case .chart: ChartPage(reading: reading, now: NotchTour.morning, looking: nil).transition(.opacity)
            case .hours: TacticalPage(reading: reading, now: NotchTour.morning).transition(.opacity)
            default: TodayPage(reading: reading, now: NotchTour.morning).transition(.opacity)
            }
        }
    }

    /// The Sun comes up from under the edge, and the note with it.
    private var sunrise: some View {
        GeometryReader { geo in
            let side = geo.size.width * 0.52
            Sphere(.sun, stars: false).frame(width: side, height: side).position(x: geo.size.width / 2, y: geo.size.height + side * (up || still ? 0.10 : 0.45))
            SunriseNote(reading: reading ?? NotchTour.example).scaleEffect(1.25).position(x: geo.size.width / 2, y: geo.size.height * 0.27).opacity(up || still ? 1 : 0).offset(y: up || still || reduceMotion ? 0 : -16)
        }
        .onAppear { withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 1.1, dampingFraction: 1).delay(0.1)) { up = true } }
        .onDisappear { up = false }
    }

    private var planets: some View {
        VStack(spacing: 18) {
            Sphere(graha, elongation: MoonPhase.angle(at: now), stars: false).id(graha).transition(.opacity.combined(with: .scale(scale: 0.95)))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            HStack(spacing: 4) {
                ForEach(Graha.allCases, id: \.self) { one in
                    Button { withAnimation(Glide.quick) { graha = one } } label: {
                        SmallSphere(graha: one, size: 28).frame(width: 46, height: 46).background(.white.opacity(one == graha ? 0.16 : 0), in: Circle()).contentShape(Circle())
                    }
                    .buttonStyle(Press()).help(one.english).accessibilityLabel(one.english).accessibilityAddTraits(one == graha ? .isSelected : [])
                }
            }
        }
    }

    private var extras: some View {
        VStack(spacing: 26) {
            NotchPreview(icons: Self.sample.filter { icons.contains($0) }).frame(width: 620)
            HStack(spacing: 12) {
                ForEach(Self.sample, id: \.self) { icon in
                    Button { withAnimation(Glide.quick) { if !icons.insert(icon).inserted { icons.remove(icon) } } } label: { Lamp(icon: icon, colour: Ink.accent, isOn: icons.contains(icon), size: 52) }
                        .buttonStyle(Press()).accessibilityLabel(icon).accessibilityAddTraits(icons.contains(icon) ? .isSelected : [])
                }
            }
        }
    }
    private static let sample = ["music.note", "airplayaudio", "speaker.wave.2.fill", "battery.75percent", "calendar", "tray.and.arrow.down.fill", "web.camera", "cup.and.saucer.fill"]
}

// MARK: - Pictures the tour and the pages share

/// Three pages of the report, held like a hand of cards. They spread when you point at them.
struct PageFan: View {
    let analysis: ChartAnalysis?
    let now: Date
    let side: CGFloat
    var spread = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.chartStyle) private var style

    var body: some View {
        if let analysis {
            let lean = spread ? 9.0 : 5.0, far = side * (spread ? 0.78 : 0.42)
            ZStack {
                leaf("A whole life") { LifeRing(periods: analysis.periods, now: now) }.rotationEffect(.degrees(-lean), anchor: .bottom).offset(x: -far, y: side * 0.05)
                leaf("Twelve houses") { PetalWheel(houses: analysis.houses, picked: .constant(nil)) }.rotationEffect(.degrees(lean), anchor: .bottom).offset(x: far, y: side * 0.05)
                leaf("Your chart") {
                    KundliChart(style: style, first: analysis.first, hasLagna: !analysis.countsFromMoon, places: analysis.placements.map { ($0.graha, $0.sign) })
                }
            }
            .animation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.85), value: spread)
            .allowsHitTesting(false).accessibilityHidden(true)
        }
    }

    private func leaf(_ title: String, @ViewBuilder picture: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: side * 0.05) {
            Text(title).font(.system(size: max(11, side * 0.062), weight: .bold)).foregroundStyle(Ink.words)
            picture().frame(width: side * 0.84, height: side * 0.84)
        }
        .padding(side * 0.08).frame(width: side, height: side * 1.14, alignment: .top)
        .background(Ink.panel, in: .rect(cornerRadius: side * 0.09, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: side * 0.09, style: .continuous).strokeBorder(.white.opacity(0.14), lineWidth: 1) }
        .shadow(color: .black.opacity(0.45), radius: 14, y: 8)
    }
}

/// The note that comes at sunrise, as macOS shows it.
struct SunriseNote: View {
    let reading: DayReading?
    var body: some View {
        HStack(spacing: 12) {
            SmallSphere(graha: .moon, size: 30).frame(width: 40, height: 40).background(.black, in: .rect(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                HStack { Text(reading?.headline ?? "Your day").font(.system(size: 13, weight: .semibold)); Spacer(); Text("now").font(.system(size: 11)).foregroundStyle(Ink.soft) }
                Text(reading?.noteBody ?? "Your colours, your numbers, and when to wait.").font(.system(size: 12)).foregroundStyle(Ink.soft).lineLimit(2)
            }
        }
        .foregroundStyle(Ink.words).multilineTextAlignment(.leading)
        .padding(12).frame(maxWidth: 360).background(Color(white: 0.17), in: .rect(cornerRadius: 20, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.white.opacity(0.12), lineWidth: 1) }
        .shadow(color: .black.opacity(0.4), radius: 16, y: 8).accessibilityElement(children: .combine)
    }
}
