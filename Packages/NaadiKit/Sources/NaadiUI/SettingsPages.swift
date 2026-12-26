//
//  SettingsPages.swift
//  NaadiUI
//
//  The window everything opens into, and the pieces its pictures are made of. What
//  each preference changes is on show. The app around it hands
//  in the parts this package can't know: which screens are plugged in, and which
//  extras it has.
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
    /// Filled edge to edge by its own wall of light. Nothing shows through, so nothing behind has to be blurred.
    @MainActor public func dressForSettings(_ root: some View) {
        let host = NSHostingView(rootView: root)
        host.sceneBridgingOptions = [.title, .toolbars]
        host.sizingOptions = []
        contentView = host
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        toolbarStyle = .unified
        isMovableByWindowBackground = false
        backgroundColor = NSColor(Ink.page)
        isOpaque = true
    }
}

public enum SettingsPage: Int, CaseIterable, Identifiable, Sendable {
    case home, planets, report, awards, discover, notch, extras, you
    public var id: Int { rawValue }
    var title: String { ["Today", "Your chart", "Report", "Awards", "Explore", "The notch", "Extras", "You"][rawValue] }
    var icon: String { ["moon.stars.fill", "circle.hexagongrid.fill", "book.pages.fill", "medal.fill", "safari.fill", "macbook", "square.grid.2x2.fill", "person.crop.circle.fill"][rawValue] }
}

/// Eight places in one menu.
public struct SettingsPages: View {
    @ObservedObject var store: NaadiStore
    let notch: NotchOptions
    let extras: [Extra]
    let offers: [Offer]
    let version: String
    let openReport: () -> Void
    let quit: () -> Void
    private let shown: Room?
    @State private var page: SettingsPage
    @State var awards: [Award] = []
    /// The chart read in depth, for what each planet is said to mean.
    @State var depth: Depth?
    @State var noteRefused = false

    public init(store: NaadiStore = .shared, page: SettingsPage = .home, notch: NotchOptions, extras: [Extra], offers: [Offer] = [], version: String, openReport: @escaping () -> Void, quit: @escaping () -> Void) {
        self.init(store: store, page: page, notch: notch, extras: extras, offers: offers, version: version, shown: nil, openReport: openReport, quit: quit)
    }

    private init(store: NaadiStore, page: SettingsPage, notch: NotchOptions, extras: [Extra], offers: [Offer], version: String, shown: Room?, openReport: @escaping () -> Void, quit: @escaping () -> Void) {
        self.store = store
        (self.notch, self.extras, self.offers, self.version, self.shown, self.openReport, self.quit) = (notch, extras, offers, version, shown, openReport, quit)
        _page = State(initialValue: page)
    }

    /// Pictures only: the same window with a sheet already open. "birth", "stars", "science", "tour-0" to "tour-6", "award-" and its id, or an offer's id.
    public func showing(_ name: String) -> SettingsPages {
        let stop = name.hasPrefix("tour-") ? TourStop(rawValue: Int(name.dropFirst(5)) ?? 0) : nil
        let room: Room = name == "birth" ? .birth : name == "stars" ? .stars : name == "science" ? .science : stop.map { .tour($0) } ?? (name.hasPrefix("award-") ? .award(String(name.dropFirst(6))) : .offer(name))
        return SettingsPages(store: store, page: page, notch: notch, extras: extras, offers: offers, version: version, shown: room, openReport: openReport, quit: quit)
    }

    public var body: some View {
        Studio(shown: shown) {
            Gallery(page: $page, light: store.reading?.panchang.lord ?? .moon, items: items).ignoresSafeArea()
        } sheet: { room, done in
            sheet(room, done)
        }
        .task(id: "\(store.birth.hashValue)\(store.ayanamsa.rawValue)\(store.place.hashValue)\(store.reading?.panchang.window.start.timeIntervalSince1970 ?? 0)") {
            guard let analysis = store.analysis, store.birth != nil, let place = store.todayPlace else { (awards, depth) = ([], nil); return }
            let now = store.now, ayanamsa = store.ayanamsa
            let found = await Task.detached(priority: .userInitiated) { () -> (Depth, [Award])? in
                guard let depth = try? Depth(analysis, now: now, ayanamsa: ayanamsa) else { return nil }
                return (depth, (try? Award.found(analysis, depth, today: place, now: now, ayanamsa: ayanamsa)) ?? [])
            }.value
            if !Task.isCancelled { (depth, awards) = (found?.0, found?.1 ?? []) }
        }
        .foregroundStyle(Ink.words)
        .naadi(store)
        .preferredColorScheme(.dark)
    }

