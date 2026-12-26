//
//  Stages.swift
//  NaadiUI
//
//  What stands beside the menu: one large picture for whatever is chosen, and
//  a few words under it. Each is composed once, on a 480 by 440 stage.
//

import NaadiKit
import SwiftUI

/// The size every stage is composed at.
enum Stage { static let size = CGSize(width: 480, height: 440), picture: CGFloat = 288 }

/// A picture, a large line and a small one. Most stages are this.
struct Plate<Picture: View>: View {
    let title: String
    var line = ""
    @ViewBuilder let picture: Picture
    var body: some View {
        VStack(spacing: 24) {
            picture.frame(maxWidth: .infinity).frame(height: Stage.picture)
            VStack(spacing: 8) {
                Text(title).type(.title, .bold).reads().lineLimit(2).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader)
                if !line.isEmpty { Text(line).type(.body, .medium).lineSpacing(4).foregroundStyle(.white.opacity(0.96)).reads().lineLimit(4).minimumScaleFactor(0.85) }
            }
            .multilineTextAlignment(.center).frame(maxWidth: 424)
            Spacer(minLength: 0)
        }
    }
}

// MARK: - Today

/// The Moon as it is now, inside the day's score.
struct DayStage: View {
    let reading: DayReading
    let now: Date

    var body: some View {
        let clear = reading.clear(at: now), elongation = reading.panchang.elongation(at: now), lit = (1 - cos(elongation * .pi / 180)) / 2
        let moment = Moment(reading, at: now)
        VStack(spacing: 24) {
            RingGauge(value: Double(reading.score) / 100, colour: .white, size: 280, line: 8) {
                // The drawing keeps a fifth of its frame for glow.
                Sphere(elongation: elongation, stars: false).frame(width: 288, height: 288).frame(width: 232, height: 232)
            }
            // What to do this minute, in words and in colour.
            HStack(spacing: 8) {
                Image(systemName: moment.symbol).type(.lead, .bold).foregroundStyle(moment.colour)
                Text("\(moment.word) until \(Clock(reading.panchang).time(moment.until))").type(.lead, .bold)
                if let running = moment.running { Text(running.kind.name).type(.lead, .medium).foregroundStyle(.white.opacity(0.8)) }
            }
            .lineLimit(1).padding(.horizontal, 24).frame(height: 48).background(.black.opacity(0.48), in: .capsule).help(moment.said)
            HStack(alignment: .top, spacing: 0) {
                figure("\(reading.score)", "", reading.strength.label)
                figure(Self.short(clear.left), " h", "clear daylight left")
                figure("\(Int((lit * 100).rounded()))", "%", "of the Moon lit")
            }
        }
        .frame(maxHeight: .infinity).help(reading.reasons.joined(separator: "\n"))
    }

    private static func short(_ hours: Double) -> String { hours.formatted(.number.precision(.fractionLength(0...1))) }
    private func figure(_ value: String, _ unit: String, _ name: String) -> some View {
        VStack(spacing: 4) {
            (Text(value).type(.large, .bold, .rounded) + Text(unit).type(.lead, .semibold, .rounded)).monospacedDigit()
            Text(name).type(.body).foregroundStyle(.white.opacity(0.96)).reads()
        }
        .lineLimit(1).frame(maxWidth: .infinity).accessibilityElement(children: .combine)
    }
}

