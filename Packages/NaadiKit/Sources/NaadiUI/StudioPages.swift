//
//  StudioPages.swift
//  NaadiUI
//
//  Home, where today and the report live, and Discover, where the app shows
//  what else it can do.
//

import NaadiKit
import SwiftUI

/// Something offered beyond what the app already does. The app hands these in;
/// with none, nothing is advertised. It sits on Discover and nowhere else.
public struct Offer: Identifiable {
    public let id: String
    public let icon: String
    public let title: String
    public let line: String
    /// What you get, each with a symbol.
    public let points: [(icon: String, text: String)]
    /// Said in full before anything is pressed: "₹499 once".
    public let price: String
    public let button: String
    public let act: () -> Void

    public init(_ id: String, icon: String, title: String, line: String, points: [(icon: String, text: String)], price: String, button: String, act: @escaping () -> Void) {
        (self.id, self.icon, self.title, self.line, self.points, self.price, self.button, self.act) = (id, icon, title, line, points, price, button, act)
    }
}

// MARK: - Home

struct HomePage: View {
    @ObservedObject var store: NaadiStore
    let openReport: () -> Void
    @Environment(\.tradition) private var words

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let reading = store.reading {
                hero(reading).settles(0)
                HStack(spacing: 16) {
                    NowPane(reading: reading, now: store.now)
                    WeekPane(store: store, today: reading)
                }
                .fixedSize(horizontal: false, vertical: true).settles(1)
                report(reading).settles(2)
                HStack(spacing: 16) {
                    if let period = reading.dashas.first { PeriodPane(period: period, now: store.now, open: openReport) }
                    Door(room: .tour(.day)) { TourPane() }.buttonStyle(Press())
                }
                .fixedSize(horizontal: false, vertical: true).settles(3)
            } else {
                welcome.settles(0)
                HStack(spacing: 16) {
                    Door(room: .tour(.day)) { TourPane() }.buttonStyle(Press())
                    Door(room: .science) { SciencePane() }.buttonStyle(Press())
                }
                .fixedSize(horizontal: false, vertical: true).settles(1)
            }
        }
    }

    /// The day in one sentence, beside the real Moon.
    private func hero(_ reading: DayReading) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(words.dateLine(reading.panchang, at: store.now)).font(.system(size: 16, weight: .medium)).foregroundStyle(Ink.soft)
            Text(reading.headline).font(.system(size: 56, weight: .bold)).tracking(-1.4).lineLimit(3).minimumScaleFactor(0.7).fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8).accessibilityAddTraits(.isHeader)
            HStack(spacing: 18) {
                RingGauge(value: Double(reading.score) / 100, colour: reading.zone, size: 72, line: 7) {
                    Text("\(reading.score)").font(.system(size: 24, weight: .bold)).monospacedDigit()
                }
                .help(reading.reasons.joined(separator: "\n"))
                VStack(alignment: .leading, spacing: 7) {
                    Text(reading.strength.label).font(.system(size: 19, weight: .semibold)).foregroundStyle(reading.zone)
                    DayMarks(reading: reading)
                }
            }
            .accessibilityElement(children: .combine).padding(.top, 24)
        }
        .foregroundStyle(Ink.words).frame(maxWidth: 480, alignment: .leading).padding(.top, 34).padding(.bottom, 40)
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Your sky starts with a birthday.").font(.system(size: 56, weight: .bold)).tracking(-1.4).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            Text("Add yours, and a new reading waits in the notch every morning.").font(.system(size: 18)).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true).padding(.top, 14)
            Door(room: .birth) { Text("Add your birthday") }.buttonStyle(BigButton()).padding(.top, 28)
            if let error = store.errorText { Label(error, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Ink.mild).padding(.top, 16) }
        }
        .foregroundStyle(Ink.words).frame(maxWidth: 480, alignment: .leading).padding(.vertical, 48)
    }

    /// The one thing this page is for.
    private func report(_ reading: DayReading) -> some View {
        ReportPane(analysis: store.analysis, now: store.now, open: openReport)
    }
}