    func read(_ chapter: ReportChapter) {
        store.chapter = chapter
        openReport()
    }

    @ViewBuilder private func sheet(_ room: Room, _ done: @escaping () -> Void) -> some View {
        switch room {
        case .birth: SheetForm(title: "Your birth details", line: "The closer the time, the closer the chart.") { BirthForm(store: store, done: done) }
        case .stars: SheetForm(title: "The sky, measured", line: "How this app reads the stars, and how close it gets.") { SkyPage(store: store) }
        case .science: ScrollView { AboutPage(store: store, version: version).frame(maxWidth: 640, alignment: .leading).padding(48).frame(maxWidth: .infinity) }
        case .tour(let stop): GuidedTour(stop: stop, reading: store.reading, analysis: store.analysis, now: store.now, done: done)
        case .award(let id): if !awards.isEmpty { AwardRoom(awards: awards, id: id, now: store.now, read: read) }
        case .offer(let id): if let offer = offers.first(where: { $0.id == id }) { OfferRoom(offer: offer, done: done) }
        }
    }
}

/// A form on a sheet, under a large title.
private struct SheetForm<Content: View>: View {
    let title: String
    let line: String
    @ViewBuilder let content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).type(.large, .bold).accessibilityAddTraits(.isHeader)
                Text(line).type(.lead).foregroundStyle(Ink.soft)
            }
            .padding(.horizontal, 32).padding(.top, 32).padding(.bottom, 8)
            Form { content }.formStyle(.grouped).toggleStyle(.switch).scrollContentBackground(.hidden).padding(.horizontal, 8)
        }
    }
}

// MARK: - Pieces

/// A picture to press. The chosen one has a white line round it.
struct Pick<Picture: View>: View {
    let title: String
    var line: String?
    let picked: Bool
    let act: () -> Void
    @ViewBuilder let picture: Picture

