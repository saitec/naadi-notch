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

    var title: String { ["Your day", "Your chart", "Good hours", "Nine planets", "Your life", "Extras", "At sunrise"][rawValue] }
    var icon: String { ["moon.stars.fill", "square.split.diagonal.2x2.fill", "clock.fill", "circle.hexagongrid.fill", "circle.grid.3x3.fill", "square.grid.2x2.fill", "sunrise.fill"][rawValue] }
    var headline: String {
        ["Point at the notch. Your day is there.", "The sky you were born under.", "Know when to go, and when to wait.", "Pick one up and turn it.",
         "Everything your chart says, in one place.", "It can do more, if you want.", "One line, as your day begins."][rawValue]
    }
    var line: String {
        ["A fresh reading every sunrise: a score, your colours and your numbers.", "Twelve houses and nine planets, drawn from real astronomy.",
         "Green is good for starting. Red is worth sitting out.", "Turn any of them. The Moon is lit the way it is right now.",
         "Twelve parts of life and nine planets, in plain words, each with its source.", "Music, AirPlay, battery, a shelf for files. All off until you ask.",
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
    @Environment(\.chartStyle) private var style

    init(stop: TourStop, reading: DayReading?, analysis: ChartAnalysis?, now: Date, done: @escaping () -> Void) {
        (self.reading, self.analysis, self.now, self.done) = (reading, analysis, now, done)
        _stop = State(initialValue: stop)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            stage.environment(\.birthMoon, reading?.panchang.elongation(at: now) ?? 110).frame(maxWidth: .infinity, maxHeight: .infinity).clipped()
            VStack(alignment: .leading, spacing: 8) {
                Text(stop.headline).type(.large, .bold).lineLimit(1).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader)
                Text(stop.line).type(.lead).foregroundStyle(Ink.soft).lineLimit(2, reservesSpace: false)
            }
            .id(stop).transition(slide(26)).padding(.horizontal, 40).padding(.top, 24)
            HStack(spacing: 8) {
                steps
                Spacer()
                if stop != .day {
                    Button("Back") { go(-1) }.buttonStyle(Quiet()).keyboardShortcut(.leftArrow, modifiers: []).transition(.opacity)
                }
                Button(stop == TourStop.allCases.last ? "Done" : "Next") { go(1) }.buttonStyle(Quiet(main: true)).keyboardShortcut(.rightArrow, modifiers: [])
            }
            .padding(.horizontal, 40).padding(.top, 24).padding(.bottom, 32)
        }
        .foregroundStyle(Ink.words)
        .task {
            guard !still, !reduceMotion else { open = true; return }
            try? await Task.sleep(for: .seconds(0.9))
            withAnimation(Glide.open) { open = true }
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
        withAnimation(Glide.quick) { stop = next }
    }

    /// Where you are, and a way to jump.
    private var steps: some View {
        HStack(spacing: 0) {
            ForEach(TourStop.allCases) { one in
                Button { jump(one) } label: {
                    Capsule().fill(.white.opacity(one == stop ? 1 : 0.24)).frame(width: one == stop ? 24 : 8, height: 8).padding(.vertical, 16).padding(.horizontal, 4).contentShape(Rectangle())
                }
                .buttonStyle(Press()).help(one.title).accessibilityLabel(one.title).accessibilityAddTraits(one == stop ? .isSelected : [])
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
                case .report: life
                case .extras: extras
                default: sunrise
                }
            }
            .padding(.top, stop == .sunrise ? 0 : 48).frame(maxWidth: .infinity, maxHeight: .infinity).transition(slide(80))
        }
    }

    /// The window itself, as it looks: the board, with one part of life standing up.
    @ViewBuilder private var life: some View {
        if let analysis = analysis ?? Self.example {
            Board(BoardChart(analysis), style: style, picked: analysis.houses.max { $0.fill < $1.fill }.map { $0.number - 1 })
                .frame(width: 560, height: 352).background(.black).clipShape(.corner(Corner.large))
                .allowsHitTesting(false).accessibilityHidden(true)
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
        .onAppear { withAnimation(reduceMotion ? Glide.touch : Glide.drift.delay(0.1)) { up = true } }
        .onDisappear { up = false }
    }

    private var planets: some View {
        VStack(spacing: 16) {
            Sphere(graha, elongation: MoonPhase.angle(at: now), stars: false).id(graha).transition(.opacity.combined(with: .scale(scale: 0.95)))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            HStack(spacing: 4) {
                ForEach(Graha.allCases, id: \.self) { one in
                    Button { withAnimation(Glide.quick) { graha = one } } label: {
                        SmallSphere(graha: one, size: 32).frame(width: 48, height: 48).background(.white.opacity(one == graha ? 0.16 : 0), in: Circle()).contentShape(Circle())
                    }
                    .buttonStyle(Press()).help(one.english).accessibilityLabel(one.english).accessibilityAddTraits(one == graha ? .isSelected : [])
                }
            }
        }
    }

    private var extras: some View {
        VStack(spacing: 24) {
            NotchPreview(icons: Self.sample.filter { icons.contains($0) }).frame(width: 624)
            HStack(spacing: 16) {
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

/// The note that comes at sunrise, as macOS shows it.
struct SunriseNote: View {
    let reading: DayReading?
    var body: some View {
        HStack(spacing: 16) {
            SmallSphere(graha: .moon, size: 32).frame(width: 40, height: 40).background(.black, in: .rect(cornerRadius: 8, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                HStack { Text(reading?.headline ?? "Your day").type(.note, .semibold); Spacer(); Text("now").type(.caption).foregroundStyle(Ink.soft) }
                Text(reading?.noteBody ?? "Your colours, your numbers, and when to wait.").type(.note).foregroundStyle(Ink.soft).lineLimit(2)
            }
        }
        .foregroundStyle(Ink.words).multilineTextAlignment(.leading)
        .padding(16).frame(maxWidth: 360).background(Ink.card, in: .rect(cornerRadius: 24, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Ink.raised, lineWidth: 1) }
        .lifts().accessibilityElement(children: .combine)
    }
}
