//
//  NaadiOnboarding.swift
//  NaadiUI
//
//  What it does, three questions, one a screen, then your star. The picture on each screen is
//  the answer: the Moon on your birth night, the Sun or Moon at your birth hour,
//  the place on the map. Laid out like Gibbon's setup: one column from the left,
//  a badge and step ticks on top, Back and Continue at the bottom.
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
              Self.calendar.component(.day, from: date) == d, date >= NaadiSettingsView.earliest, date <= Date() else { return nil }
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
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Color.clear.frame(width: 1)
                Spacer()
                StepTicks(step: step)
            }
            .frame(height: 30)
            Group {
                switch step {
                case .hello: hello
                case .tour: tour
                case .date: dateScreen
                case .time: timeScreen
                case .place: placeScreen
                case .star: star
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.top, 16)
            .id(step)
            HStack {
                if step != .hello {
                    Button { move(-1) } label: {
                        Label("Back", systemImage: "chevron.left").font(.system(size: 15, weight: .medium)).padding(.vertical, 8).padding(.trailing, 12).contentShape(.rect)
                    }
                    .buttonStyle(.plain).foregroundStyle(step == .place ? Ink.words : Ink.soft)
                }
                Spacer()
                Button(step == .hello ? "Get Started" : step == .star ? "Show me today" : "Continue", action: advance)
                    .buttonStyle(BigButton())
                    .keyboardShortcut(ready ? .defaultAction : nil)
                    .disabled(!ready)
            }
            .padding(.top, 24)
        }
        .padding(.horizontal, 44).padding(.top, 44).padding(.bottom, 30)
        .ignoresSafeArea()      // the title bar is see-through, so it needs no band of its own
        .background {
            if step == .place { PlaceMap(place: $place, camera: $camera, message: $pinMessage).transition(.opacity) }
        }
        .background {
            Cosmos(step: step, elongation: elongation, hour: timeKnown ? hour.map { Double($0) + (Double(minute) ?? 0) / 60 } : nil,
                   longitudes: store.reading?.chart.longitudes, gaze: gaze)
        }
        .onContinuousHover { phase in
            if case .active(let p) = phase { gaze = CGPoint(x: 1 - p.x / 260, y: 1 - p.y / 340) } else { gaze = .zero }
        }
        .foregroundStyle(Ink.words)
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

    // MARK: Screens

    private var hello: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer()
            title("नाडी", "Naadi", 120, note: "Your sky, every day, in your notch.")
        }
    }

    private var tour: some View {
        VStack(alignment: .leading, spacing: 0) {
            title("हर दिन", "Every day, in your notch")
            NotchTour().padding(.top, 20)
        }
    }

    private var dateScreen: some View {
        VStack(alignment: .leading, spacing: 0) {
            title("जन्म", "Your birthday", note: birthday == nil ? "It finds the Moon you were born under." : "Your Moon that day.")
            Spacer()
            HStack(spacing: 8) {
                NumberTile(label: "Day", prompt: "12", text: $day, range: 1...31).frame(width: 92).focused($focus, equals: .day)
                Tile(label: "Month") {
                    Menu {
                        Picker("Month", selection: $month) {
                            ForEach(1...12, id: \.self) { Text(Self.calendar.standaloneMonthSymbols[$0 - 1]).tag(Int?.some($0)) }
                        }
                        .pickerStyle(.inline).labelsHidden()
                    } label: {
                        HStack(spacing: 6) {
                            Text(month.map { Self.calendar.standaloneMonthSymbols[$0 - 1] } ?? "January")
                                .foregroundStyle(month == nil ? .white.opacity(0.25) : Ink.words).lineLimit(1).minimumScaleFactor(0.6)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.down").font(.system(size: 12, weight: .bold)).foregroundStyle(Ink.soft)
                        }
                        .contentShape(.rect)
                    }
                    .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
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
            title("समय", "Your birth time", note: "It sets your rising sign.")
            Spacer()
            HStack(spacing: 8) {
                NumberTile(label: "Hour", prompt: "06", text: $clock, range: Self.is12 ? 1...12 : 0...23) { focus = .minute }.focused($focus, equals: .hour)
                NumberTile(label: "Minute", prompt: "00", text: $minute, range: 0...59).focused($focus, equals: .minute)
                if Self.is12 {
                    HStack(spacing: 4) { half("AM", false); half("PM", true) }
                        .padding(6).frame(width: 140, height: 78).background(Ink.card, in: .rect(cornerRadius: 20, style: .continuous))
                }
            }
            .disabled(!timeKnown).opacity(timeKnown ? 1 : 0.35)
            row("Not sure", isOn: Binding(get: { !timeKnown }, set: { on in withAnimation(.smooth) { timeKnown = !on } }))
        }
        .onAppear { if clock.isEmpty, timeKnown { focus = .hour } }
    }

    private func half(_ name: String, _ pm: Bool) -> some View {
        Button(name) { isPM = pm }
            .buttonStyle(.plain).font(.system(size: 17, weight: .semibold)).foregroundStyle(isPM == pm ? Ink.words : Ink.soft)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(isPM == pm ? .white.opacity(0.14) : .clear, in: .rect(cornerRadius: 14, style: .continuous))
            .contentShape(.rect).onTapGesture { isPM = pm }
            .accessibilityAddTraits(isPM == pm ? .isSelected : [])
    }

    private func row(_ name: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) { Text(name).frame(maxWidth: .infinity, alignment: .leading) }
            .toggleStyle(.switch).font(.system(size: 15, weight: .medium))
            .padding(.horizontal, 16).frame(height: 48).background(Ink.card, in: .rect(cornerRadius: 16, style: .continuous))
            .padding(.top, 8)
    }

    private var placeScreen: some View {
        VStack(alignment: .leading, spacing: 0) {
            title("स्थान", "Your birthplace", note: "It sets the sky above you.")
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
                    title(Names.nakshatrasDevanagari[chart.nakshatra], "Your star is \(Names.nakshatras[chart.nakshatra])", 80, note: "The sky you were born under.")
                } else {
                    title(Names.signsDevanagari[chart.moonSign], "Your Moon is in \(Names.signsEnglish[chart.moonSign])", 80, note: "The sky you were born under.")
                }
                row("Send my day at sunrise", isOn: Binding(get: { store.morningNote }, set: { on in Task { noteRefused = await !store.setMorningNote(on) } }))
                    .padding(.top, 8)
                if noteRefused {
                    Text("Turn on notifications for Naadi Notch in System Settings.").font(.system(size: 12)).foregroundStyle(Ink.mild).padding(.top, 6)
                }
            }
        } else {
            ContentUnavailableView("No chart yet", systemImage: "moon.zzz", description: Text(store.errorText ?? ""))
        }
    }

    private func title(_ word: String, _ english: String, _ size: CGFloat = 72, note: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(word).font(.display(size)).lineLimit(1).minimumScaleFactor(0.35).fixedSize(horizontal: false, vertical: true)
                .padding(.top, -size * 0.16).padding(.bottom, -size * 0.12)
                .accessibilityHidden(true).modifier(Reveal(line: 0))
            Text(english).font(.system(size: 26, weight: .bold)).modifier(Reveal(line: 1))
            if let note { Text(note).font(.system(size: 15)).foregroundStyle(Ink.soft).padding(.top, 4).modifier(Reveal(line: 2)) }
        }
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }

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
        withAnimation(.smooth(duration: 0.6)) { step = next }
    }
}

/// Each line comes up out of a blur, one after the other.
private struct Reveal: ViewModifier {
    let line: Double
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var still

    func body(content: Content) -> some View {
        content.opacity(shown ? 1 : 0).blur(radius: shown || still ? 0 : 8).offset(y: shown || still ? 0 : 22)
            .onAppear { withAnimation(.smooth(duration: 0.5).delay(0.06 * line)) { shown = true } }
    }
}

private struct StepTicks: View {
    let step: NaadiOnboarding.Step

    var body: some View {
        HStack(spacing: 5) {
            ForEach(NaadiOnboarding.Step.allCases, id: \.self) { item in
                Capsule().fill(item == step ? Ink.accent : .white.opacity(item.rawValue < step.rawValue ? 0.45 : 0.16))
                    .frame(width: item == step ? 22 : 7, height: 5)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(step.rawValue + 1) of \(NaadiOnboarding.Step.allCases.count)")
    }
}