extension DayReading {
    /// Daylight outside the hours people wait through, in hours: what is left, and the whole of it.
    func clear(at now: Date) -> (left: Double, all: Double) {
        let day = panchang, bad = day.muhurtas.filter { $0.kind.isOnDial && !$0.kind.isGood }.map(\.window).sorted { $0.start < $1.start }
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
}

/// What to leave alone today, and why.
struct SkipStage: View {
    let cautions: [Caution]
    let clock: Clock
    var body: some View {
        VStack(alignment: .leading, spacing: 32) {
            ForEach(cautions.prefix(5), id: \.self) { one in
                HStack(spacing: 16) {
                    Image(systemName: one.icon).type(.title, .semibold).frame(width: 72, height: 72).background(.white.opacity(0.16), in: Circle())
                    VStack(alignment: .leading, spacing: 4) {
                        Text(one.title).type(.title, .bold).reads().lineLimit(1).minimumScaleFactor(0.8)
                        Text(one.window.map { clock.range($0) + ". " + one.detail } ?? one.detail).type(.body).foregroundStyle(.white.opacity(0.96)).reads().lineLimit(2)
                    }
                }
                .help(one.why).accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

/// Seven days, worked out from the sky ahead. Press one and the line beneath changes.
struct WeekStage: View {
    @ObservedObject var store: NaadiStore
    let today: DayReading
    @State private var days: [DayReading] = []
    @State private var picked = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var all: [DayReading] { days.first?.panchang.window == today.panchang.window ? days : [today] }

    var body: some View {
        let all = all, one = all[min(picked, all.count - 1)]
        VStack(spacing: 32) {
            HStack(alignment: .bottom, spacing: 8) { ForEach(0..<7, id: \.self) { i in bar(i, all) } }.frame(height: 280)
            VStack(spacing: 8) {
                Text(picked == 0 ? "Today" : name(one, .wide)).type(.lead, .semibold).foregroundStyle(.white.opacity(0.96)).reads()
                Text(one.headline).type(.title, .bold).lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.center)
            }
            .id(picked).transition(.opacity)
        }
        .frame(maxHeight: .infinity)
        .task(id: "\(today.panchang.window.start)\(today.score)\(store.ayanamsa.rawValue)\(store.birth.hashValue)") {
            picked = 0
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
        let day = i < all.count ? all[i] : nil, on = i == picked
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

/// The long stretch of life the chart says you are in, and how far through it.
struct PeriodStage: View {
    let period: Dasha
    let now: Date
    var body: some View {
        let whole = period.window.end.timeIntervalSince(period.window.start), part = min(max(now.timeIntervalSince(period.window.start) / whole, 0), 1)
        Plate(title: "\(Int(part * 100))% through your \(period.lord.english) years", line: "\(period.window.start.formatted(.dateTime.year())) to \(period.window.end.formatted(.dateTime.year()))") {
            RingGauge(value: part, colour: .white, size: Stage.picture, line: 8) { SmallSphere(graha: period.lord, size: 200) }
        }
    }
}

/// The twelve parts of a life, and how well the chart supports each.
struct LifeStage: View {
    let houses: [House]
    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 3), spacing: 32) {
            ForEach(houses, id: \.number) { one in
                VStack(spacing: 4) {
                    Image(systemName: HouseName.all[one.number - 1].icon).type(.heading, .semibold).foregroundStyle(one.level.glow).frame(width: 48, height: 48).background(.black.opacity(0.24), in: Circle())
                    Text(HouseName.all[one.number - 1].short).type(.body, .semibold).padding(.top, 4)
                    Text(one.level.label).type(.note).foregroundStyle(.white.opacity(0.96)).reads()
                }
                .lineLimit(1).accessibilityElement(children: .combine)
            }
        }
        .frame(maxHeight: .infinity)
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

// MARK: - The chart

/// One planet, live, and what it is said to mean for the person.
struct PlanetStage: View {
    let place: Placement
    let elongation: Double
    /// None until the chart has been read in depth.
    let piece: Anatomy.Piece?
    let strength: Double?

    var body: some View {
        VStack(spacing: 16) {
            Sphere(place.graha, elongation: elongation, stars: false).frame(width: 336, height: 336).padding(-24)
            HStack(spacing: 32) {
                fact(Names.signsEnglish[place.sign], "\(Int(place.degrees))° in")
                if place.house > 0 { fact(HouseName.all[place.house - 1].short, "\(place.house.ordinal) house") }
                if let strength { fact("\(Int((strength * 100).rounded()))", "strength") } else { fact(Names.nakshatras[place.nakshatra], "star") }
            }
            Text(piece?.life ?? "").type(.body).lineSpacing(4).foregroundStyle(.white.opacity(0.96)).multilineTextAlignment(.center).lineLimit(3, reservesSpace: true).minimumScaleFactor(0.85).frame(maxWidth: 440)
        }
        .frame(maxHeight: .infinity)
        .help(piece.map { $0.text.joined(separator: " ") } ?? "")
    }

    private func fact(_ value: String, _ name: String) -> some View {
        VStack(spacing: 0) {
            Text(value).type(.heading, .bold)
            Text(name).type(.note).foregroundStyle(.white.opacity(0.96)).reads()
        }
        .lineLimit(1).accessibilityElement(children: .combine)
    }
}

// MARK: - The report

extension ReportChapter {
    /// The ones worth a picture. The opening and the sources are found on the way.
    static let shelf: [ReportChapter] = [.anatomy, .life, .planets, .houses, .combinations, .strength, .year, .now, .checks, .birthday, .relations, .lalKitab, .numbers]
    var hook: String {
        switch self {
        case .anatomy: return "Eighteen pieces, lifted out"
        case .life: return "Nine periods, start to end"
        case .planets: return "Where each one stood"
        case .houses: return "Every part of a life"
        case .combinations: return "Named patterns you have"
        case .strength: return "Who does the heavy lifting"
        case .year: return "From this birthday to the next"
        case .now: return "What is passing over you"
        case .checks: return "What people worry about"
        case .birthday: return "The sky that morning"
        case .relations: return "Friends, rivals and neutrals"
        case .lalKitab: return "The red book's view"
        default: return "Your digits, days and stones"
        }
    }
    /// The planet that keeps this subject, and so the light it is shown in.
    var light: Graha {
        switch self {
        case .life, .strength, .checks: return .saturn
        case .planets, .houses, .opening: return .mercury
        case .combinations, .numbers, .you: return .jupiter
        case .year, .sources: return .sun
        case .now, .birthday: return .moon
        case .relations: return .venus
        case .lalKitab: return .mars
        case .anatomy, .chart: return .rahu
        }
    }
}

/// One picture for each chapter, made from the reader's own chart.
struct ChapterPicture: View {
    let chapter: ReportChapter
    let analysis: ChartAnalysis
    let now: Date
    let award: Award?
    @Environment(\.chartStyle) private var style

    var body: some View { picture.frame(width: 216, height: 216).scaleEffect(1.32).frame(width: Stage.picture, height: Stage.picture).accessibilityHidden(true) }

    private func chart(_ style: ChartStyle, _ side: CGFloat) -> some View {
        KundliChart(style: style, first: analysis.first, hasLagna: !analysis.countsFromMoon, places: analysis.placements.map { ($0.graha, $0.sign) }).frame(width: side, height: side)
    }

    @ViewBuilder private var picture: some View {
        Group {
            switch chapter {
            case .anatomy:
                // Three plates of one chart, coming apart.
                ZStack { ForEach([2, 1, 0], id: \.self) { i in chart(style, 112).padding(8).background(chapter.light.shade, in: .rect(cornerRadius: 8)).rotationEffect(.degrees(45)).scaleEffect(x: 1.05, y: 0.56).offset(y: CGFloat(i) * 46 - 46).opacity(1 - Double(i) * 0.28) } }
            case .life: LifeRing(periods: analysis.periods, now: now).frame(width: 176, height: 176)
            case .planets: ZStack { SmallSphere(graha: .jupiter, size: 168).offset(x: 46, y: 44); SmallSphere(graha: .venus, size: 64).offset(x: -58, y: -48); SmallSphere(graha: .mars, size: 32).offset(x: 6, y: -74) }
            case .houses: PetalWheel(houses: analysis.houses, picked: .constant(nil)).frame(width: 192, height: 192)
            case .combinations: ZStack { SmallSphere(graha: .moon, size: 120).offset(x: -34, y: 14); SmallSphere(graha: .jupiter, size: 88).offset(x: 52, y: -28) }
            case .strength:
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(analysis.placements.prefix(7)) { one in
                        VStack(spacing: 8) { SmallSphere(graha: one.graha, size: 20).frame(width: 16); Capsule().fill(one.graha.glow).frame(width: 16, height: 40 + CGFloat(one.dignity.lift) * 90) }
                    }
                }
            case .year: SmallSphere(graha: .sun, size: 208)
            case .now: SmallSphere(graha: .saturn, size: 184)
            case .checks: SmallSphere(graha: .mars, size: 208)
            case .birthday: if let award { SmallMedal(award: award, size: 176) } else { SmallSphere(graha: .moon, size: 160) }
            case .relations: HStack(spacing: -8) { SmallSphere(graha: .sun, size: 112); SmallSphere(graha: .saturn, size: 104) }
            case .lalKitab: chart(.north, 176)
            default: Text("\(analysis.chart.details.birthNumber)").type(.poster, .bold, .rounded).foregroundStyle(.white).scaleEffect(1.8)
            }
        }
        .frame(width: 216, height: 216)
        // A chart brings its own colours, so it stands on dark, like everything else that is read.
        .background { if [.life, .houses, .strength, .lalKitab].contains(chapter) { RoundedRectangle.corner(Corner.large).fill(.black.opacity(0.64)) } }
        .allowsHitTesting(false)
    }
}

private extension Dignity {
    var lift: Double { [.exalted: 1, .moolatrikona: 0.86, .own: 0.78, .friend: 0.6, .neutral: 0.45, .enemy: 0.28, .debilitated: 0.12][self]! }
}

// MARK: - What the app can do

struct StopPicture: View {
    let stop: TourStop
    @ObservedObject var store: NaadiStore

    var body: some View {
        let reading = store.reading ?? NotchTour.example, now = store.reading == nil ? NotchTour.morning : store.now
        Group {
            switch stop {
            case .day, .chart, .hours:
                MockMac(open: true, scale: 0.68) {
                    if let reading {
                        if stop == .day { TodayPage(reading: reading, now: now) } else if stop == .chart { ChartPage(reading: reading, now: now, looking: .saturn) } else { TacticalPage(reading: reading, now: now) }
                    }
                }
                .frame(width: 464, height: 272)
            case .planets:
                HStack(spacing: -24) { SmallSphere(graha: .mars, size: 120); SmallSphere(graha: .saturn, size: 200).zIndex(1); SmallSphere(graha: .jupiter, size: 144) }
            case .report: PageFan(analysis: store.analysis ?? reading.map { ChartAnalysis($0.chart) }, now: now, side: 184, spread: true)
            case .extras:
                HStack(spacing: 24) { ForEach(["music.note", "airplayaudio", "battery.75percent"], id: \.self) { Lamp(icon: $0, colour: Ink.accent, isOn: true, size: 96) } }
            case .sunrise: SunriseNote(reading: reading).scaleEffect(1.2)
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}