/// The day's colours and numbers in one small line.
private struct DayMarks: View {
    let reading: DayReading
    var body: some View {
        HStack(spacing: 14) {
            ForEach(reading.colours.prefix(2), id: \.self) { colour in
                HStack(spacing: 6) { Circle().fill(Color(colour)).frame(width: 12, height: 12).bloom(Color(colour), 6, 0.7); Text(colour.name) }
            }
            HStack(spacing: 6) { Image(systemName: "number").foregroundStyle(Ink.soft); Text(reading.numbers.prefix(3).map(String.init).joined(separator: ", ")).monospacedDigit() }
        }
        .font(.system(size: 14, weight: .medium)).lineLimit(1)
    }
}

/// Go or wait, and for how long.
private struct NowPane: View {
    let reading: DayReading
    let now: Date

    var body: some View {
        let moment = Moment(reading, at: now), clock = Clock(reading.panchang)
        VStack(alignment: .leading, spacing: 0) {
            Text("Right now").font(.system(size: 14, weight: .medium)).foregroundStyle(Ink.soft)
            Text(moment.word).font(.system(size: 44, weight: .bold)).tracking(-0.9).foregroundStyle(moment.colour).padding(.top, 2)
            Text("until \(clock.time(moment.until))").font(.system(size: 17, weight: .semibold)).monospacedDigit()
            Spacer(minLength: 18)
            GeometryReader { geo in
                Capsule().fill(.white.opacity(0.13)).overlay(alignment: .leading) {
                    Capsule().fill(moment.colour).frame(width: max(6, geo.size.width * min(max(moment.left, 0), 1))).bloom(moment.colour, 6, 0.6)
                }
            }
            .frame(height: 6)
            Text(moment.advice).font(.system(size: 14)).foregroundStyle(Ink.soft).lineLimit(2, reservesSpace: true).padding(.top, 14)
        }
        .foregroundStyle(Ink.words).pane().frame(width: 268).accessibilityElement(children: .combine)
    }
}

/// Seven days, worked out from the sky ahead. Press one and the line beneath changes.
private struct WeekPane: View {
    @ObservedObject var store: NaadiStore
    let today: DayReading
    @State private var days: [DayReading] = []
    @State private var picked = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var all: [DayReading] { days.first?.panchang.window == today.panchang.window ? days : [today] }

    var body: some View {
        let all = all, one = all[min(picked, all.count - 1)]
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Your next seven days").font(.system(size: 14, weight: .medium)).foregroundStyle(Ink.soft)
                Spacer()
                Text(picked == 0 ? "Today" : name(one, .wide)).font(.system(size: 14, weight: .semibold))
            }
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(0..<7, id: \.self) { i in bar(i, all) }
            }
            .frame(height: 142).padding(.top, 10)
            VStack(alignment: .leading, spacing: 5) {
                Text(one.headline).font(.system(size: 17, weight: .semibold)).lineLimit(1)
                DayMarks(reading: one)
            }
            .id(picked).transition(.opacity).padding(.top, 14)
        }
        .foregroundStyle(Ink.words).pane()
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
            withAnimation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 1)) { days = found }
        }
    }

    private func bar(_ i: Int, _ all: [DayReading]) -> some View {
        let day = i < all.count ? all[i] : nil, on = i == picked
        return Button { withAnimation(Glide.quick) { picked = i } } label: {
            VStack(spacing: 6) {
                Spacer(minLength: 0)
                Text(day.map { "\($0.score)" } ?? " ").font(.system(size: 12, weight: .semibold)).monospacedDigit().foregroundStyle(on ? Ink.words : Ink.soft)
                // The pale track is a hundred, so a day can be read by itself.
                Capsule().fill(.white.opacity(on ? 0.14 : 0.07)).overlay(alignment: .bottom) {
                    if let day { Capsule().fill(day.zone.opacity(on ? 1 : 0.62)).frame(height: max(22, 92 * CGFloat(day.score) / 100)).bloom(day.zone, 8, on ? 0.6 : 0) }
                }
                .frame(width: 22, height: 92)
                Text(day.map { name($0, .narrow) } ?? " ").font(.system(size: 12, weight: on ? .bold : .medium)).foregroundStyle(on ? Ink.words : Ink.soft)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
        }
        .buttonStyle(Press()).disabled(day == nil)
        .accessibilityLabel(day.map { "\(name($0, .wide)), \($0.score) out of 100, \($0.strength.label)" } ?? "").accessibilityAddTraits(on ? .isSelected : [])
    }

    private func name(_ day: DayReading, _ width: Date.FormatStyle.Symbol.Weekday) -> String {
        var style = Date.FormatStyle.dateTime.weekday(width)
        style.timeZone = day.panchang.place.timeZone
        return day.panchang.sunrise.formatted(style)
    }
}

