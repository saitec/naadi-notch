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
    case part(Int), planet(Graha), time, cuts
    case birthday, numbers, notch, extras, sources

    /// The three that are always on show.
    static let places: [(Spot, String)] = [(.today, "Today"), (.life, "Life"), (.you, "You")]

    /// The place it belongs to, which is also where going back leads.
    var home: Spot {
        switch self {
        case .today, .numbers: return .today
        case .life, .part, .planet, .time, .cuts: return .life
        case .you, .birthday, .notch, .extras, .sources: return .you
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
    @State private var spot: Spot
    @State private var read: LifeRead?
    /// The house whose row the pointer is on.
    @State private var pointed: Int?
    /// Which of the sixteen charts is on the board.
    @State private var cut = 1
    @FocusState private var hasKeys: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
        _spot = State(initialValue: spot)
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
        Words(store: store, app: app, read: read, spot: .constant(spot), cut: .constant(9), point: { _ in }).frame(width: 440).padding(40).background(.black).foregroundStyle(Ink.words).naadi(store).environment(\.openFolds, true)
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
                go(next)
            }
            .foregroundStyle(Ink.words)
            .naadi(store)
            .preferredColorScheme(.dark)
    }

    // MARK: Moving

    private func go(_ next: Spot) {
        guard next != spot else { return }
        (pointed, hasKeys) = (nil, true)
        if next != .cuts { cut = 1 }
        spot = next
    }

    private func press(_ key: KeyEquivalent) -> KeyPress.Result {
        let by = key == .rightArrow ? 1 : key == .leftArrow ? -1 : 0
        switch (key, spot) {
        case (.escape, _) where spot != spot.home: go(spot.home)
        case (_, .part(let house)) where by != 0: go(.part((house + by + 12) % 12))
        case (_, .planet(let graha)) where by != 0: go(.planet(Graha(rawValue: (graha.rawValue + by + 9) % 9)!))
        default:
            guard by != 0, let at = Spot.places.firstIndex(where: { $0.0 == spot.home }) else { return .ignored }
            go(Spot.places[min(max(at + by, 0), 2)].0)
        }
        return .handled
    }

    // MARK: The page

    private var page: some View {
        GeometryReader { geo in
            let wide = min(max((geo.size.width * 0.41).rounded(), 376), 520), left = geo.size.width - wide - 40
            ZStack(alignment: .topLeading) {
                Color.black
                picture.frame(width: left - 8, height: geo.size.height)
                    // A planet up close is larger than its side, so it goes dark before the words begin.
                    .overlay(alignment: .trailing) { LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing).frame(width: 96).allowsHitTesting(false) }
                    .clipped()
                ScrollView {
                    Words(store: store, app: app, read: read, spot: Binding(get: { spot }, set: { go($0) }), cut: $cut, point: { pointed = $0 })
                        .padding(.top, 32).padding(.bottom, 56).frame(width: wide, alignment: .leading)
                }
                .id(spot).transition(.opacity).scrollIndicators(.never)
                .frame(width: wide + 40, height: geo.size.height - 80, alignment: .leading).offset(x: left, y: 80)
                PlaceTabs(home: spot.home) { go($0) }.frame(width: wide).offset(x: left, y: 32)
            }
            .animation(reduceMotion ? nil : Glide.fade, value: spot)
        }
        .ignoresSafeArea()
        .focusable().focused($hasKeys).focusEffectDisabled()
        .onKeyPress(keys: [.leftArrow, .rightArrow, .escape]) { press($0.key) }
        .onAppear { hasKeys = true }
    }

    @ViewBuilder private var picture: some View {
        if spot == .notch {
            Fit(ideal: CGSize(width: 704, height: 248)) { NotchStage(store: store, options: app.notch).frame(width: 704) }.padding(.horizontal, 32)
        } else if spot == .extras {
            NotchPreview(icons: app.extras.filter { $0.isOn.wrappedValue }.map(\.icon)).frame(width: 480).frame(maxHeight: .infinity)
        } else if let analysis = store.analysis {
            let house: Int? = { if case .part(let one) = spot { return one }; return pointed }()
            let near: Graha? = { if case .planet(let one) = spot { return one }; return nil }()
            Board(cut == 1 ? BoardChart(analysis) : BoardChart(analysis, cut: cut), style: store.chartStyle, picked: house, near: near,
                  press: { go(spot == .part($0) ? .life : .part($0)) }, visit: { go(.planet($0)) }, leave: { go(.life) })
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

/// Three names, on the same left edge as the words under them. A line marks the one you are in.
private struct PlaceTabs: View {
    let home: Spot
    let go: (Spot) -> Void
    @Namespace private var line
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 32) {
            ForEach(Array(Spot.places.enumerated()), id: \.offset) { i, one in
                let on = one.0 == home
                Button { go(one.0) } label: {
                    Text(one.1).type(.lead, .semibold).foregroundStyle(on ? Ink.words : Ink.soft).frame(height: 40).contentShape(Rectangle())
                }
                .buttonStyle(Press()).keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: .command)
                .overlay(alignment: .bottom) { if on { Rectangle().fill(.white).frame(height: 2).matchedGeometryEffect(id: "line", in: line) } }
                .accessibilityAddTraits(on ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
        .overlay(alignment: .bottom) { Rectangle().fill(Ink.raised).frame(height: 1).allowsHitTesting(false) }
        .animation(reduceMotion ? nil : Glide.quick, value: home)
    }
}
