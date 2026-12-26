//
//  SettingsPages.swift
//  NaadiUI
//
//  Settings, one thing at a time: what it is, what it changes, then the control.
//  The app around it hands in the parts this package can't know: which screens are
//  plugged in, and which extras it has.
//

import NaadiKit
import SwiftUI

// MARK: - What the app hands in

public struct ScreenInfo: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let frame: CGRect
    public let hasNotch: Bool

    public init(id: String, name: String, frame: CGRect, hasNotch: Bool) {
        (self.id, self.name, self.frame, self.hasNotch) = (id, name, frame, hasNotch)
    }
}

/// How the closed notch looks on a screen that has none.
public enum NoNotchLook: String, CaseIterable, Codable, Sendable, Identifiable {
    case pill, notch, hidden
    public var id: String { rawValue }
    var title: String { ["A pill", "A drawn notch", "Hidden"][Self.allCases.firstIndex(of: self)!] }
    var line: String { ["Floats in the menu bar", "Hangs from the edge", "Until you point at the edge"][Self.allCases.firstIndex(of: self)!] }
}

public struct NotchOptions {
    public var screens: [ScreenInfo]
    public var screen: Binding<String?>
    public var everywhere: Binding<Bool>
    public var look: Binding<NoNotchLook>
    public var opensOnHover: Binding<Bool>
    public var delay: Binding<Double>
    public var atLogin: Binding<Bool>
    public var inMenuBar: Binding<Bool>
    public var inFullScreen: Binding<Bool>
    /// Finer controls, each with a name, a symbol and what opens it.
    public var more: [(String, String, () -> Void)]

    public init(screens: [ScreenInfo], screen: Binding<String?>, everywhere: Binding<Bool>, look: Binding<NoNotchLook>, opensOnHover: Binding<Bool>,
                delay: Binding<Double>, atLogin: Binding<Bool>, inMenuBar: Binding<Bool>, inFullScreen: Binding<Bool>, more: [(String, String, () -> Void)] = []) {
        self.more = more
        (self.screens, self.screen, self.everywhere, self.look, self.opensOnHover) = (screens, screen, everywhere, look, opensOnHover)
        (self.delay, self.atLogin, self.inMenuBar, self.inFullScreen) = (delay, atLogin, inMenuBar, inFullScreen)
    }
}

public struct Extra: Identifiable {
    public let id: String
    public let icon: String
    public let title: String
    public let line: String
    /// What macOS will ask for, if anything.
    public let asks: String?
    public let isOn: Binding<Bool>
    public let adjust: (() -> Void)?

    public init(_ id: String, icon: String, title: String, line: String, asks: String? = nil, isOn: Binding<Bool>, adjust: (() -> Void)? = nil) {
        (self.id, self.icon, self.title, self.line, self.asks, self.isOn, self.adjust) = (id, icon, title, line, asks, isOn, adjust)
    }
}

// MARK: - The window

public enum SettingsPage: Int, CaseIterable, Identifiable, Sendable {
    case you, notch, extras, sky, about
    public var id: Int { rawValue }

    var title: String { ["You", "The notch", "Extras", "The sky", "Why this exists"][rawValue] }
    var line: String {
        ["Who the reading is for, and where today happens.", "Which screen it lives on, and how it behaves.", "Small useful things. All off until you want them.",
         "How the positions are worked out.", "The science under it, and the honest limits."][rawValue]
    }
    var icon: String { ["person.fill", "macbook", "square.grid.2x2.fill", "sparkles", "book.pages.fill"][rawValue] }
    func word(_ tradition: Tradition) -> String {
        tradition == .tamil ? ["நீங்கள்", "திரை", "கூடுதல்", "வானம்", "ஏன்?"][rawValue] : ["आप", "स्क्रीन", "और भी", "आकाश", "क्यों?"][rawValue]
    }
}

public struct SettingsPages: View {
    @ObservedObject var store: NaadiStore
    let notch: NotchOptions
    let extras: [Extra]
    let version: String
    let openReport: () -> Void
    let quit: () -> Void
    @State private var page: SettingsPage

