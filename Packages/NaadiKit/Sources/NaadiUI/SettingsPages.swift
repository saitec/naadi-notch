//
//  SettingsPages.swift
//  NaadiUI
//
//  Settings, built from the system's own controls so they look and feel like the Mac's.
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

extension NSWindow {
    /// The desktop shows through, softly, and the system's toolbar and sidebar float on it as glass.
    @MainActor public func dressForSettings(_ root: some View) {
        let pane = NSVisualEffectView(frame: NSRect(origin: .zero, size: contentLayoutRect.size))
        (pane.material, pane.blendingMode, pane.state) = (.underWindowBackground, .behindWindow, .followsWindowActiveState)
        let host = NSHostingView(rootView: root)
        host.sceneBridgingOptions = [.title, .toolbars]
        host.sizingOptions = []
        host.frame = pane.bounds
        host.autoresizingMask = [.width, .height]
        pane.addSubview(host)
        contentView = pane
        titleVisibility = .visible
        toolbarStyle = .unified
        isMovableByWindowBackground = false
        backgroundColor = .clear
        isOpaque = false
    }
}

public enum SettingsPage: Int, CaseIterable, Identifiable, Sendable {
    case you, notch, extras, sky, about
    public var id: Int { rawValue }
    var title: String { ["You", "The notch", "Extras", "The sky", "Why this exists"][rawValue] }
    var icon: String { ["person.crop.circle", "macbook", "square.grid.2x2", "sparkles", "book.pages"][rawValue] }
}

/// The system's own split view, forms and switches, so macOS gives them its glass.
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
        NavigationSplitView {
            List(SettingsPage.allCases, selection: Binding(get: { page }, set: { if let one = $0 { page = one } })) { one in
                Label(one.title, systemImage: one.icon).tag(one)
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                HStack(spacing: 10) {
                    SmallSphere(graha: .moon, size: 30)
                    Text("நாடி").font(.display(24, .tamil))
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 18).padding(.top, 4).padding(.bottom, 12)
                .accessibilityElement(children: .ignore).accessibilityLabel("Naadi Notch")
            }
            .safeAreaInset(edge: .bottom) {
                Button("Quit", systemImage: "power", action: quit).buttonStyle(.plain).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 18).padding(.bottom, 16)
            }
            .navigationSplitViewColumnWidth(210)
        } detail: {
            content.navigationTitle(page.title)
        }
        .navigationSplitViewStyle(.balanced)
        .naadi(store)
        .preferredColorScheme(.dark)
    }

    @ViewBuilder private var content: some View {
        if page == .about {
            ScrollView {
                AboutPage(store: store, version: version).frame(maxWidth: 640, alignment: .leading).padding(.horizontal, 44).padding(.vertical, 32).frame(maxWidth: .infinity)
            }
        } else {
            Form {
                switch page {
                case .you: YouPage(store: store, openReport: openReport)
                case .notch: NotchPage(store: store, options: notch)
                case .extras: ExtrasPage(extras: extras)
                case .sky, .about: SkyPage(store: store)
                }
            }
            .formStyle(.grouped).toggleStyle(.switch).scrollContentBackground(.hidden)
            .id(page)
        }
    }
}

// MARK: - Pieces

/// A picture to press, as in System Settings: the chosen one has the accent line and a tick.
struct Pick<Picture: View>: View {
    let title: String
    let picked: Bool
    let act: () -> Void
    @ViewBuilder let picture: Picture