/// The report, as a thing you could pick up.
private struct ReportPane: View {
    let analysis: ChartAnalysis?
    let now: Date
    let open: () -> Void
    @State private var over = false

    var body: some View {
        Button(action: open) {
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Your whole chart, read in full.").font(.system(size: 32, weight: .bold)).tracking(-0.6).fixedSize(horizontal: false, vertical: true)
                    Text("\(ReportChapter.allCases.count) chapters, from the day you were born to the years ahead. Every line says where it comes from.")
                        .font(.system(size: 15)).lineSpacing(2).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true).padding(.top, 10)
                    Spacer(minLength: 24)
                    Text("Open the report").font(.system(size: 14, weight: .semibold)).foregroundStyle(.black).padding(.horizontal, 18).frame(height: 36).background(.white, in: .capsule)
                }
                .multilineTextAlignment(.leading).foregroundStyle(Ink.words).frame(width: 290, alignment: .leading)
                PageFan(analysis: analysis, now: now, side: 176, spread: over).frame(maxWidth: .infinity)
            }
            .frame(minHeight: 232).pane(30, radius: 30, presses: true)
        }
        .buttonStyle(Press()).onHover { over = $0 }.accessibilityLabel("Open your in-depth report")
    }
}

/// The long stretch of life the chart says you are in, and how far through it.
private struct PeriodPane: View {
    let period: Dasha
    let now: Date
    let open: () -> Void