    public init(store: NaadiStore = .shared, page: SettingsPage = .you, notch: NotchOptions, extras: [Extra], version: String, openReport: @escaping () -> Void, quit: @escaping () -> Void) {
        self.store = store
        (self.notch, self.extras, self.version, self.openReport, self.quit) = (notch, extras, version, openReport, quit)
        _page = State(initialValue: page)
    }

    public var body: some View {
        HStack(spacing: 0) {
            rail
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if page != .about { Heading(word: page.word(store.tradition), title: page.title, line: page.line).padding(.bottom, 20) }
                    switch page {
                    case .you: YouPage(store: store, openReport: openReport)
                    case .notch: NotchPage(store: store, options: notch)
                    case .extras: ExtrasPage(extras: extras)
                    case .sky: SkyPage(store: store)
                    case .about: AboutPage(store: store, version: version)
                    }
                    next
                }
                .frame(maxWidth: 680, alignment: .leading)
                .padding(.horizontal, 56).padding(.top, 72).padding(.bottom, 72)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.never)
            .id(page)
            .transition(.opacity.combined(with: .offset(y: 24)))
        }
        .background(Ink.page)
        .foregroundStyle(Ink.words)
        .naadi(store)
        .tint(Ink.accent)
        .toggleStyle(Moon())
        .preferredColorScheme(.dark)
        .ignoresSafeArea()
    }

    private func go(_ next: SettingsPage) { withAnimation(.smooth(duration: 0.32)) { page = next } }

    private var rail: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                SmallSphere(graha: .moon, size: 34)
                Text("நாடி").font(.display(26, .tamil))
            }
            .padding(.leading, 12).padding(.bottom, 26).accessibilityElement(children: .ignore).accessibilityLabel("Naadi Notch")
            ForEach(SettingsPage.allCases) { one in
                Button { go(one) } label: {
                    HStack(spacing: 13) {
                        Image(systemName: one.icon).font(.system(size: 15, weight: .medium)).frame(width: 24)
                        Text(one.title).font(.system(size: 15, weight: .semibold))
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(one == page ? Ink.words : Ink.soft)
                    .padding(.horizontal, 12).frame(height: 42)
                    .background(.white.opacity(one == page ? 0.11 : 0), in: .rect(cornerRadius: 14, style: .continuous)).contentShape(.rect(cornerRadius: 14))
                }
                .buttonStyle(Press()).accessibilityAddTraits(one == page ? .isSelected : [])
            }
            Spacer()
            Button("Quit Naadi Notch", action: quit).buttonStyle(.plain).font(.system(size: 13, weight: .medium)).foregroundStyle(Ink.soft).padding(.leading, 14)
        }
        .padding(.horizontal, 16).padding(.top, 72).padding(.bottom, 26)
        .frame(width: 224).frame(maxHeight: .infinity)
        .background(.white.opacity(0.028))
    }

    @ViewBuilder private var next: some View {
        if let following = SettingsPage(rawValue: page.rawValue + 1) {
            Button { go(following) } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Next").font(.system(size: 14, weight: .medium)).foregroundStyle(Ink.soft)
                        Text(following.title).font(.system(size: 22, weight: .bold))
                    }
                    Spacer()
                    Image(systemName: "arrow.right").font(.system(size: 18, weight: .semibold)).foregroundStyle(.black.opacity(0.85)).frame(width: 46, height: 46).background(Ink.accent, in: Circle())
                }
                .padding(22).background(Ink.wash, in: .rect(cornerRadius: 26, style: .continuous)).contentShape(.rect(cornerRadius: 26))
            }
            .buttonStyle(Press()).padding(.top, 72)
        }
    }
}

// MARK: - Pieces

/// One question: a title, a plain line, then the control, with air around it.
struct Ask<Content: View>: View {
    let title: String
    let line: String
    @ViewBuilder let content: Content

    init(_ title: String, _ line: String, @ViewBuilder content: () -> Content) { (self.title, self.line, self.content) = (title, line, content()) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.system(size: 22, weight: .bold)).accessibilityAddTraits(.isHeader)
            Text(line).font(.system(size: 15)).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true).padding(.top, 5).padding(.bottom, 18)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 48)
    }
}

