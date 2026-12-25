//
//  NaadiNotchView.swift
//  NaadiUI
//
//  What fills the open notch: about 578 x 136 points, four pages.
//

import NaadiKit
import SwiftUI

public enum NaadiPage: String, CaseIterable, Identifiable, Sendable {
    case today, timings, panchang, sky
    public var id: String { rawValue }
    var icon: String {
        switch self {
        case .today: return "sun.horizon.fill"
        case .timings: return "clock"
        case .panchang: return "calendar"
        case .sky: return "moon.stars.fill"
        }
    }
    var label: String { rawValue.capitalized }
}

public struct NaadiNotchView: View {
    @ObservedObject var store: NaadiStore
    @State private var page: NaadiPage
    let openSettings: () -> Void

    public init(store: NaadiStore = .shared, page: NaadiPage = .today, openSettings: @escaping () -> Void) {
        self.store = store
        _page = State(initialValue: page)
        self.openSettings = openSettings
    }

    public var body: some View {
        Group {
            if let reading = store.reading {
                HStack(spacing: 12) {
                    Group {
                        switch page {
                        case .today: TodayPage(reading: reading, now: store.now)
                        case .timings: TimingsPage(panchang: reading.panchang, now: store.now)
                        case .panchang: PanchangPage(panchang: reading.panchang, now: store.now)
                        case .sky: SkyPage(reading: reading)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .transition(.opacity)
                    pagePicker
                }
            } else {
                setup
            }
        }
        .foregroundStyle(Ink.ivory)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var pagePicker: some View {
        VStack(spacing: 4) {
            ForEach(NaadiPage.allCases) { item in
                Button {
                    withAnimation(.smooth(duration: 0.2)) { page = item }
                } label: {
                    Image(systemName: item.icon)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(page == item ? .black : Ink.muted)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(page == item ? Ink.gold : .clear))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help(item.label)
                .accessibilityLabel(item.label)
                .accessibilityAddTraits(page == item ? .isSelected : [])
            }
        }
        .frame(maxHeight: .infinity)
    }

    private var setup: some View {
        HStack(spacing: 20) {
            MoonDisc(elongation: 60).frame(width: 74, height: 74)
            VStack(alignment: .leading, spacing: 6) {
                Text(store.errorText == nil ? "Your day, from the panchang" : "Couldn't cast today")
                    .font(.system(size: 18, weight: .semibold, design: .serif))
                Text(store.errorText ?? "Add your birth date, time and place once. A new reading arrives at every sunrise, worked out on this Mac.")
                    .font(.system(size: 12)).foregroundStyle(Ink.muted).fixedSize(horizontal: false, vertical: true)
                Button(action: openSettings) {
                    Text(store.birth == nil ? "Add birth details" : "Open Naadi settings")
                        .font(.system(size: 12, weight: .semibold)).foregroundStyle(.black)
                        .padding(.horizontal, 14).padding(.vertical, 6)
                        .background(Capsule().fill(Ink.gold))
                }
                .buttonStyle(.plain)
                .padding(.top, 2)
            }
            .frame(maxWidth: 340, alignment: .leading)
        }
    }
}

// MARK: - Today

struct TodayPage: View {
    let reading: DayReading
    let now: Date

    /// Windows already over drop away, the rest keep their order.
    private var cautions: [Caution] {
        Array(reading.cautions.filter { $0.window.map { $0.end > now } ?? true }.prefix(3))
    }

    var body: some View {
        let clock = Clock(reading.panchang)
        HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 5) {
                DayDial(panchang: reading.panchang, now: now).frame(width: 104, height: 104)
                Text(reading.strength.label)
                    .font(.system(size: 11, weight: .semibold)).foregroundStyle(Ink.gold)
                    .help(reading.reasons.joined(separator: "\n"))
            }
            VStack(alignment: .leading, spacing: 5) {
                Text(reading.headline)
                    .font(.system(size: 18, weight: .semibold, design: .serif)).lineLimit(1).minimumScaleFactor(0.8)
                Text(reading.meaning)
                    .font(.system(size: 11)).foregroundStyle(Ink.ivory.opacity(0.82))
                    .lineLimit(4).fixedSize(horizontal: false, vertical: true)
                Text("Good for \(reading.goodFor.prefix(2).map { $0.prefix(1).lowercased() + $0.dropFirst() }.joined(separator: ", "))")
                    .font(.system(size: 11)).foregroundStyle(Ink.gold).lineLimit(1).minimumScaleFactor(0.85)
                    .help(reading.goodFor.joined(separator: "\n"))
                Spacer(minLength: 0)
                HStack(spacing: 10) {
                    ForEach(reading.colours, id: \.self) { colour in
                        HStack(spacing: 5) {
                            Circle().fill(Color(colour)).frame(width: 12, height: 12)
                            Text(colour.name).font(.system(size: 11, weight: .medium))
                        }
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text("Numbers").font(.system(size: 11)).foregroundStyle(Ink.muted)
                        Text(reading.numbers.map(String.init).joined(separator: "  "))
                            .font(.system(size: 13, weight: .semibold, design: .serif))
                    }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Numbers \(reading.numbers.map(String.init).joined(separator: ", "))")
                }
                .lineLimit(1)
                .help(reading.avoidColour.map { "Skip \($0.name.lowercased()) today" } ?? "")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            VStack(alignment: .leading, spacing: 7) {
                ForEach(cautions, id: \.self) { caution in
                    let live = caution.window?.contains(now) ?? false
                    VStack(alignment: .leading, spacing: 1) {
                        Text(caution.title).font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(live ? Ink.vermilion : Ink.ivory)
                        Text(caution.window.map { live ? "Now, until \(clock.time($0.end))" : allDay($0) ? "All day" : clock.range($0) } ?? caution.detail)
                            .font(.system(size: 10)).foregroundStyle(live ? Ink.vermilion : Ink.muted)
                            .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    }
                    .help("\(caution.detail)\n\(caution.why)")
                }
            }
            .frame(width: 164, alignment: .topLeading)
            .padding(.leading, 12)
            .overlay(alignment: .leading) { Rectangle().fill(Ink.vermilion.opacity(0.7)).frame(width: 1) }
        }
        .padding(.top, 4)
    }

    private func allDay(_ window: TimeWindow) -> Bool {
        window.end.timeIntervalSince(window.start) > 23 * 3600
    }
}

// MARK: - Timings

struct TimingsPage: View {
    let panchang: Panchang
    let now: Date

    var body: some View {
        let clock = Clock(panchang)
        let active = panchang.active(at: now)
        let upcoming = panchang.muhurtas.filter { $0.window.start > now }.prefix(4)
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if let current = active.first(where: { !$0.kind.isGood }) ?? active.first {
                    Text(current.kind.name).font(.system(size: 16, weight: .semibold, design: .serif))
                        .foregroundStyle(current.kind.isGood ? Ink.gold : Ink.vermilion)
                    Text("until \(clock.time(current.window.end)). \(current.kind.advice)")
                        .font(.system(size: 11)).foregroundStyle(Ink.ivory.opacity(0.82))
                } else {
                    Text("Clear right now").font(.system(size: 16, weight: .semibold, design: .serif))
                }
                Spacer(minLength: 4)
                if let choghadiya = panchang.choghadiya(at: now), let hora = panchang.hora(at: now) {
                    Text("\(choghadiya.name) choghadiya · \(hora.lord.name) hora")
                        .font(.system(size: 11)).foregroundStyle(choghadiya.quality == .bad ? Ink.vermilion : choghadiya.quality == .good ? Ink.gold : Ink.muted)
                        .help("Choghadiya until \(clock.time(choghadiya.window.end)), hora until \(clock.time(hora.window.end))")
                }
            }
            .lineLimit(1)
            timeline(clock)
            HStack(alignment: .top, spacing: 14) {
                ForEach(Array(upcoming)) { muhurta in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(muhurta.kind.name).font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(muhurta.kind.isGood ? Ink.gold : Ink.vermilion)
                        Text(clock.range(muhurta.window)).font(.system(size: 10)).foregroundStyle(Ink.muted)
                    }
                    .lineLimit(1).minimumScaleFactor(0.85)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .help(muhurta.kind.advice)
                }
            }
        }
        .padding(.top, 4)
    }

    private func timeline(_ clock: Clock) -> some View {
        let length = panchang.nextSunrise.timeIntervalSince(panchang.sunrise)
        return VStack(spacing: 3) {
            GeometryReader { geo in
                let x = { (date: Date) in geo.size.width * CGFloat(min(max(date.timeIntervalSince(panchang.sunrise) / length, 0), 1)) }
                ZStack(alignment: .topLeading) {
                    // The sixteen choghadiyas sit underneath as a quiet strip.
                    ForEach(panchang.choghadiyas, id: \.self) { part in
                        Rectangle()
                            .fill(part.quality == .good ? Ink.gold.opacity(0.35) : part.quality == .bad ? Ink.vermilion.opacity(0.22) : .white.opacity(0.14))
                            .frame(width: max(0, x(part.window.end) - x(part.window.start) - 1), height: 6)
                            .offset(x: x(part.window.start), y: 28)
                            .help("\(part.name), \(clock.range(part.window))")
                    }
                    ForEach(panchang.muhurtas) { muhurta in
                        RoundedRectangle(cornerRadius: 2)
                            .fill(muhurta.kind.isGood ? Ink.gold : Ink.vermilion)
                            .frame(width: max(2, x(muhurta.window.end) - x(muhurta.window.start)), height: 11)
                            .offset(x: x(muhurta.window.start), y: muhurta.kind.isGood ? 0 : 14)
                            .help("\(muhurta.kind.name), \(clock.range(muhurta.window))\n\(muhurta.kind.advice)")
                    }
                    Rectangle().fill(Ink.ivory).frame(width: 1.5, height: 36).offset(x: x(now), y: -1)
                }
            }
            .frame(height: 35)
            GeometryReader { geo in
                let sunset = geo.size.width * CGFloat(panchang.sunset.timeIntervalSince(panchang.sunrise) / length)
                ZStack(alignment: .topLeading) {
                    Text("Sunrise \(clock.time(panchang.sunrise))")
                    Text("Sunset \(clock.time(panchang.sunset))").offset(x: sunset)
                }
                .font(.system(size: 10)).foregroundStyle(Ink.muted)
            }
            .frame(height: 13)
        }
    }
}