    var body: some View {
        Button { withAnimation(Glide.quick) { act() } } label: {
            VStack(spacing: 8) {
                picture.frame(maxWidth: .infinity)
                    .clipShape(.rect(cornerRadius: 16, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: 16, style: .continuous).inset(by: -4).strokeBorder(.white.opacity(picked ? 1 : 0), lineWidth: 2.5) }
                VStack(spacing: 4) {
                    Text(title).type(.body, .semibold).foregroundStyle(.white.opacity(picked ? 1 : 0.8))
                    if let line { Text(line).type(.note).foregroundStyle(Ink.soft).lineLimit(1).minimumScaleFactor(0.7) }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(Press(card: true)).accessibilityAddTraits(picked ? .isSelected : [])
    }
}

/// A symbol on its own colour, as beside every row of System Settings.
struct Badge: View {
    let icon: String
    let colour: Color
    var body: some View {
        Image(systemName: icon).type(.body, .medium).foregroundStyle(.white)
            .frame(width: 32, height: 32).background(colour, in: .rect(cornerRadius: 8, style: .continuous))
    }
}

struct Row2: View {
    let title: String
    let line: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
            Text(line).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Birth details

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
        } footer: {
            HStack(spacing: 8) {
                Label("Stays on this Mac", systemImage: "lock.fill")
                Spacer()
                if store.birth != nil { Button("Cancel", action: done).buttonStyle(Quiet()) }
                Button(store.birth == nil ? "Cast my chart" : "Save") { store.birth = draft; done() }.buttonStyle(Quiet(main: true)).keyboardShortcut(.defaultAction).disabled(draft == nil)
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

/// The top of a Mac with the real notch in it, obeying every setting on the page. Point at it and it opens.
struct NotchStage: View {
    @ObservedObject var store: NaadiStore
    let options: NotchOptions
    @State private var open = false
    @State private var near = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var screen: ScreenInfo? { options.screens.first { $0.id == options.screen.wrappedValue } ?? options.screens.first }
    /// 0 for a real or drawn notch, which hangs from the edge.
    private var isPill: Bool { screen?.hasNotch == false && options.look.wrappedValue == .pill }
    private var isHidden: Bool { screen?.hasNotch == false && options.look.wrappedValue == .hidden && !near && !open }

    var body: some View {
        let bar: CGFloat = 32, reading = store.reading ?? NotchTour.example
        ZStack(alignment: .top) {
            Wallpaper()
            Rectangle().fill(Ink.wash).frame(height: bar)
            HStack(spacing: 16) {
                Image(systemName: "apple.logo"); Text("Finder").fontWeight(.bold); Text("File"); Text("Edit")
                Spacer()
                if options.inMenuBar.wrappedValue { Image(systemName: "moon.fill").transition(.opacity.combined(with: .scale(scale: 0.8))) }
                Image(systemName: "wifi"); Image(systemName: "battery.75percent"); Text("9:30")
            }
            .type(.note).foregroundStyle(.white.opacity(0.8)).padding(.horizontal, 16).frame(height: bar)
            VStack(spacing: 0) {
                if open, let reading {
                    TodayPage(reading: reading, now: store.reading == nil ? NotchTour.morning : store.now).frame(width: 576, height: 136).padding(.top, 40).transition(.opacity)
                } else if store.showWhenClosed, store.reading != nil {
                    NaadiClosedView(store: store, notchWidth: isPill ? 112 : 168, height: isPill ? 24 : bar).fixedSize().transition(.opacity)
                }
            }
            .frame(minWidth: open ? 640 : 168).frame(height: open ? 200 : isPill ? 24 : bar, alignment: .top).padding(.horizontal, open ? 0 : 8)
            .background(.black, in: outline)
            .clipShape(outline).contentShape(outline)
            .offset(y: isPill && !open ? 4 : isHidden ? -bar : 0)
            .onTapGesture { move(!open) }.background { Touchable(name: "preview") }
            Text(open ? "Move away and it closes." : options.opensOnHover.wrappedValue ? "Point at the notch." : "Click the notch.")
                .type(.heading, .semibold).foregroundStyle(.white.opacity(0.8)).contentTransition(.opacity).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading).padding(24)
        }
        .foregroundStyle(Ink.words).frame(height: 248)
        .clipShape(.rect(cornerRadius: 24, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Ink.raised, lineWidth: 1) }
        .onContinuousHover { phase in
            guard case .active(let at) = phase else { return near = false }
            // The notch when closed, the whole panel when open, as in the real one.
            near = at.y < (open ? 208 : 40)
        }
        .animation(reduceMotion ? nil : Glide.quick, value: isHidden).animation(Glide.quick, value: options.look.wrappedValue).animation(Glide.quick, value: store.showWhenClosed).animation(Glide.quick, value: options.inMenuBar.wrappedValue)
        .task(id: near) {
            if near {
                guard options.opensOnHover.wrappedValue, (try? await Task.sleep(for: .seconds(options.delay.wrappedValue))) != nil else { return }
                move(true)
            } else if open { move(false) }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("A preview of the notch on \(screen?.name ?? "this Mac")").accessibilityAddTraits(.isButton).accessibilityAction { move(!open) }
    }

    private var outline: UnevenRoundedRectangle {
        let low: CGFloat = open ? 24 : isPill ? 12 : 8, top: CGFloat = isPill && !open ? 12 : 0
        return UnevenRoundedRectangle(topLeadingRadius: top, bottomLeadingRadius: low, bottomTrailingRadius: low, topTrailingRadius: top, style: .continuous)
    }

    private func move(_ to: Bool) { withAnimation(reduceMotion ? Glide.touch : to ? Glide.open : Glide.close) { open = to } }
}

/// The screens as they stand on the desk. Press one.
struct ScreenMap: View {
    let options: NotchOptions

    var body: some View {
        let all = options.screens.map(\.frame).reduce(CGRect.null) { $0.union($1) }
        let scale = min(380 / max(all.width, 1), 150 / max(all.height, 1))
        ZStack {
            ForEach(options.screens) { screen in
                let on = options.everywhere.wrappedValue || options.screen.wrappedValue == screen.id
                Button { withAnimation(Glide.quick) { options.everywhere.wrappedValue = false; options.screen.wrappedValue = screen.id } } label: {
                    RoundedRectangle(cornerRadius: 8, style: .continuous).fill(on ? Ink.accent.opacity(0.32) : Ink.raised)
                        .overlay { RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(on ? Ink.accent : Ink.raised, lineWidth: 2) }
                        .overlay(alignment: .top) { mark(screen, on) }
                        .overlay {
                            VStack(spacing: 4) {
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
            UnevenRoundedRectangle(bottomLeadingRadius: 4, bottomTrailingRadius: 4).fill(on ? Ink.accent : .white.opacity(0.24)).frame(width: 32, height: 8)
        } else if options.look.wrappedValue == .pill {
            Capsule().fill(on ? Ink.accent : .white.opacity(0.24)).frame(width: 32, height: 8).padding(.top, 4)
        }
    }
}

private let desktop = Color(red: 0.20, green: 0.27, blue: 0.42)

struct LookPicture: View {
    let look: NoNotchLook

    var body: some View {
        ZStack(alignment: .top) {
            desktop
            Rectangle().fill(Ink.raised).frame(height: 16)
            switch look {
            case .pill: Capsule().fill(.black).frame(width: 80, height: 16).padding(.top, 4)
            case .notch: UnevenRoundedRectangle(bottomLeadingRadius: 8, bottomTrailingRadius: 8, style: .continuous).fill(.black).frame(width: 80, height: 16)
            case .hidden: Image(systemName: "cursorarrow").type(.body, .semibold).foregroundStyle(.black, .white).padding(.top, 8)
            }
        }
        .frame(height: 88)
    }
}

// MARK: - Extras

/// The open notch, small, with a mark for everything that is in it.
struct NotchPreview: View {
    let icons: [String]
    var scale: CGFloat = 1

    var body: some View {
        ZStack(alignment: .top) {
            Color.clear
            VStack(spacing: 0) {
                HStack(spacing: 16) {
                    ForEach(["moon.stars.fill", "square.split.diagonal.2x2.fill", "clock.fill"], id: \.self) { Image(systemName: $0) }
                    Spacer()
                    ForEach(icons, id: \.self) { Image(systemName: $0).foregroundStyle(Ink.accent).transition(.scale(scale: 0.8).combined(with: .opacity)) }
                }
                .type(.note, .medium).padding(.horizontal, 24).frame(height: 40)
                HStack(spacing: 24) {
                    SmallSphere(graha: .moon, size: 56)
                    VStack(alignment: .leading, spacing: 8) {
                        Capsule().fill(.white.opacity(0.24)).frame(width: 144, height: 10)
                        Capsule().fill(Ink.raised).frame(width: 192, height: 8)
                    }
                    Spacer()
                }
                .padding(.horizontal, 24)
                Spacer()
            }
            .frame(width: 424, height: 120).background(.black, in: UnevenRoundedRectangle(bottomLeadingRadius: 24, bottomTrailingRadius: 24, style: .continuous))
        }
        .scaleEffect(scale, anchor: .top).frame(maxWidth: .infinity).frame(height: 152 * scale).background { Wallpaper() }
        .clipShape(.rect(cornerRadius: 24, style: .continuous)).accessibilityHidden(true)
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
            HStack(spacing: 16) { Badge(icon: "scope", colour: .blue); Row2(title: "Drik, the measured sky", line: "What this app uses. Positions as astronomers measure them now.") }
            HStack(spacing: 16) { Badge(icon: "text.book.closed.fill", colour: .brown); Row2(title: "Vakya, the memorised tables", line: "Many temples and printed sheets. Times can differ by hours.") }
        }
        Section {
            LabeledContent("Largest gap from NASA JPL") { Text("7 seconds").monospacedDigit() }
            LabeledContent("Published almanac days matched") { Text("21 of 21").monospacedDigit() }
        } header: { Text("How close it is") } footer: { Text("Checked again before each release, from sunrise to star change.") }
    }

    private static let lines: [Ayanamsa: String] = [.lahiri: "India's official choice since 1955. Start here.", .trueChitra: "Keeps the star Chitra exactly opposite the start of Aries.",
                                                   .krishnamurti: "Used by KP astrologers. A tenth of a degree from Lahiri.", .raman: "B. V. Raman's value, about a degree and a half away."]
}