/// A switch with its sentence, the whole row pressable.
struct SwitchRow: View {
    let title: String
    let line: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn.animation(.smooth(duration: 0.25))) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 16, weight: .semibold))
                Text(line).font(.system(size: 14)).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 20).padding(.vertical, 16).background(Ink.wash, in: .rect(cornerRadius: 22, style: .continuous))
    }
}

/// The app's switch: a small moon that slides and lights up.
struct Moon: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 14) {
                configuration.label
                Capsule().fill(configuration.isOn ? Ink.accent.opacity(0.32) : .white.opacity(0.13)).frame(width: 50, height: 30)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle().fill(configuration.isOn ? Ink.accent : Color(white: 0.62)).padding(4).bloom(Ink.accent, 6, configuration.isOn ? 0.8 : 0)
                    }
                    .animation(.spring(duration: 0.25), value: configuration.isOn)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

/// A picture to press. The chosen one gets a moonlit line.
struct Pick<Picture: View>: View {
    let title: String
    let line: String
    let picked: Bool
    let act: () -> Void
    @ViewBuilder let picture: Picture

    var body: some View {
        Button { withAnimation(.smooth(duration: 0.25)) { act() } } label: {
            VStack(spacing: 14) {
                picture.frame(maxWidth: .infinity)
                VStack(spacing: 3) {
                    Text(title).font(.system(size: 16, weight: .semibold))
                    Text(line).font(.system(size: 13)).foregroundStyle(Ink.soft).multilineTextAlignment(.center).lineLimit(2, reservesSpace: line.count > 30)
                }
            }
            .padding(18).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(.white.opacity(picked ? 0.11 : 0.05), in: .rect(cornerRadius: 24, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Ink.accent.opacity(picked ? 0.75 : 0), lineWidth: 1.5) }
            .contentShape(.rect(cornerRadius: 24))
        }
        .buttonStyle(Press()).accessibilityAddTraits(picked ? .isSelected : [])
    }
}

// MARK: - You

struct YouPage: View {
    @ObservedObject var store: NaadiStore
    let openReport: () -> Void
    @State private var editing = false
    @State private var noteRefused = false

