//
//  NaadiOnboarding.swift
//  NaadiUI
//
//  The first hello, over the whole screen: a greeting, what the app does, three
//  questions, one a screen, then your star. The picture beside each question is
//  its answer: the Moon on your birth night, the Sun or Moon at your birth hour,
//  the place on the map. The notch stays shut until this is over.
//

import NaadiKit
import SwiftUI

public struct NaadiOnboarding: View {
    public enum Step: Int, CaseIterable, Sendable { case hello, tour, date, time, place, star }

    @ObservedObject var store: NaadiStore
    let onDone: () -> Void
    let onClose: () -> Void

    @State private var step: Step
    @State private var day = ""
    @State private var month: Int?
    @State private var year = ""
    @State private var clock = ""
    @State private var minute = ""
    @State private var isPM = false
    @State private var timeKnown = true
    @FocusState private var focus: Field?
    @State private var noteRefused = false
    /// Where the pointer is, -1 to 1 each way.
    @State private var gaze = CGPoint.zero
    @State private var place: Place?
    @State private var pinMessage: String?
    @State private var camera = PlaceMap.globe
    /// The greeting has been said and the name can come.
    @State private var greeted = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.naadiStill) private var still

    private enum Field { case day, year, hour, minute }

    public init(store: NaadiStore = .shared, step: Step = .hello, onClose: @escaping () -> Void = {}, onDone: @escaping () -> Void) {
        self.store = store
        _step = State(initialValue: step)
        (self.onDone, self.onClose) = (onDone, onClose)
        // Coming back: start from what is already known.
        guard let birth = store.birth else { return }
        _day = State(initialValue: String(birth.day))
        _month = State(initialValue: birth.month)
        _year = State(initialValue: String(birth.year))
        _timeKnown = State(initialValue: birth.timeKnown)
        _place = State(initialValue: birth.place)
        guard birth.timeKnown else { return }
        _clock = State(initialValue: String(Self.is12 ? (birth.hour + 11) % 12 + 1 : birth.hour))
        _minute = State(initialValue: String(format: "%02d", birth.minute))
        _isPM = State(initialValue: birth.hour >= 12)
    }

    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en")      // without one, months are named "M08"
        return calendar
    }()
    private static let is12 = (DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current) ?? "").contains("a")

    /// The birthday, once the three parts make a real past date.
    private var birthday: Date? {
        guard let d = Int(day), let month, let y = Int(year), year.count == 4,
              let date = Self.calendar.date(from: DateComponents(year: y, month: month, day: d, hour: hour ?? 12)),
              Self.calendar.component(.day, from: date) == d, date >= BirthForm.earliest, date <= Date() else { return nil }
        return date
    }
    private var hour: Int? {
        guard timeKnown, let h = Int(clock), let m = Int(minute), minute.count == 2, m < 60 else { return nil }
        if Self.is12 { return (1...12).contains(h) ? h % 12 + (isPM ? 12 : 0) : nil }
        return (0...23).contains(h) ? h : nil
    }
    private var elongation: Double { birthday.map(MoonPhase.angle(at:)) ?? 70 }
    private var ready: Bool {
        switch step {
        case .hello, .tour, .star: true
        case .date: birthday != nil
        case .time: !timeKnown || hour != nil
        case .place: place != nil
        }
    }

    public var body: some View { content.alwaysActive() }

    @ViewBuilder private var content: some View {
        GeometryReader { space in
            ZStack(alignment: .leading) {
                Cosmos(step: step, elongation: elongation, hour: timeKnown ? hour.map { Double($0) + (Double(minute) ?? 0) / 60 } : nil,
                       longitudes: store.reading?.chart.longitudes, gaze: gaze)
                if step == .place { PlaceMap(place: $place, camera: $camera, message: $pinMessage).transition(.opacity) }
                if step == .hello {
                    hello(space.size).transition(.opacity)
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        Group {
                            switch step {
                            case .hello: EmptyView()
                            case .tour: tour
                            case .date: dateScreen
                            case .time: timeScreen
                            case .place: placeScreen
                            case .star: star
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .id(step)
                        HStack {
                            Button { move(-1) } label: {
                                Label("Back", systemImage: "chevron.left").type(.lead, .medium).padding(.vertical, 8).padding(.trailing, 16).contentShape(.rect)
                            }
                            .buttonStyle(Press()).foregroundStyle(step == .place ? Ink.words : Ink.soft)
                            Spacer()
                            forward
                        }
                        .padding(.top, 32)
                    }
                    .padding(step == .place ? 32 : 0)
                    .background { if step == .place { Color.clear.glass(RoundedRectangle.corner(Corner.sheet), .sheet).transition(.opacity) } }
                    .frame(width: 560, height: min(space.size.height - 152, step == .date || step == .time ? 440 : step == .star ? 720 : place == nil ? 640 : 440))
                    .padding(.leading, max(56, space.size.width * 0.075) - (step == .place ? 32 : 0))
                }
                VStack {
                    ZStack {
                        if step != .hello { StepTicks(step: step).transition(.opacity) }
                        HStack {
                            Spacer()
                            Button("Close", systemImage: "xmark", action: onClose).buttonStyle(RoundButton(size: 40)).help("Close")
                        }
                    }
                    Spacer()
                }
                .padding(.horizontal, 40).padding(.top, 48)
            }
            .frame(width: space.size.width, height: space.size.height)
            .onContinuousHover { phase in
                if case .active(let p) = phase { gaze = CGPoint(x: 1 - 2 * p.x / space.size.width, y: 1 - 2 * p.y / space.size.height) } else { gaze = .zero }
            }
        }
        .ignoresSafeArea()
        .foregroundStyle(Ink.words)
        .environment(\.tradition, store.tradition)
        .preferredColorScheme(.dark)
        .background {
            Group {
                Button("Close", action: onClose).keyboardShortcut("w")
                Button("Close", action: onClose).keyboardShortcut(.cancelAction)
            }
            .opacity(0).accessibilityHidden(true)
        }
        .tint(Ink.accent)
    }

    private var forward: some View {
        Button(step == .hello ? "Get started" : step == .star ? "Finish" : "Continue", action: advance)
            .buttonStyle(BigButton())
            .keyboardShortcut(ready ? .defaultAction : nil)
            .disabled(!ready)
    }

    // MARK: Screens

    /// First the greeting alone. Then the name.
    private func hello(_ size: CGSize) -> some View {
        let large = min(size.height * 0.20, 200), known = greeted || still || reduceMotion
        return VStack(spacing: 0) {
            Spacer()
            ZStack(alignment: .bottom) {
                if !known {
                    Text("Hello").font(.system(size: large * 0.8, weight: .bold)).lineLimit(1).minimumScaleFactor(0.4).modifier(Reveal(line: 0)).padding(.bottom, size.height * 0.10)
                        .transition(.blurReplace)
                } else {
                    VStack(spacing: 0) {
                        Text("நாடி").font(.display(large, .tamil)).lineLimit(1).fixedSize().padding(.vertical, -large * 0.14).accessibilityHidden(true).modifier(Reveal(line: 0))
                        Text("Naadi").type(.large, .bold).accessibilityAddTraits(.isHeader).modifier(Reveal(line: 1))
                        Text("Your sky, every day, in your notch.").type(.heading).foregroundStyle(Ink.soft).padding(.top, 8).modifier(Reveal(line: 2))
                        forward.padding(.top, 32).modifier(Reveal(line: 4))
                    }
                    .transition(.blurReplace)
                }
            }
            .padding(.bottom, max(40, size.height * 0.055))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task {
            guard !known, (try? await Task.sleep(for: .seconds(2))) != nil else { return }
            withAnimation(Glide.turn) { greeted = true }
        }
        .contentShape(Rectangle())
        .onTapGesture { withAnimation(Glide.turn) { greeted = true } }
    }

    private var tour: some View {
        VStack(alignment: .leading, spacing: 0) {
            title(tamil ? "தினமும்" : "हर दिन", "Every day, in your notch", 64)
            NotchTour().padding(.top, 16)
        }
    }

    private var dateScreen: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer()
            title(tamil ? "பிறந்த நாள்" : "जन्म", "Your birthday", note: birthday == nil ? "It finds the Moon you were born under." : "Your Moon that day.").padding(.bottom, 40)
            HStack(spacing: 8) {
                NumberTile(label: "Day", prompt: "12", text: $day, range: 1...31).frame(width: 96).focused($focus, equals: .day)
                Tile(label: "Month") {
                    Menu {
                        Picker("Month", selection: $month) {
                            ForEach(1...12, id: \.self) { Text(Self.calendar.standaloneMonthSymbols[$0 - 1]).tag(Int?.some($0)) }
                        }
                        .pickerStyle(.inline).labelsHidden()
                    } label: {
                        HStack(spacing: 8) {
                            Text(month.map { Self.calendar.standaloneMonthSymbols[$0 - 1] } ?? "January")
                                .foregroundStyle(month == nil ? .white.opacity(0.24) : Ink.words).lineLimit(1).minimumScaleFactor(0.6)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.down").type(.note, .bold).foregroundStyle(Ink.soft)
                        }
                        .contentShape(.rect)
                    }
                    .menuStyle(.button).buttonStyle(Press()).menuIndicator(.hidden)
                    .accessibilityLabel("Month")
                }
                NumberTile(label: "Year", prompt: "1995", text: $year, range: 1801...Self.calendar.component(.year, from: Date())).frame(width: 112).focused($focus, equals: .year)
            }
            .onChange(of: month) { focus = .year }
        }
        .onAppear { if day.isEmpty { focus = .day } }
    }

    private var timeScreen: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer()
            title(tamil ? "நேரம்" : "समय", "Your birth time", note: "It sets your rising sign.").padding(.bottom, 40)
            HStack(spacing: 8) {
                NumberTile(label: "Hour", prompt: "06", text: $clock, range: Self.is12 ? 1...12 : 0...23) { focus = .minute }.focused($focus, equals: .hour)
                NumberTile(label: "Minute", prompt: "00", text: $minute, range: 0...59).focused($focus, equals: .minute)
                if Self.is12 {
                    HStack(spacing: 4) { half("AM", false); half("PM", true) }
                        .padding(8).frame(width: 144, height: 80).background(Ink.card, in: .rect(cornerRadius: 24, style: .continuous))
                }
            }
            .disabled(!timeKnown).opacity(timeKnown ? 1 : 0.35)
            row("Not sure", isOn: Binding(get: { !timeKnown }, set: { on in withAnimation(.smooth) { timeKnown = !on } }))
        }
        .onAppear { if clock.isEmpty, timeKnown { focus = .hour } }
    }

    private func half(_ name: String, _ pm: Bool) -> some View {
        Button { withAnimation(Glide.quick) { isPM = pm } } label: {
            Text(name).type(.lead, .semibold).foregroundStyle(isPM == pm ? Ink.words : Ink.soft)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(isPM == pm ? Ink.raised : .clear, in: .rect(cornerRadius: 16, style: .continuous))
                .contentShape(.rect)
        }
            .buttonStyle(Press())
            .accessibilityAddTraits(isPM == pm ? .isSelected : [])
    }

    private func row(_ name: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) { Text(name).frame(maxWidth: .infinity, alignment: .leading) }
            .toggleStyle(.switch).type(.body, .medium)
            .padding(.horizontal, 16).frame(height: 48).background(Ink.card, in: .rect(cornerRadius: 16, style: .continuous))
            .padding(.top, 8)
    }

    private var placeScreen: some View {
        VStack(alignment: .leading, spacing: 0) {
            title(tamil ? "இடம்" : "स्थान", "Your birthplace", note: "It sets the sky above you.")
            PlacePicker(place: $place, camera: $camera, message: $pinMessage).padding(.top, 16)
        }
    }

    @ViewBuilder
    private var star: some View {
        if let reading = store.reading {
            let chart = reading.chart
            VStack(alignment: .leading, spacing: 0) {
                Spacer()
                if chart.isMoonCertain {
                    title(store.tradition.star(chart.nakshatra), "Your star is \(store.tradition.starLatin(chart.nakshatra))", 110, note: "From now on your day waits at the top of your screen. Point at it.")
                } else {
                    title(store.tradition.sign(chart.moonSign), "Your Moon is in \(Names.signsEnglish[chart.moonSign])", 110, note: "From now on your day waits at the top of your screen. Point at it.")
                }
                Text("How is your chart drawn?").type(.heading, .semibold).padding(.top, 40)
                HStack(spacing: 24) {
                    ForEach([ChartStyle.north, .south], id: \.self) { style in
                        Pick(title: style == .north ? "North Indian" : "South Indian", picked: store.chartStyle == style) { store.pick(style) } picture: {
                            KundliChart(style: style, first: chart.lagnaSign ?? chart.moonSign, hasLagna: chart.lagnaSign != nil, places: Graha.allCases.map { ($0, Int(chart.longitudes[$0]! / 30)) }, dots: true)
                                .frame(width: 168, height: 168).padding(16).frame(maxWidth: .infinity).background(Ink.card).allowsHitTesting(false)
                        }
                    }
                }
                .frame(width: 440).padding(.top, 16).padding(.bottom, 24)
                row("Send my day at sunrise", isOn: Binding(get: { store.morningNote }, set: { on in Task { noteRefused = await !store.setMorningNote(on) } }))
                    .padding(.top, 8)
                if noteRefused {
                    Text("Turn on notifications for Naadi Notch in System Settings.").type(.note).foregroundStyle(Ink.mild).padding(.top, 8)
                }
            }
        } else {
            ContentUnavailableView("No chart yet", systemImage: "moon.zzz", description: Text(store.errorText ?? ""))
        }
    }

    private func title(_ word: String, _ english: String, _ size: CGFloat = 92, note: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if !store.tradition.isPlain {
                Text(word).font(.display(size, store.tradition)).lineLimit(1).minimumScaleFactor(0.35).fixedSize(horizontal: false, vertical: true)
                    .padding(.top, -size * 0.16).padding(.bottom, -size * 0.05)
                    .accessibilityHidden(true).modifier(Reveal(line: 0))
            }
            Text(english).type(store.tradition.isPlain ? .hero : .large, .bold).fixedSize(horizontal: false, vertical: true).modifier(Reveal(line: 1))
            if let note { Text(note).type(.heading, .regular).foregroundStyle(Ink.soft).padding(.top, 8).modifier(Reveal(line: 2)) }
        }
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }

    private var tamil: Bool { store.tradition == .tamil }

    // MARK: Moving on

    private func advance() {
        guard ready else { return }
        if step == .place, let place, let birthday {
            let d = Self.calendar.dateComponents([.year, .month, .day], from: birthday)
            store.birth = BirthDetails(year: d.year!, month: d.month!, day: d.day!, hour: hour ?? 12, minute: hour == nil ? 0 : Int(minute) ?? 0,
                                       timeKnown: hour != nil, place: place)
        }
        step == .star ? onDone() : move(1)
    }

    private func move(_ by: Int) {
        guard let next = Step(rawValue: step.rawValue + by) else { return }
        withAnimation(Glide.turn) { step = next }
    }
}

/// Each line comes up out of a blur, one after the other.
private struct Reveal: ViewModifier {
    let line: Double
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var still

    func body(content: Content) -> some View {
        content.opacity(shown ? 1 : 0).blur(radius: shown || still ? 0 : 8).offset(y: shown || still ? 0 : 22)
            .onAppear { withAnimation(Glide.turn.delay(0.06 * line)) { shown = true } }
    }
}

private struct StepTicks: View {
    let step: NaadiOnboarding.Step

    var body: some View {
        HStack(spacing: 4) {
            ForEach(NaadiOnboarding.Step.allCases, id: \.self) { item in
                Capsule().fill(item == step ? Ink.accent : .white.opacity(item.rawValue < step.rawValue ? 0.48 : 0.16))
                    .frame(width: item == step ? 22 : 7, height: 5)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(step.rawValue + 1) of \(NaadiOnboarding.Step.allCases.count)")
    }
}
