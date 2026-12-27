//
//  Home.swift
//  NaadiUI
//
//  The window. The chart is a board on the left. On the right, on plain black,
//  are three places: Today, Life and You. Press a house and it rises. Press a
//  planet and the lens flies down to it. There is no separate report.
//

import NaadiKit
import SwiftUI

/// Everywhere the window can stand.
public enum Spot: Hashable, Sendable {
    case today, life, you
    case part(Int), planet(Graha), time, year, sky, cuts, together, patterns
    case birthday, numbers, notch, extras, sources

    /// The three that are always on show.
    static let places: [(Spot, String)] = [(.today, "Today"), (.life, "Life"), (.you, "You")]

    /// The place it belongs to, which is also where going back leads.
    var home: Spot {
        switch self {
        case .today, .numbers: return .today
        case .life, .part, .planet, .time, .year, .sky, .cuts, .together, .patterns: return .life
        case .you, .birthday, .notch, .extras, .sources: return .you
        }
    }

    var isPart: Bool { if case .part = self { return true }; return false }

    /// What the way back to it is called.
    var name: String {
        switch self {
        case .today: return "Today"
        case .life: return "Life"
        case .you: return "You"
        case .part(let house): return HouseName.all[house].title
        case .planet(let graha): return graha.english
        case .time: return "Your years"
        case .year: return "This birthday year"
        case .sky: return "The sky today"
        case .cuts: return "Sixteen charts"
        case .together: return "Your planets"
        case .patterns: return "Patterns"
        case .birthday: return "The day you were born"
        case .numbers: return "Your numbers"
        case .notch: return "The notch"
        case .extras: return "Extras"
        case .sources: return "Sources"
        }
    }
}

/// The chart read in depth. It takes a moment, so it is made away from the main thread.
public struct LifeRead: Sendable {
    let depth: Depth
    let anatomy: Anatomy
    let awards: [Award]

    public init(_ analysis: ChartAnalysis, today: Place, now: Date, ayanamsa: Ayanamsa) throws {
        depth = try Depth(analysis, now: now, ayanamsa: ayanamsa)
        anatomy = Anatomy(analysis, depth, now: now)
        awards = (try? Award.found(analysis, depth, today: today, now: now, ayanamsa: ayanamsa)) ?? []
    }
}

public struct HomeWindow: View {
    @ObservedObject var store: NaadiStore
    let app: AppSide
    private let shown: Room?
    /// The pages that led here. Each stays as it was left, so going back finds the same place.
    @State private var trail: [Spot]
    @State private var read: LifeRead?
    /// The house whose row the pointer is on.
    @State private var pointed: Int?
    /// Which of the sixteen charts is on the board.
    @State private var cut = 9
    @FocusState private var hasKeys: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The height of the system's toolbar. The tabs share its middle with the window's own buttons.
    private static let bar: CGFloat = 52
    private var spot: Spot { trail.last! }

    /// What this package can't know, handed in by the app around it.
    public struct AppSide {
        let notch: NotchOptions
        let extras: [Extra]
        let offers: [Offer]
        let version: String
        let quit: () -> Void
        public init(notch: NotchOptions, extras: [Extra], offers: [Offer] = [], version: String, quit: @escaping () -> Void) {
            (self.notch, self.extras, self.offers, self.version, self.quit) = (notch, extras, offers, version, quit)
        }
    }

    public init(store: NaadiStore = .shared, spot: Spot = .today, app: AppSide) { self.init(store, spot, app, nil, nil) }

    private init(_ store: NaadiStore, _ spot: Spot, _ app: AppSide, _ read: LifeRead?, _ shown: Room?) {
        (self.store, self.app, self.shown) = (store, app, shown)
        _trail = State(initialValue: Self.trail(to: spot))
        _read = State(initialValue: read)
    }

    /// Pictures only: already read, and with a sheet open. "birth", "stars", "science", "tour-0" to "tour-6", "award-" and its id, or an offer's id.
    public func showing(_ name: String? = nil, read: LifeRead? = nil) -> HomeWindow {
        var room: Room?
        if let name {
            let stop = name.hasPrefix("tour-") ? TourStop(rawValue: Int(name.dropFirst(5)) ?? 0) : nil
            room = name == "birth" ? .birth : name == "stars" ? .stars : name == "science" ? .science : stop.map { .tour($0) } ?? (name.hasPrefix("award-") ? .award(String(name.dropFirst(6))) : .offer(name))
        }
        return HomeWindow(store, spot, app, read, room)
    }

    /// Pictures only: one page's words from top to bottom, without the window.
    public func words(_ spot: Spot, read: LifeRead) -> some View {
        Words(store: store, app: app, read: read, spot: spot, cut: .constant(9), point: { _ in }, go: { _ in }).frame(width: 440).padding(40).background(.black).foregroundStyle(Ink.words).naadi(store).environment(\.openFolds, true)
    }