    var body: some View {
        let whole = period.window.end.timeIntervalSince(period.window.start), part = min(max(now.timeIntervalSince(period.window.start) / whole, 0), 1)
        Button(action: open) {
            HStack(spacing: 20) {
                RingGauge(value: part, colour: period.lord.tint, size: 112, line: 6) { SmallSphere(graha: period.lord, size: 70) }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Where you are in life").font(.system(size: 14, weight: .medium)).foregroundStyle(Ink.soft)
                    Text("\(period.lord.english) years").font(.system(size: 24, weight: .bold)).tracking(-0.4).lineLimit(1).minimumScaleFactor(0.8)
                    Text("\(year(period.window.start)) to \(year(period.window.end))").font(.system(size: 15, weight: .medium)).foregroundStyle(Ink.soft).monospacedDigit()
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(Ink.words).pane(presses: true)
        }
        .buttonStyle(Press()).accessibilityHint("Opens the report")
    }
    private func year(_ date: Date) -> String { date.formatted(.dateTime.year()) }
}

struct TourPane: View {
    var body: some View {
        HStack(spacing: 16) {
            PaneTitle(title: "See what it can do", line: "\(TourStop.allCases.count) quick stops. You set the pace.")
            Spacer(minLength: 0)
            Image(systemName: "play.fill").font(.system(size: 20)).foregroundStyle(.black).frame(width: 56, height: 56).background(.white, in: Circle())
        }
        .frame(maxHeight: .infinity).pane(presses: true)
    }
}

private struct SciencePane: View {
    var body: some View {
        HStack(spacing: 16) {
            PaneTitle(title: "Why this exists", line: "Old sky, new astronomy, and what science has and hasn't found.")
            Spacer(minLength: 0)
            Image(systemName: "book.pages.fill").font(.system(size: 26)).foregroundStyle(Ink.soft).frame(width: 56, height: 56)
        }
        .frame(maxHeight: .infinity).pane(presses: true)
    }
}

// MARK: - Discover

struct DiscoverPage: View {
    @ObservedObject var store: NaadiStore
    let offers: [Offer]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            PageTitle(title: "Discover", line: "Everything it does, shown rather than told.").settles(0)
            Door(room: .tour(.day)) { feature }.buttonStyle(Press()).settles(1)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 3), spacing: 16) {
                ForEach(TourStop.allCases.dropFirst()) { stop in Door(room: .tour(stop)) { StopPane(stop: stop, store: store) }.buttonStyle(Press()) }
            }
            .settles(2)
            HStack(spacing: 16) {
                Door(room: .science) { SciencePane() }.buttonStyle(Press())
                Door(room: .stars) { accuracy }.buttonStyle(Press())
            }
            .fixedSize(horizontal: false, vertical: true).settles(3)
            if offers.isEmpty {
                Text("All of this is free, and the code is open. New things show up here first.").font(.system(size: 14)).foregroundStyle(Ink.soft).frame(maxWidth: .infinity).padding(.top, 14)
            } else {
                PaneTitle(title: "Go further", line: "Nothing above ever needs these.").padding(.top, 22)
                ForEach(offers) { offer in Door(room: .offer(offer.id)) { OfferPane(offer: offer) }.buttonStyle(Press()) }
            }
        }
    }

    private var feature: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Your day lives in the notch.").font(.system(size: 32, weight: .bold)).tracking(-0.6).fixedSize(horizontal: false, vertical: true)
                Text("Point at it and it opens.").font(.system(size: 16)).foregroundStyle(Ink.soft).padding(.top, 8)
                Spacer(minLength: 24)
                Label("Take the tour", systemImage: "play.fill").font(.system(size: 14, weight: .semibold)).foregroundStyle(.black).padding(.horizontal, 18).frame(height: 36).background(.white, in: .capsule)
            }
            .foregroundStyle(Ink.words).multilineTextAlignment(.leading).frame(width: 236, alignment: .leading).padding(30)
            MockMac(open: true, scale: 0.86) {
                if let reading = NotchTour.example { TodayPage(reading: reading, now: NotchTour.morning) }
            }
            .frame(width: 600).padding(.top, 36).frame(maxWidth: .infinity, alignment: .leading).accessibilityHidden(true)
        }
        .frame(height: 280).clipped().pane(0, radius: 30, presses: true)
        .clipShape(.rect(cornerRadius: 30, style: .continuous))
    }

    private var accuracy: some View {
        HStack(alignment: .firstTextBaseline, spacing: 26) {
            VStack(alignment: .leading, spacing: 4) {
                Text("7 seconds").font(.system(size: 28, weight: .bold)).tracking(-0.5)
                Text("largest gap from NASA JPL").font(.system(size: 13)).foregroundStyle(Ink.soft)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("21 of 21").font(.system(size: 28, weight: .bold)).tracking(-0.5)
                Text("almanac days matched").font(.system(size: 13)).foregroundStyle(Ink.soft)
            }
            Spacer(minLength: 0)
        }
        .monospacedDigit().lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(Ink.words).pane(presses: true).accessibilityElement(children: .combine)
    }
}