    var body: some View {
        Button { withAnimation(.smooth(duration: 0.25)) { act() } } label: {
            VStack(spacing: 8) {
                picture.frame(maxWidth: .infinity)
                    .clipShape(.rect(cornerRadius: 12, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: 12, style: .continuous).inset(by: -3).strokeBorder(Color.accentColor.opacity(picked ? 1 : 0), lineWidth: 3) }
                Text(title).font(.callout.weight(picked ? .semibold : .regular)).foregroundStyle(picked ? .primary : .secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(Press()).accessibilityAddTraits(picked ? .isSelected : [])
    }
}

/// A symbol on its own colour, as beside every row of System Settings.
struct Badge: View {
    let icon: String
    let colour: Color
    var body: some View {
        Image(systemName: icon).font(.system(size: 14, weight: .medium)).foregroundStyle(.white)
            .frame(width: 28, height: 28).background(colour, in: .rect(cornerRadius: 7, style: .continuous))
    }
}

struct Row2: View {
    let title: String
    let line: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            Text(line).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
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
            let chart = reading.chart, words = store.tradition
            Section {
                HStack(spacing: 20) {
                    Sphere(elongation: MoonPhase.angle(at: chart.details.instant()), stars: false).frame(width: 104, height: 104).padding(-6)
                    VStack(alignment: .leading, spacing: 3) {
                        Word(words.star(chart.nakshatra), 36)
                        Text("Moon in \(words.signLatin(chart.moonSign))\(chart.lagnaSign.map { ", \(words.signLatin($0)) rising" } ?? "")").font(.headline)
                        Text(birthLine(chart.details)).font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 6)
                LabeledContent("In-depth report") { Button("Open", action: openReport) }
                LabeledContent("Birth details") { Button("Change") { withAnimation(.smooth) { editing = true } } }
            }
        } else {
            BirthForm(store: store) { withAnimation(.smooth) { editing = false } }
        }
        if let error = store.errorText { Section { Label(error, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Ink.bad) } }

        Section {
            PlaceField(label: "City", place: $store.place, fallback: store.birth?.place)
        } header: { Text("Where you are now") } footer: {
            if let place = store.todayPlace, place.timeZone.secondsFromGMT() != TimeZone.current.secondsFromGMT() {
                Text("Your Mac's clock is in another time zone. Times here follow \(place.name).")
            } else { Text("Your day starts at sunrise here. Update it when you travel.") }
        }
        Section("Names and dates") {
            Picker("Language", selection: Binding(get: { store.tradition }, set: { store.use($0) })) {
                Text("English").tag(Tradition.english)
                Text("Tamil panchangam").tag(Tradition.tamil)
                Text("Hindi panchang").tag(Tradition.hindi)
            }
            LabeledContent("Today reads") { if let reading = store.reading { Text(store.tradition.dateLine(reading.panchang, at: store.now)) } }
        }
        Section("Birth chart") {
            HStack(spacing: 28) {
                ForEach([ChartStyle.south, .north], id: \.self) { style in
                    Pick(title: style == .south ? "South Indian" : "North Indian", picked: store.chartStyle == style) { store.chartStyle = style } picture: {
                        KundliChart(style: style, first: store.reading?.chart.lagnaSign ?? 0, hasLagna: store.reading?.chart.lagnaSign != nil, places: places)
                            .frame(width: 148, height: 148).padding(16).frame(maxWidth: .infinity).background(.quaternary.opacity(0.5)).allowsHitTesting(false)
                    }
                }
            }
            .padding(.vertical, 8)
        }
        Section {
            Toggle(isOn: Binding(get: { store.morningNote }, set: { on in Task { noteRefused = await !store.setMorningNote(on) } })) {
                Row2(title: "A note at sunrise", line: "Your day in a line, its colours, and when to wait.")
            }
        } footer: {
            if noteRefused { Text("macOS is blocking notifications. Allow them in System Settings, Notifications.").foregroundStyle(Ink.mild) }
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

/// Date, time and place as rows of the form.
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
        Section {
            TextField("Name", text: $name, prompt: Text("Optional"))
            DatePicker("Birthday", selection: $date, in: BirthForm.earliest...Date(), displayedComponents: .date)
            Toggle("I know my birth time", isOn: $timeKnown.animation(.smooth))
            if timeKnown { DatePicker("Birth time", selection: $time, displayedComponents: .hourAndMinute) }
            PlaceField(label: "Birthplace", place: $place)
        } header: { Text("When and where were you born?") } footer: {
            HStack(spacing: 10) {
                Label("Stays on this Mac", systemImage: "lock.fill")
                Spacer()
                if store.birth != nil { Button("Cancel", action: done).plainGlassButton() }
                Button(store.birth == nil ? "Cast my chart" : "Save") { store.birth = draft; done() }.mainGlassButton().disabled(draft == nil)
            }
            .controlSize(.large).padding(.top, 8)
        }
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
        Section {
            ScreenMap(options: options)
            if options.screens.count > 1 { Toggle("Show it on every screen", isOn: options.everywhere) }
        } header: { Text("Screen") } footer: {
            Text(options.screens.count == 1 ? "Plug in another screen and it shows up here." : "Press the screen it should live on. If you unplug that one, it moves to your main screen.")
        }
        Section("On a screen without a notch") {
            HStack(spacing: 20) {
                ForEach(NoNotchLook.allCases) { look in
                    Pick(title: look.title, picked: options.look.wrappedValue == look) { options.look.wrappedValue = look } picture: { LookPicture(look: look) }.help(look.line)
                }
            }
            .padding(.vertical, 8)
        }
        Section("When it's closed") {
            ClosedPicture(store: store).padding(.vertical, 4)
            Toggle("Show the Moon and today's number", isOn: $store.showWhenClosed)
        }
        Section {
            Toggle("Open when I point at it", isOn: options.opensOnHover)
            if options.opensOnHover.wrappedValue {
                Picker("How soon", selection: options.delay) { Text("Right away").tag(0.05); Text("Quick").tag(0.12); Text("After a pause").tag(0.4) }.pickerStyle(.segmented)
            }
        } header: { Text("Opening") } footer: { Text("You can always click it, or swipe down on it with two fingers.") }
        Section("Behaviour") {
            Toggle("Start at login", isOn: options.atLogin)
            Toggle("Moon in the menu bar", isOn: options.inMenuBar)
            Toggle(isOn: options.inFullScreen) { Row2(title: "Stay visible in full screen", line: "Otherwise it steps aside for films and games.") }
        }
        if !options.more.isEmpty {
            Section("Every knob") {
                ForEach(options.more, id: \.0) { one in
                    Button(action: one.2) {
                        HStack { Label(one.0, systemImage: one.1); Spacer(); Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary) }.contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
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
        let scale = min(480 / max(all.width, 1), 170 / max(all.height, 1))
        ZStack {
            ForEach(options.screens) { screen in
                let on = options.everywhere.wrappedValue || options.screen.wrappedValue == screen.id
                Button { withAnimation(.smooth(duration: 0.3)) { options.everywhere.wrappedValue = false; options.screen.wrappedValue = screen.id } } label: {
                    RoundedRectangle(cornerRadius: 10, style: .continuous).fill(on ? AnyShapeStyle(Color.accentColor.opacity(0.28)) : AnyShapeStyle(.quaternary))
                        .overlay { RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(on ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.quaternary), lineWidth: 2) }
                        .overlay(alignment: .top) { mark(screen, on) }
                        .overlay {
                            VStack(spacing: 2) {
                                Text(screen.name).font(.callout.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                                Text(on ? "Naadi is here" : screen.hasNotch ? "Has a notch" : "No notch").font(.caption).foregroundStyle(.secondary)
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
        .frame(maxWidth: .infinity).frame(height: all.height * scale + 20)
    }

    @ViewBuilder private func mark(_ screen: ScreenInfo, _ on: Bool) -> some View {
        if screen.hasNotch || options.look.wrappedValue == .notch {
            UnevenRoundedRectangle(bottomLeadingRadius: 4, bottomTrailingRadius: 4).fill(on ? Color.accentColor : .white.opacity(0.3)).frame(width: 34, height: 7)
        } else if options.look.wrappedValue == .pill {
            Capsule().fill(on ? Color.accentColor : .white.opacity(0.3)).frame(width: 34, height: 7).padding(.top, 4)
        }
    }
}

private let desktop = Color(red: 0.20, green: 0.27, blue: 0.42)

private struct LookPicture: View {
    let look: NoNotchLook

    var body: some View {
        ZStack(alignment: .top) {
            desktop
            Rectangle().fill(.white.opacity(0.12)).frame(height: 18)
            switch look {
            case .pill: Capsule().fill(.black).frame(width: 76, height: 13).padding(.top, 2.5)
            case .notch: UnevenRoundedRectangle(bottomLeadingRadius: 6, bottomTrailingRadius: 6, style: .continuous).fill(.black).frame(width: 76, height: 18)
            case .hidden: Image(systemName: "cursorarrow").font(.system(size: 15, weight: .semibold)).foregroundStyle(.black, .white).padding(.top, 6)
            }
        }
        .frame(height: 84)
    }
}

private struct ClosedPicture: View {
    @ObservedObject var store: NaadiStore

    var body: some View {
        ZStack(alignment: .top) {
            desktop
            Rectangle().fill(.white.opacity(0.12)).frame(height: 38)
            Group {
                if store.showWhenClosed, store.reading != nil { NaadiClosedView(store: store, notchWidth: 185, height: 38) } else { Color.clear.frame(width: 185, height: 38) }
            }
            .padding(.horizontal, 14).background(.black, in: UnevenRoundedRectangle(bottomLeadingRadius: 14, bottomTrailingRadius: 14, style: .continuous))
        }
        .frame(height: 96).clipShape(.rect(cornerRadius: 14, style: .continuous))
    }
}

// MARK: - Extras

struct ExtrasPage: View {
    let extras: [Extra]
    private static let colours: [String: NSColor] = ["music": .systemPink, "speakers": .systemBlue, "levels": .systemOrange, "battery": .systemGreen, "calendar": .systemRed, "shelf": .systemTeal, "mirror": .systemIndigo, "awake": .systemBrown]

    var body: some View {
        Section {
            NotchPreview(icons: extras.filter { $0.isOn.wrappedValue }.map(\.icon)).padding(.vertical, 4)
        } footer: { Text("All off until you want them. An extra that is off does no work.") }
        Section {
            ForEach(extras) { extra in
                HStack(spacing: 12) {
                    Badge(icon: extra.icon, colour: Color(nsColor: Self.colours[extra.id] ?? .systemGray))
                    Row2(title: extra.title, line: extra.line + (!extra.isOn.wrappedValue && extra.asks != nil ? " \(extra.asks!)." : ""))
                    Spacer(minLength: 0)
                    if extra.isOn.wrappedValue, let adjust = extra.adjust {
                        Button("Adjust \(extra.title)", systemImage: "slider.horizontal.3", action: adjust).labelStyle(.iconOnly).buttonStyle(.borderless).help("Adjust")
                    }
                    Toggle(extra.title, isOn: extra.isOn.animation(.smooth(duration: 0.3))).labelsHidden()
                }
                .padding(.vertical, 2)
            }
        }
    }
}

/// The open notch, small, with a mark for everything that is in it.
private struct NotchPreview: View {
    let icons: [String]

    var body: some View {
        ZStack(alignment: .top) {
            desktop
            VStack(spacing: 0) {
                HStack(spacing: 14) {
                    ForEach(["moon.stars.fill", "square.split.diagonal.2x2.fill", "clock.fill"], id: \.self) { Image(systemName: $0) }
                    Spacer()
                    ForEach(icons, id: \.self) { Image(systemName: $0).foregroundStyle(Color.accentColor).transition(.scale(scale: 0.2).combined(with: .opacity)) }
                }
                .font(.system(size: 13, weight: .medium)).padding(.horizontal, 24).frame(height: 40)
                HStack(spacing: 20) {
                    SmallSphere(graha: .moon, size: 58)
                    VStack(alignment: .leading, spacing: 9) {
                        Capsule().fill(.white.opacity(0.26)).frame(width: 140, height: 10)
                        Capsule().fill(.white.opacity(0.12)).frame(width: 190, height: 8)
                    }
                    Spacer()
                }
                .padding(.horizontal, 24)
                Spacer()
            }
            .frame(width: 420, height: 122).background(.black, in: UnevenRoundedRectangle(bottomLeadingRadius: 24, bottomTrailingRadius: 24, style: .continuous))
        }
        .frame(height: 150).clipShape(.rect(cornerRadius: 14, style: .continuous)).accessibilityHidden(true)
    }
}

// MARK: - The sky

struct SkyPage: View {
    @ObservedObject var store: NaadiStore

    var body: some View {
        Section {
            Picker(selection: $store.ayanamsa) {
                ForEach(Ayanamsa.allCases) { Row2(title: $0.label, line: Self.lines[$0] ?? "").tag($0) }
            } label: { EmptyView() }
            .pickerStyle(.radioGroup).labelsHidden()
        } header: { Text("Where Aries begins") } footer: {
            Text("Stars and seasons drift apart by a degree every 72 years, and schools measure the gap a little differently. If your family's almanac disagrees by a day, try its school.")
        }
        Section("Two kinds of almanac") {
            HStack(spacing: 12) { Badge(icon: "scope", colour: .blue); Row2(title: "Drik, the measured sky", line: "What this app uses. Positions as astronomers measure them now.") }
            HStack(spacing: 12) { Badge(icon: "text.book.closed.fill", colour: .brown); Row2(title: "Vakya, the memorised tables", line: "Many temples and printed sheets. Times can differ by hours.") }
        }
        Section {
            LabeledContent("Largest gap from NASA JPL") { Text("7 seconds").monospacedDigit() }
            LabeledContent("Published almanac days matched") { Text("21 of 21").monospacedDigit() }
        } header: { Text("How close it is") } footer: { Text("Checked again before each release, from sunrise to star change.") }
    }

    private static let lines: [Ayanamsa: String] = [.lahiri: "India's official choice since 1955. Start here.", .trueChitra: "Keeps the star Chitra exactly opposite the start of Aries.",
                                                   .krishnamurti: "Used by KP astrologers. A tenth of a degree from Lahiri.", .raman: "B. V. Raman's value, about a degree and a half away."]
}