    var body: some View {
        if let reading = store.reading, !editing {
            let chart = reading.chart, sign = store.tradition
            HStack(spacing: 26) {
                Sphere(elongation: MoonPhase.angle(at: chart.details.instant()), stars: false).frame(width: 128, height: 128)
                VStack(alignment: .leading, spacing: 6) {
                    Word(sign.star(chart.nakshatra), 44)
                    Text("\(sign.starLatin(chart.nakshatra)) star, Moon in \(sign.signLatin(chart.moonSign))").font(.system(size: 17, weight: .semibold))
                    Text(birthLine(chart.details)).font(.system(size: 14)).foregroundStyle(Ink.soft)
                }
                Spacer(minLength: 0)
            }
            .padding(24).background(Ink.wash, in: .rect(cornerRadius: 28, style: .continuous)).padding(.top, 20)
            HStack(spacing: 12) {
                Button("Open in-depth report", action: openReport).buttonStyle(BigButton())
                Button("Change birth details") { withAnimation(.smooth) { editing = true } }.buttonStyle(.plain).font(.system(size: 15, weight: .medium)).foregroundStyle(Ink.soft).padding(.horizontal, 12)
            }
            .padding(.top, 18)
        } else {
            BirthForm(store: store) { withAnimation(.smooth) { editing = false } }.padding(.top, 20)
        }
        if let error = store.errorText { Text(error).font(.system(size: 14)).foregroundStyle(Ink.bad).padding(.top, 12) }

        Ask("Where are you now?", "A Hindu day starts at your sunrise, so the city changes every timing. Update it when you travel.") {
            PlaceField(label: "City", place: $store.place, fallback: store.birth?.place).frame(maxWidth: .infinity).padding(20).background(Ink.wash, in: .rect(cornerRadius: 22, style: .continuous))
            if let place = store.todayPlace, place.timeZone.secondsFromGMT() != TimeZone.current.secondsFromGMT() {
                Text("This Mac's clock is in another time zone. Times in the app follow \(place.name).").font(.system(size: 13)).foregroundStyle(Ink.mild).padding(.top, 10)
            }
        }
        Ask("Which panchangam?", "Tamil follows the Sun month by month. Hindi follows the Moon. Names, dates and the script all change with it.") {
            HStack(alignment: .top, spacing: 14) {
                ForEach(Tradition.allCases) { one in
                    Pick(title: one == .tamil ? "Tamil" : "Hindi", line: store.reading.map { one.dateLineLatin($0.panchang, at: store.now) } ?? (one == .tamil ? "Solar months" : "Lunar months"), picked: store.tradition == one) { store.use(one) } picture: {
                        Text(one.native).font(.display(44, one)).frame(height: 64)
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        Ask("How should your chart be drawn?", "The same planets in two layouts. In the south the signs stay put. In the north the houses do.") {
            HStack(alignment: .top, spacing: 14) {
                ForEach([ChartStyle.south, .north], id: \.self) { style in
                    Pick(title: style == .south ? "South India" : "North India", line: style == .south ? "A square of twelve boxes" : "Diamonds and triangles", picked: store.chartStyle == style) { store.chartStyle = style } picture: {
                        KundliChart(style: style, first: store.reading?.chart.lagnaSign ?? 0, hasLagna: store.reading?.chart.lagnaSign != nil, places: places).frame(width: 150, height: 150).allowsHitTesting(false)
                    }
                }
            }
        }
        Ask("A note at sunrise?", "One quiet notification: the day in a line, your colours and numbers, and when to wait.") {
            SwitchRow(title: "Send it each morning", line: "Written on this Mac. Nothing is sent anywhere.", isOn: Binding(get: { store.morningNote }, set: { on in Task { noteRefused = await !store.setMorningNote(on) } }))
            if noteRefused { Text("macOS is blocking notifications for Naadi Notch. Allow them in System Settings, Notifications.").font(.system(size: 13)).foregroundStyle(Ink.mild).padding(.top, 10) }
        }
    }

    private var places: [(Graha, Int)] {
        guard let chart = store.reading?.chart else { return [] }
        return Graha.allCases.map { ($0, Int(chart.longitudes[$0]! / 30)) }
    }

    private func birthLine(_ birth: BirthDetails) -> String {
        let calendar = Calendar(identifier: .gregorian)
        let day = calendar.date(from: DateComponents(year: birth.year, month: birth.month, day: birth.day, hour: birth.hour, minute: birth.minute)) ?? Date()
        return day.formatted(date: .long, time: birth.timeKnown ? .shortened : .omitted) + ", " + birth.place.name
    }
}

/// Date, time and place in one card.
struct BirthForm: View {
    @ObservedObject var store: NaadiStore
    let done: () -> Void
    @State private var name = ""
    @State private var date = Calendar.current.date(from: DateComponents(year: 1995, month: 1, day: 1))!
    @State private var time = Calendar.current.date(from: DateComponents(year: 1995, month: 1, day: 1, hour: 12))!
    @State private var timeKnown = true
    @State private var place: Place?

    /// Gregorian on purpose: the Mac may be set to another calendar. Only the digits
    /// are read, so a birth abroad is never shifted by this Mac's time zone.
    private static let calendar = Calendar(identifier: .gregorian)
    /// The ephemeris files start in 1800.
    static let earliest = calendar.date(from: DateComponents(year: 1800, month: 1, day: 2))!

    private var draft: BirthDetails? {
        guard let place else { return nil }
        let d = Self.calendar.dateComponents([.year, .month, .day], from: date), t = Self.calendar.dateComponents([.hour, .minute], from: time)
        return BirthDetails(name: name.trimmingCharacters(in: .whitespaces), year: d.year!, month: d.month!, day: d.day!, hour: t.hour!, minute: t.minute!, timeKnown: timeKnown, place: place)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack { Text("Name"); Spacer(); TextField("Optional", text: $name).textFieldStyle(.roundedBorder).frame(width: 220) }
            HStack { Text("Birthday"); Spacer(); DatePicker("Birthday", selection: $date, in: BirthForm.earliest...Date(), displayedComponents: .date).labelsHidden() }
            HStack { Text("Birth time"); Spacer(); if timeKnown { DatePicker("Birth time", selection: $time, displayedComponents: .hourAndMinute).labelsHidden() } else { Text("Unknown").foregroundStyle(Ink.soft) } }
            Toggle(isOn: $timeKnown) { Text("I know my birth time").frame(maxWidth: .infinity, alignment: .leading) }
            PlaceField(label: "Birthplace", place: $place)
            HStack(spacing: 12) {
                Button(store.birth == nil ? "Cast my chart" : "Save") { store.birth = draft; done() }.buttonStyle(BigButton()).disabled(draft == nil)
                if store.birth != nil { Button("Cancel", action: done).buttonStyle(.plain).foregroundStyle(Ink.soft) }
                Spacer()
                Label("Stays on this Mac", systemImage: "lock.fill").font(.system(size: 13)).foregroundStyle(Ink.soft)
            }
            .padding(.top, 6)
        }
        .font(.system(size: 15, weight: .medium)).controlSize(.large)
        .padding(24).background(Ink.wash, in: .rect(cornerRadius: 28, style: .continuous))
        .onAppear {
            guard let birth = store.birth else { return }
            name = birth.name
            date = Self.calendar.date(from: DateComponents(year: birth.year, month: birth.month, day: birth.day, hour: 12)) ?? date
            time = Self.calendar.date(from: DateComponents(year: 2000, month: 1, day: 1, hour: birth.hour, minute: birth.minute)) ?? time
            (timeKnown, place) = (birth.timeKnown, birth.place)
        }
    }
}

// MARK: - The notch

struct NotchPage: View {
    @ObservedObject var store: NaadiStore
    let options: NotchOptions

    var body: some View {
        Ask("Which screen?", options.screens.count == 1 ? "You have one screen now. Plug in another and it shows up here." : "Press the screen it should live on. If that one is unplugged, it moves to your main screen and goes back later.") {
            ScreenMap(options: options)
            if options.screens.count > 1 {
                SwitchRow(title: "Show it on every screen", line: "Each one opens by itself.", isOn: options.everywhere).padding(.top, 14)
            }
        }
        Ask("On a screen without a notch", options.screens.contains { !$0.hasNotch } ? "Some Macs have a notch and most displays don't. Pick how it sits there." : "All your screens have a notch now. This is for the day you plug in one that doesn't.") {
            HStack(alignment: .top, spacing: 14) {
                ForEach(NoNotchLook.allCases) { look in
                    Pick(title: look.title, line: look.line, picked: options.look.wrappedValue == look) { options.look.wrappedValue = look } picture: { LookPicture(look: look) }
                }
            }
        }
        Ask("When it's closed", "The Moon sits on one side as it looks tonight, and today's number on the other.") {
            ClosedPicture(store: store)
            SwitchRow(title: "Show the Moon and number", line: "Off leaves the notch plain black.", isOn: $store.showWhenClosed).padding(.top, 14)
        }
        Ask("Opening it", "Point at it, or click. You can also swipe down on it with two fingers.") {
            SwitchRow(title: "Open when I point at it", line: "Off means click to open.", isOn: options.opensOnHover)
            if options.opensOnHover.wrappedValue {
                Picker("How soon", selection: options.delay) {
                    Text("Right away").tag(0.05); Text("Quick").tag(0.12); Text("After a pause").tag(0.4)
                }
                .pickerStyle(.segmented).labelsHidden().controlSize(.large).padding(.top, 14)
            }
        }
        Ask("The rest", "Small things you set once.") {
            VStack(spacing: 10) {
                SwitchRow(title: "Start at login", line: "So the day is there before you look.", isOn: options.atLogin)
                SwitchRow(title: "Moon in the menu bar", line: "A way in to settings and the report.", isOn: options.inMenuBar)
                SwitchRow(title: "Stay visible in full screen", line: "On screens without a notch it steps aside for films and games otherwise.", isOn: options.inFullScreen)
            }
        }
        if !options.more.isEmpty {
            Ask("Want every knob?", "Sizes, gestures, colours and keys. Nothing here needs touching.") {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(options.more, id: \.0) { one in
                        Button(action: one.2) {
                            HStack(spacing: 14) {
                                Image(systemName: one.1).font(.system(size: 17, weight: .medium)).foregroundStyle(Ink.soft).frame(width: 26)
                                Text(one.0).font(.system(size: 15, weight: .semibold))
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 20).frame(height: 62).background(Ink.wash, in: .rect(cornerRadius: 22, style: .continuous)).contentShape(.rect(cornerRadius: 22))
                        }
                        .buttonStyle(Press())
                    }
                }
            }
        }
    }
}

/// The screens as they stand on the desk. Press one.
struct ScreenMap: View {
    let options: NotchOptions

    var body: some View {
        let all = options.screens.map(\.frame).reduce(CGRect.null) { $0.union($1) }
        let scale = min(520 / max(all.width, 1), 210 / max(all.height, 1))
        ZStack {
            ForEach(options.screens) { screen in
                let on = options.everywhere.wrappedValue || options.screen.wrappedValue == screen.id
                Button { withAnimation(.smooth(duration: 0.3)) { options.everywhere.wrappedValue = false; options.screen.wrappedValue = screen.id } } label: {
                    RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.white.opacity(on ? 0.13 : 0.05))
                        .overlay { RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(on ? Ink.accent.opacity(0.85) : .white.opacity(0.2), lineWidth: 1.5) }
                        .overlay(alignment: .top) { mark(screen, on) }
                        .overlay {
                            VStack(spacing: 2) {
                                Text(screen.name).font(.system(size: 13, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
                                Text(on ? "Naadi lives here" : screen.hasNotch ? "Has a notch" : "No notch").font(.system(size: 11)).foregroundStyle(on ? Ink.accent : Ink.soft)
                            }
                            .padding(8)
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(Press()).accessibilityAddTraits(on ? .isSelected : [])
                .frame(width: screen.frame.width * scale - 8, height: screen.frame.height * scale - 8)
                // Screens count upwards from the bottom, views downwards from the top.
                .offset(x: (screen.frame.midX - all.midX) * scale, y: (all.midY - screen.frame.midY) * scale)
            }
        }
        .frame(maxWidth: .infinity).frame(height: all.height * scale + 56)
        .background(Ink.wash, in: .rect(cornerRadius: 28, style: .continuous))
    }

    @ViewBuilder private func mark(_ screen: ScreenInfo, _ on: Bool) -> some View {
        if screen.hasNotch || options.look.wrappedValue == .notch {
            UnevenRoundedRectangle(bottomLeadingRadius: 4, bottomTrailingRadius: 4).fill(on ? Ink.accent : .white.opacity(0.3)).frame(width: 34, height: 7).bloom(Ink.accent, 6, on ? 1 : 0)
        } else if options.look.wrappedValue == .pill {
            Capsule().fill(on ? Ink.accent : .white.opacity(0.3)).frame(width: 34, height: 7).padding(.top, 4).bloom(Ink.accent, 6, on ? 1 : 0)
        }
    }
}

private struct LookPicture: View {
    let look: NoNotchLook

    var body: some View {
        ZStack(alignment: .top) {
            Color(red: 0.16, green: 0.20, blue: 0.29)
            Rectangle().fill(.white.opacity(0.10)).frame(height: 18)
            switch look {
            case .pill: Capsule().fill(.black).frame(width: 76, height: 13).padding(.top, 2.5)
            case .notch: UnevenRoundedRectangle(bottomLeadingRadius: 6, bottomTrailingRadius: 6, style: .continuous).fill(.black).frame(width: 76, height: 18)
            case .hidden: Image(systemName: "cursorarrow").font(.system(size: 15, weight: .semibold)).foregroundStyle(.black, .white).padding(.top, 6)
            }
        }
        .frame(height: 84).clipShape(.rect(cornerRadius: 12, style: .continuous))
    }
}

private struct ClosedPicture: View {
    @ObservedObject var store: NaadiStore

    var body: some View {
        ZStack(alignment: .top) {
            Color(red: 0.16, green: 0.20, blue: 0.29)
            Rectangle().fill(.white.opacity(0.10)).frame(height: 38)
            Group {
                if store.showWhenClosed, store.reading != nil { NaadiClosedView(store: store, notchWidth: 185, height: 38) } else { Color.clear.frame(width: 185, height: 38) }
            }
            .padding(.horizontal, 14).background(.black, in: UnevenRoundedRectangle(bottomLeadingRadius: 14, bottomTrailingRadius: 14, style: .continuous))
        }
        .frame(height: 112).clipShape(.rect(cornerRadius: 24, style: .continuous))
    }
}

// MARK: - Extras

struct ExtrasPage: View {
    let extras: [Extra]

    var body: some View {
        let on = extras.filter { $0.isOn.wrappedValue }
        NotchPreview(icons: on.map(\.icon)).padding(.top, 20)
        Text(on.isEmpty ? "Only Naadi is in your notch. Turn something on and watch it join." : on.count == 1 ? "\(on[0].title) is in your notch too." : "\(on.count) extras are in your notch too.")
            .font(.system(size: 15)).foregroundStyle(Ink.soft).padding(.top, 14)
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
            ForEach(extras) { ExtraTile(extra: $0) }
        }
        .padding(.top, 34)
        Text("An extra that is off does no work. That keeps the notch quick.").font(.system(size: 13)).foregroundStyle(Ink.soft).padding(.top, 22)
    }
}

private struct ExtraTile: View {
    let extra: Extra

    var body: some View {
        let on = extra.isOn.wrappedValue
        VStack(alignment: .leading, spacing: 0) {
            Toggle(isOn: extra.isOn.animation(.spring(duration: 0.4))) {
                Image(systemName: extra.icon).font(.system(size: 24, weight: .medium)).foregroundStyle(on ? Ink.accent : Ink.soft).bloom(Ink.accent, 8, on ? 0.6 : 0)
                    .frame(maxWidth: .infinity, alignment: .leading).frame(height: 32)
            }
            .accessibilityLabel(extra.title)
            Text(extra.title).font(.system(size: 18, weight: .bold)).padding(.top, 18)
            Text(extra.line).font(.system(size: 14)).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true).padding(.top, 5)
            Spacer(minLength: 14)
            if on, let adjust = extra.adjust {
                Button(action: adjust) { Label("Adjust", systemImage: "slider.horizontal.3").font(.system(size: 13, weight: .semibold)).padding(.vertical, 4).contentShape(Rectangle()) }.buttonStyle(.plain).foregroundStyle(Ink.accent)
            } else if let asks = extra.asks {
                Label(asks, systemImage: "hand.raised.fill").font(.system(size: 12)).foregroundStyle(Ink.soft)
            }
        }
        .padding(20).frame(maxWidth: .infinity, minHeight: 196, alignment: .topLeading)
        .background(.white.opacity(on ? 0.10 : 0.05), in: .rect(cornerRadius: 26, style: .continuous))
    }
}

/// The open notch, small, with a mark for everything that is in it.
private struct NotchPreview: View {
    let icons: [String]

    var body: some View {
        ZStack(alignment: .top) {
            Color(red: 0.16, green: 0.20, blue: 0.29)
            VStack(spacing: 0) {
                HStack(spacing: 16) {
                    ForEach(["moon.stars.fill", "square.split.diagonal.2x2.fill", "clock.fill"], id: \.self) { Image(systemName: $0).foregroundStyle(Ink.words) }
                    Spacer()
                    ForEach(icons, id: \.self) { Image(systemName: $0).foregroundStyle(Ink.accent).bloom(Ink.accent, 6, 0.7).transition(.scale(scale: 0.2).combined(with: .opacity)) }
                }
                .font(.system(size: 14, weight: .medium)).padding(.horizontal, 26).frame(height: 44)
                HStack(spacing: 24) {
                    SmallSphere(graha: .moon, size: 66)
                    VStack(alignment: .leading, spacing: 9) {
                        Capsule().fill(.white.opacity(0.26)).frame(width: 150, height: 11)
                        Capsule().fill(.white.opacity(0.12)).frame(width: 210, height: 8)
                    }
                    Spacer()
                }
                .padding(.horizontal, 30)
                Spacer()
            }
            .frame(width: 470, height: 138).background(.black, in: UnevenRoundedRectangle(bottomLeadingRadius: 26, bottomTrailingRadius: 26, style: .continuous))
        }
        .frame(height: 172).clipShape(.rect(cornerRadius: 28, style: .continuous)).accessibilityHidden(true)
    }
}

// MARK: - The sky

struct SkyPage: View {
    @ObservedObject var store: NaadiStore

    var body: some View {
        Ask("Where does Aries begin?", "The stars and the seasons drift apart by a degree every 72 years. The gap is called the ayanamsa, and schools measure it from slightly different points. If your family's almanac disagrees by a day, try its school.") {
            VStack(spacing: 10) {
                ForEach(Ayanamsa.allCases) { one in
                    Button { store.ayanamsa = one } label: {
                        HStack(spacing: 16) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(one.label).font(.system(size: 16, weight: .semibold))
                                Text(Self.lines[one] ?? "").font(.system(size: 14)).foregroundStyle(Ink.soft)
                            }
                            Spacer()
                            Image(systemName: store.ayanamsa == one ? "checkmark.circle.fill" : "circle").font(.system(size: 22)).foregroundStyle(store.ayanamsa == one ? Ink.accent : Ink.line)
                        }
                        .padding(.horizontal, 20).padding(.vertical, 16).background(.white.opacity(store.ayanamsa == one ? 0.11 : 0.05), in: .rect(cornerRadius: 22, style: .continuous)).contentShape(.rect(cornerRadius: 22))
                    }
                    .buttonStyle(Press()).accessibilityAddTraits(store.ayanamsa == one ? .isSelected : [])
                }
            }
        }
        Ask("Two kinds of almanac", "A printed sheet may differ from this app, and both can be right by their own rules.") {
            HStack(alignment: .top, spacing: 14) {
                kind(store.tradition == .tamil ? "திருக்கணிதம்" : "दृक् गणित", "Drik, or Thirukanitham", "Follows the sky as it is measured now. This app.")
                kind(store.tradition == .tamil ? "வாக்கியம்" : "वाक्य", "Vakya", "Follows memorised verse tables. Many temples and printed sheets. Times can differ by hours, and some Tamil months start a day later.")
            }
        }
        Ask("How close is it?", "Before each release the app checks itself against other work.") {
            HStack(alignment: .top, spacing: 14) {
                fact("7 s", "largest gap from NASA JPL's positions, sunrise to star change")
                fact("21 days", "from published panchang pages, all matched to the printed minute or two")
            }
        }
    }

    private static let lines: [Ayanamsa: String] = [.lahiri: "India's official choice since 1955. Start here.", .trueChitra: "Keeps the star Chitra exactly opposite the start of Aries.",
                                                   .krishnamurti: "Used by KP astrologers. A tenth of a degree from Lahiri.", .raman: "B. V. Raman's value, about a degree and a half away."]

    private func kind(_ word: String, _ title: String, _ line: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Word(word, 30)
            Text(title).font(.system(size: 16, weight: .semibold))
            Text(line).font(.system(size: 14)).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true)
        }
        .padding(20).frame(maxWidth: .infinity, minHeight: 176, alignment: .topLeading).background(Ink.wash, in: .rect(cornerRadius: 24, style: .continuous))
    }

    private func fact(_ number: String, _ line: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(number).font(.system(size: 40, weight: .bold)).foregroundStyle(Ink.accent)
            Text(line).font(.system(size: 14)).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true)
        }
        .padding(20).frame(maxWidth: .infinity, minHeight: 130, alignment: .topLeading).background(Ink.wash, in: .rect(cornerRadius: 24, style: .continuous))
    }
}