    public var body: some View {
        Studio(shown: shown) { page } sheet: { room, done in sheet(room, done) }
            .task(id: "\(store.birth.hashValue)\(store.ayanamsa.rawValue)\(store.place.hashValue)\(store.reading?.panchang.window.start.timeIntervalSince1970 ?? 0)") {
                guard let analysis = store.analysis, store.birth != nil, let place = store.todayPlace else { read = nil; return }
                let now = store.now, ayanamsa = store.ayanamsa
                let found = await Task.detached(priority: .userInitiated) { try? LifeRead(analysis, today: place, now: now, ayanamsa: ayanamsa) }.value
                if !Task.isCancelled { read = found }
            }
            .onChange(of: store.spot, initial: true) { _, next in
                guard let next else { return }
                store.spot = nil
                if next != spot { (pointed, hasKeys, trail) = (nil, true, Self.trail(to: next)) }
            }
            .foregroundStyle(Ink.words)
            .naadi(store)
            .preferredColorScheme(.dark)
    }

    // MARK: Moving

    private static func trail(to spot: Spot) -> [Spot] { spot == spot.home ? [spot] : [spot.home, spot] }

    /// A page already on the way here is gone back to. `instead` swaps this page for one beside it.
    private func go(_ next: Spot, instead: Bool = false) {
        guard next != spot else { return }
        (pointed, hasKeys) = (nil, true)
        if next == next.home { trail = [next] }
        else if let at = trail.firstIndex(of: next) { trail.removeSubrange((at + 1)...) }
        else if instead { trail[trail.count - 1] = next }
        else { trail.append(next) }
    }

    private func back() { if trail.count > 1 { (pointed, hasKeys) = (nil, true); trail.removeLast() } }

    private func press(_ key: KeyEquivalent) -> KeyPress.Result {
        let by = key == .rightArrow ? 1 : key == .leftArrow ? -1 : 0
        switch (key, spot) {
        case (.escape, _) where trail.count > 1: back()
        case (_, .part(let house)) where by != 0: go(.part((house + by + 12) % 12), instead: true)
        case (_, .planet(let graha)) where by != 0: go(.planet(Graha(rawValue: (graha.rawValue + by + 9) % 9)!), instead: true)
        default:
            guard by != 0, let at = Spot.places.firstIndex(where: { $0.0 == trail[0] }) else { return .ignored }
            go(Spot.places[min(max(at + by, 0), 2)].0)
        }
        return .handled
    }

    // MARK: The page