/// One thing the app does: a picture of it, its name, a line.
private struct StopPane: View {
    let stop: TourStop
    @ObservedObject var store: NaadiStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            picture.frame(maxWidth: .infinity).frame(height: 132).allowsHitTesting(false).accessibilityHidden(true)
            PaneTitle(title: stop.title).padding(.top, 14)
            Text(stop.line).font(.system(size: 13)).foregroundStyle(Ink.soft).multilineTextAlignment(.leading).lineLimit(2, reservesSpace: true).padding(.top, 4)
        }
        .pane(20, radius: 26, presses: true)
    }

    @ViewBuilder private var picture: some View {
        let reading = store.reading ?? NotchTour.example
        switch stop {
        case .day, .chart:
            if let chart = reading?.chart {
                KundliChart(style: store.chartStyle, first: chart.lagnaSign ?? chart.moonSign, hasLagna: chart.lagnaSign != nil, places: Graha.allCases.map { ($0, Int(chart.longitudes[$0]! / 30)) }).frame(width: 130, height: 130)
            }
        case .hours:
            if let reading {
                let moment = Moment(reading, at: store.reading == nil ? NotchTour.morning : store.now)
                RingGauge(value: moment.left, colour: moment.colour, size: 122, line: 10) { Text(moment.word).font(.system(size: 26, weight: .bold)).foregroundStyle(Ink.words) }
            }
        case .planets:
            HStack(spacing: -10) { SmallSphere(graha: .mars, size: 56); SmallSphere(graha: .saturn, size: 84).zIndex(1); SmallSphere(graha: .jupiter, size: 64) }
        case .report:
            PageFan(analysis: store.analysis ?? reading.map { ChartAnalysis($0.chart) }, now: store.now, side: 100)
        case .extras:
            HStack(spacing: 10) { Lamp(icon: "music.note", colour: Color(nsColor: .systemPink), isOn: true, size: 50); Lamp(icon: "airplayaudio", colour: Ink.accent, isOn: true, size: 50); Lamp(icon: "battery.75percent", colour: Ink.good, isOn: true, size: 50) }
        case .sunrise:
            SunriseNote(reading: reading)
        }
    }
}

// MARK: - Offers

private struct OfferPane: View {
    let offer: Offer
    var body: some View {
        HStack(spacing: 20) {
            Lamp(icon: offer.icon, colour: Ink.accent, isOn: true, size: 56)
            PaneTitle(title: offer.title, line: offer.line)
            Spacer(minLength: 0)
            Text("Take a look").font(.system(size: 14, weight: .semibold)).foregroundStyle(Ink.words).padding(.horizontal, 18).frame(height: 34).background(.white.opacity(0.13), in: .capsule)
        }
        .pane(24, presses: true)
    }
}

/// What it is, what you get and what it costs, before any button.
struct OfferRoom: View {
    let offer: Offer
    let done: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Lamp(icon: offer.icon, colour: Ink.accent, isOn: true, size: 68)
            Text(offer.title).font(.system(size: 36, weight: .bold)).tracking(-0.8).padding(.top, 22).accessibilityAddTraits(.isHeader)
            Text(offer.line).font(.system(size: 17)).foregroundStyle(Ink.soft).padding(.top, 8)
            VStack(alignment: .leading, spacing: 16) {
                ForEach(offer.points, id: \.text) { point in
                    HStack(spacing: 14) { Image(systemName: point.icon).font(.system(size: 18, weight: .medium)).foregroundStyle(Ink.accent).frame(width: 28); Text(point.text).font(.system(size: 16)) }
                }
            }
            .padding(.top, 28)
            Spacer(minLength: 24)
            HStack(spacing: 12) {
                Text(offer.price).font(.system(size: 17, weight: .semibold)).monospacedDigit()
                Spacer()
                Button("Not now", action: done).buttonStyle(Quiet())
                Button(offer.button, action: offer.act).buttonStyle(Quiet(main: true))
            }
        }
        .foregroundStyle(Ink.words).padding(40)
    }
}