// MARK: - Panchang

struct PanchangPage: View {
    let panchang: Panchang
    let now: Date

    var body: some View {
        let clock = Clock(panchang)
        let tithi = Panchang.current(panchang.tithis, at: now)
        let nakshatra = Panchang.current(panchang.nakshatras, at: now)
        let yoga = Panchang.current(panchang.yogas, at: now)
        let karana = Panchang.current(panchang.karanas, at: now)
        let moon = Panchang.current(panchang.moonSigns, at: now)
        let lunar = panchang.lunar
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(panchang.observances.first ?? "\(Names.paksha(tithi.index)) \(Names.tithi(tithi.index))")
                    .font(.system(size: 16, weight: .semibold, design: .serif))
                    .foregroundStyle(panchang.observances.isEmpty ? Ink.ivory : Ink.gold)
                    .help(panchang.observances.joined(separator: "\n"))
                Text("\(Names.weekdays[panchang.weekday]), \(lunar.purnimantaName) \(Names.paksha(lunar.tithi)) · \(panchang.place.name)")
                    .font(.system(size: 11)).foregroundStyle(Ink.muted)
            }
            .lineLimit(1)
            Grid(alignment: .topLeading, horizontalSpacing: 14, verticalSpacing: 8) {
                GridRow {
                    cell("Tithi", "\(Names.paksha(tithi.index)) \(Names.tithi(tithi.index))", "until \(clock.time(tithi.end))")
                    cell("Nakshatra", Names.nakshatras[nakshatra.index], "until \(clock.time(nakshatra.end))")
                    cell("Yoga", Names.yogas[yoga.index], "until \(clock.time(yoga.end))")
                    cell("Karana", Names.karana(karana.index), "until \(clock.time(karana.end))")
                }
                GridRow {
                    cell("Sun", Names.signs[panchang.sunSign], "\(clock.time(panchang.sunrise)) – \(clock.time(panchang.sunset))")
                    cell("Moon", Names.signs[moon.index], panchang.moonrise.map { "rises \(clock.time($0))" } ?? "no moonrise")
                    cell("Month", lunar.amantaName, "amanta · \(lunar.ritu)")
                    cell("Vikram \(String(lunar.vikram))", lunar.samvatsara, panchang.ayana)
                }
            }
        }
        .padding(.top, 4)
    }

    private func cell(_ label: String, _ value: String, _ note: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label).font(.system(size: 10)).foregroundStyle(Ink.muted)
            Text(value).font(.system(size: 12, weight: .semibold))
            Text(note).font(.system(size: 10)).foregroundStyle(Ink.ivory.opacity(0.75))
        }
        .lineLimit(1).minimumScaleFactor(0.8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Sky

struct SkyPage: View {
    let reading: DayReading

    var body: some View {
        let chart = reading.chart
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(chart.isMoonCertain ? "\(Names.nakshatras[chart.nakshatra]), pada \(chart.pada)" : "Birth star unsure")
                    .font(.system(size: 16, weight: .semibold, design: .serif))
                Text(birthLine(chart)).font(.system(size: 11)).foregroundStyle(Ink.muted)
                    .help(chart.isMoonCertain ? "" : "The Moon changed star or sign on your birth date, so the birth time matters. Add it in Settings.")
            }
            .lineLimit(1)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .leading), count: 3), alignment: .leading, spacing: 5) {
                ForEach(reading.transits, id: \.self) { transit in
                    HStack(spacing: 6) {
                        Circle().fill(transit.isFavourable ? Ink.gold : .clear)
                            .overlay(Circle().stroke(transit.isFavourable ? Ink.gold : Ink.muted, lineWidth: 1)).frame(width: 7, height: 7)
                        Text(transit.graha.name).font(.system(size: 11, weight: .semibold))
                        Text("\(Names.signs[transit.sign])\(transit.isRetrograde ? " R" : ""), house \(transit.house)")
                            .font(.system(size: 11)).foregroundStyle(Ink.muted)
                    }
                    .lineLimit(1).minimumScaleFactor(0.8)
                    .help("\(transit.graha.english) at \(Int(transit.degrees))° \(Names.signsEnglish[transit.sign])\(transit.isRetrograde ? ", retrograde" : ""), house \(transit.house) from your Moon. \(transit.isFavourable ? "Favourable" : "Not favourable") by gochar.")
                }
            }
            Text("Gold is working for you now. Houses count from your birth Moon.")
                .font(.system(size: 10)).foregroundStyle(Ink.muted)
            Spacer(minLength: 0)
            Text(footer).font(.system(size: 11)).foregroundStyle(Ink.ivory.opacity(0.82)).lineLimit(1).minimumScaleFactor(0.85)
        }
        .padding(.top, 4)
    }

    private func birthLine(_ chart: BirthChart) -> String {
        guard chart.isMoonCertain else {
            return "Could be " + chart.possibleNakshatras.map { Names.nakshatras[$0] }.joined(separator: " or ") + ". Add your birth time."
        }
        return "\(Names.signs[chart.moonSign]) Moon" + (chart.lagnaSign.map { ", \(Names.signs[$0]) rising" } ?? "")
    }

    private var footer: String {
        let names = zip(reading.dashas, ["dasha", "antar", "pratyantar"]).map { "\($0.lord.name) \($1)" }.joined(separator: " · ")
        let until = reading.dashas.dropFirst().first.map { " until \($0.window.end.formatted(.dateTime.month(.abbreviated).year()))" } ?? ""
        let parts = reading.dashas.count == 3
            ? "\(reading.dashas[0].lord.name) dasha · \(reading.dashas[1].lord.name) antar\(until)" : names
        return [parts, reading.sadeSati].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

// MARK: - Closed notch

/// Two small marks either side of the camera: tonight's Moon, and the day's
/// number on its colour. In Rahu Kaal the number becomes a draining red ring.
public struct NaadiClosedView: View {
    @ObservedObject var store: NaadiStore
    let notchWidth: CGFloat
    let height: CGFloat

    public init(store: NaadiStore = .shared, notchWidth: CGFloat, height: CGFloat) {
        self.store = store
        self.notchWidth = notchWidth
        self.height = height
    }

    public var body: some View {
        let side = max(0, height - 12)
        if let reading = store.reading {
            HStack {
                MoonDisc(elongation: reading.panchang.elongation(at: store.now))
                    .padding(2).frame(width: side, height: side)
                Rectangle().fill(.black).frame(width: notchWidth - 20)
                mark(reading).padding(1).frame(width: side, height: side)
            }
            .frame(height: height, alignment: .center)
        }
    }

    @ViewBuilder
    private func mark(_ reading: DayReading) -> some View {
        if let rahu = reading.panchang.muhurtas.first(where: { $0.kind == .rahu })?.window, rahu.contains(store.now) {
            let left = rahu.end.timeIntervalSince(store.now) / rahu.end.timeIntervalSince(rahu.start)
            ZStack {
                Circle().stroke(Ink.vermilion.opacity(0.3), lineWidth: 2.5)
                Circle().trim(from: 0, to: left).stroke(Ink.vermilion, style: StrokeStyle(lineWidth: 2.5, lineCap: .round)).rotationEffect(.degrees(-90))
            }
            .padding(1)
            .accessibilityLabel("Rahu Kaal is on")
        } else {
            ZStack {
                Circle().fill(Color(reading.colours[0]))
                Text("\(reading.numbers[0])").font(.system(size: 11, weight: .bold, design: .rounded)).foregroundStyle(.black)
            }
            .accessibilityLabel("Today's colour \(reading.colours[0].name), number \(reading.numbers[0])")
        }
    }
}