    private var page: some View {
        GeometryReader { geo in
            let wide = min(max((geo.size.width * 0.41).rounded(), 376), 520), left = geo.size.width - wide - 40
            ZStack(alignment: .topLeading) {
                Color.black.focusable().focused($hasKeys).focusEffectDisabled()
                picture.frame(width: left - 8, height: geo.size.height)
                    // A planet up close is larger than its side, so it goes dark before the words begin.
                    .overlay(alignment: .trailing) { LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing).frame(width: 96).opacity(near == nil ? 0 : 1).allowsHitTesting(false) }
                    .clipped()
                ForEach(trail, id: \.self) { one in words(one, wide, geo.size.height - Self.bar).offset(x: left - 16, y: Self.bar) }
                tabs.frame(height: Self.bar).offset(x: left - 18)
                if trail.count > 1 { wayBack.frame(width: left - 26, height: Self.bar, alignment: .trailing).transition(.opacity) }
                shortcuts
            }
            .animation(reduceMotion ? nil : Glide.fade, value: spot)
        }
        .ignoresSafeArea()
        .onKeyPress(keys: [.leftArrow, .rightArrow, .escape]) { press($0.key) }
        .onAppear { hasKeys = true }
    }

    /// One page's words. The ones behind it wait, unseen, where they were scrolled to.
    private func words(_ one: Spot, _ wide: CGFloat, _ height: CGFloat) -> some View {
        let isTop = one == spot
        return ScrollView {
            Words(store: store, app: app, read: read, spot: one, cut: $cut, point: { pointed = $0 }, go: { go($0) })
                .padding(.top, 24).padding(.bottom, 56).frame(width: wide, alignment: .leading)
                // Room for an outline to stand a little outside its picture.
                .padding(.leading, 16).padding(.trailing, 24).frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(width: wide + 56, height: height)
        // Words go out as they reach the tabs, not cut off under them. The scroll bar stays whole.
        .overlay(alignment: .top) { LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 24).padding(.trailing, 16).allowsHitTesting(false) }
        .opacity(isTop ? 1 : 0).allowsHitTesting(isTop).disabled(!isTop).accessibilityHidden(!isTop)
        .transformEnvironment(\.isBehind) { $0 = $0 || !isTop }
        .transition(.opacity)
    }

    /// The window's one piece of glass. Its first word stands on the same left edge as the words under it.
    private var tabs: some View {
        GlassTabs(Spot.places.map(\.0), picked: Binding(get: { trail[0] }, set: { go($0) }), height: 32) { Text($0.name) }
    }

    /// Beside the tabs, so it never scrolls away. It says which page it leads to, unless that is the lit tab.
    private var wayBack: some View {
        let name = trail[max(0, trail.count - 2)].name, isDeep = trail.count > 2
        return Button(action: back) {
            HStack(spacing: 8) { Image(systemName: "chevron.left").type(.note, .bold); if isDeep { Text(name).type(.body, .semibold).lineLimit(1) } }
                .foregroundStyle(Ink.words).padding(.leading, isDeep ? 8 : 0).padding(.trailing, isDeep ? 16 : 0).frame(minWidth: 32).frame(height: 32).contentShape(Capsule(style: .circular))
        }
        .buttonStyle(Press(onGlass: true)).glass(Capsule(style: .circular)).fixedSize()
        .keyboardShortcut("[", modifiers: .command).accessibilityLabel("Back to \(name)").help("Back to \(name)")
    }

    /// Command and 1, 2 or 3.
    private var shortcuts: some View {
        ForEach(Array(Spot.places.enumerated()), id: \.offset) { i, one in
            Button(one.1) { go(one.0) }.keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: .command)
        }
        .opacity(0).frame(width: 0, height: 0).allowsHitTesting(false).accessibilityHidden(true)
    }

    private var near: Graha? { if case .planet(let one) = spot { return one }; return nil }

    /// The house a page is about. Its tile stands up, so the board always answers the words.
    private func house(_ analysis: ChartAnalysis) -> Int? {
        if let pointed { return pointed }
        switch spot {
        case .part(let one): return one
        case .today: return store.reading.flatMap { $0.moonHouse(from: analysis.first) }
        case .time: return analysis.periods.first { $0.window.contains(store.now) }.map { analysis[$0.lord].house - 1 }
        case .year: return read?.depth.year.munthaHouse.map { $0 - 1 }
        case .birthday: return analysis[.moon].house - 1
        case .life: return analysis.strongest.number - 1
        case .patterns: return analysis.combinations.first?.grahas.first.map { analysis[$0].house - 1 }
        default: return nil
        }
    }

    /// Today and the sky's own page show today's sky, and the birthday year shows the sky it opened under. Everywhere else it is the sky you were born under, and the planets hop between the two.
    private func chart(_ analysis: ChartAnalysis) -> BoardChart {
        if spot == .cuts, cut != 1 { return BoardChart(analysis, cut: cut) }
        if spot == .year, let year = read?.depth.year { return BoardChart(year, else: analysis.first) }
        if spot == .today || spot == .sky, let reading = store.reading { return BoardChart(analysis, today: reading, at: store.now) }
        return BoardChart(analysis)
    }

    @ViewBuilder private var picture: some View {
        if spot == .notch {
            Fit(ideal: CGSize(width: 704, height: 480)) { NotchStage(store: store, options: app.notch, tall: 480).frame(width: 704) }.padding(.horizontal, 32)
        } else if spot == .extras {
            NotchPreview(icons: app.extras.filter { $0.isOn.wrappedValue }.map(\.icon), title: store.reading?.headline, tall: 328)
                .environment(\.birthMoon, store.reading?.panchang.elongation(at: store.now) ?? 110).padding(.horizontal, 32).frame(maxHeight: .infinity)
        } else if let analysis = store.analysis {
            Board(chart(analysis), style: store.chartStyle, picked: house(analysis), near: near,
                  press: { go(spot == .part($0) ? .life : .part($0), instead: spot.isPart) }, visit: { go(.planet($0)) }, leave: back)
        } else {
            Sphere(elongation: 70, stars: false).frame(width: 440, height: 440).frame(maxHeight: .infinity)
        }
    }

    @ViewBuilder private func sheet(_ room: Room, _ done: @escaping () -> Void) -> some View {
        switch room {
        case .birth: SheetForm(title: "Your birth details", line: "The closer the time, the closer the chart.") { BirthForm(store: store, done: done) }
        case .stars: SheetForm(title: "The sky, measured", line: "How this app reads the stars, and how close it gets.") { SkyPage(store: store) }
        case .science: ScrollView { AboutPage(store: store, version: app.version).frame(maxWidth: 640, alignment: .leading).padding(48).frame(maxWidth: .infinity) }
        case .tour(let stop): GuidedTour(stop: stop, reading: store.reading, analysis: store.analysis, now: store.now, done: done)
        case .award(let id): if let awards = read?.awards, !awards.isEmpty { AwardRoom(awards: awards, id: id, now: store.now) { next in done(); go(next) } }
        case .offer(let id): if let offer = app.offers.first(where: { $0.id == id }) { OfferRoom(offer: offer, done: done) }
        }
    }
}

extension DayReading {
    /// The part of life today's Moon is passing through, 0 to 11, counted from the chart's first house.
    func moonHouse(from first: Int) -> Int? { transits.first { $0.graha == .moon }.map { ($0.sign - first + 12) % 12 } }
}
