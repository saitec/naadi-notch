//
//  Studio.swift
//  NaadiUI
//
//  The room Settings lives in. Three layers and no more: a sky at the back with
//  the real Moon in it, panes of glass floating over it, and one large sheet
//  that grows out of whichever pane was pressed and shrinks back into it.
//

import NaadiKit
import SwiftUI

// MARK: - The sky

/// The same Moon on every page. It crosses the room when the page changes, so the pages feel like one place.
struct StudioSky: View {
    let page: SettingsPage
    let elongation: Double
    let light: Color
    @Environment(\.accessibilityReduceTransparency) private var solid
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let side: CGFloat = 640

    /// Where the Moon stands, in parts of the window, and how large.
    private var spot: (x: CGFloat, y: CGFloat, scale: CGFloat, dim: Double) {
        switch page {
        case .home: return (0.79, 0.31, 0.66, 1)
        case .discover: return (0.95, 0.80, 0.40, 0.4)
        case .awards: return (0.94, 0.92, 0.56, 0.5)
        case .notch: return (0.50, 1.10, 1.30, 0.7)
        case .extras: return (0.04, 0.88, 0.78, 0.7)
        case .you: return (0.90, 0.24, 0.46, 0.9)
        }
    }

    var body: some View {
        GeometryReader { geo in
            let spot = spot
            ZStack {
                Ink.page.opacity(solid ? 1 : 0.84)
                Stars(seed: 11, count: 110, size: 0.6, area: geo.size)
                Stars(seed: 29, count: 26, size: 1.0, area: geo.size)
                ZStack {
                    // Today's colour, as light falling on the haze round the Moon.
                    Circle().fill(RadialGradient(colors: [light.opacity(0.34), light.opacity(0.10), .clear], center: .center, startRadius: 0, endRadius: Self.side * 0.85))
                        .frame(width: Self.side * 1.7, height: Self.side * 1.7)
                    Sphere(elongation: elongation, stars: false).frame(width: Self.side, height: Self.side)
                }
                .opacity(spot.dim).scaleEffect(spot.scale)
                .position(x: geo.size.width * spot.x, y: geo.size.height * spot.y)
                .animation(reduceMotion ? nil : Glide.drift, value: page)
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true).ignoresSafeArea()
    }
}

/// The page fades as it nears an edge that something floats on, so words never run into the bar or the window's own buttons.
struct EdgeShade: View {
    let edge: VerticalEdge
    var body: some View {
        LinearGradient(colors: [Ink.page.opacity(0.88), .clear], startPoint: edge == .top ? .top : .bottom, endPoint: edge == .top ? .bottom : .top)
            .frame(height: edge == .top ? 56 : 120).allowsHitTesting(false).accessibilityHidden(true).ignoresSafeArea()
    }
}

// MARK: - Panes

extension View {
    /// A pane of glass over the sky. What sits on it is never glass again.
    func pane(_ padding: CGFloat = 24, presses: Bool = false) -> some View {
        modifier(SkyPane(padding: padding, presses: presses))
    }
}

private struct SkyPane: ViewModifier {
    let padding: CGFloat
    let presses: Bool
    /// Where the pointer is. A pane you can press catches a little light there.
    @State private var light: UnitPoint?
    @State private var size = CGSize(width: 1, height: 1)

    func body(content: Content) -> some View {
        let shape = RoundedRectangle.corner(Corner.large)
        content.padding(padding).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background {
                if let light {
                    Rectangle().fill(RadialGradient(colors: [Ink.raised, .clear], center: light, startRadius: 0, endRadius: 320)).clipShape(shape).transition(.opacity)
                }
            }
            .glass(shape, .pane, interactive: presses)
            .contentShape(shape)
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .onContinuousHover { phase in
                guard presses else { return }
                if case .active(let at) = phase {
                    let next = UnitPoint(x: at.x / max(size.width, 1), y: at.y / max(size.height, 1))
                    if light == nil { withAnimation(Glide.touch) { light = next } } else { light = next }
                } else { withAnimation(Glide.touch) { light = nil } }
            }
    }
}

// MARK: - The sheet that grows out of a card

/// What a card can open into.
enum Room: Equatable {
    case birth, stars, science, tour(TourStop), award(String), offer(String)

    var size: CGSize {
        switch self {
        case .birth: return CGSize(width: 600, height: 416)
        case .stars: return CGSize(width: 640, height: 640)
        case .science: return CGSize(width: 824, height: 896)
        case .tour: return CGSize(width: 896, height: 640)
        case .award: return CGSize(width: 864, height: 600)
        case .offer: return CGSize(width: 624, height: 480)
        }
    }
}

struct Unfolding: Equatable, Identifiable {
    let id = UUID()
    let room: Room
    let from: CGRect
    static func == (a: Unfolding, b: Unfolding) -> Bool { a.id == b.id }
}

private struct OpenRoomKey: EnvironmentKey { static let defaultValue: (Room, CGRect) -> Void = { _, _ in } }
extension EnvironmentValues {
    /// Opens a sheet out of the given place in the window.
    var openRoom: (Room, CGRect) -> Void {
        get { self[OpenRoomKey.self] }
        set { self[OpenRoomKey.self] = newValue }
    }
}

/// Anything that opens a room. It remembers where it sits without redrawing as the page scrolls.
struct Door<Label: View>: View {
    private final class Spot { var frame = CGRect.zero }
    let room: Room
    @ViewBuilder let label: Label
    @State private var spot = Spot()
    @Environment(\.openRoom) private var open

    var body: some View {
        Button { open(room, spot.frame) } label: { label }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Studio<EmptyView, EmptyView>.space)) } action: { spot.frame = $0 }
    }
}

/// Holds the page and the sheet over it. The page steps back and dims; the sheet comes from the card and goes home to it.
struct Studio<Page: View, Sheet: View>: View {
    static var space: String { "naadi.studio" }

    /// Pictures only: a room already open.
    var shown: Room?
    @ViewBuilder let page: Page
    @ViewBuilder let sheet: (Room, @escaping () -> Void) -> Sheet
    @State private var opening: Unfolding?
    @State private var grown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Nothing but night shows round the page when it steps back.
                Ink.page.opacity(grown ? 1 : 0).ignoresSafeArea().allowsHitTesting(false)
                page
                    .environment(\.openRoom) { room, from in
                        opening = Unfolding(room: room, from: from)
                        grown = false
                    }
                    .scaleEffect(grown && !reduceMotion ? 0.96 : 1)
                    .allowsHitTesting(!grown).accessibilityHidden(grown).environment(\.isBehind, grown)
                Color.black.opacity(grown ? 0.48 : 0).ignoresSafeArea().allowsHitTesting(grown).onTapGesture(perform: close).accessibilityHidden(true)
                if let opening {
                    let to = place(opening.room, in: geo.size)
                    ZStack(alignment: .topTrailing) {
                        sheet(opening.room, close)
                        CloseButton(act: close).padding(16)
                    }
                    .modifier(Zoom(t: grown ? 1 : 0, from: reduceMotion || opening.from.width < 1 ? to : opening.from, to: to))
                    .allowsHitTesting(grown).accessibilityElement(children: .contain).accessibilityAddTraits(.isModal)
                    .id(opening.id)
                    .onAppear { withAnimation(reduceMotion ? Glide.touch : Glide.open) { grown = true } }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .coordinateSpace(.named(Self.space))
        .onAppear { if let shown, opening == nil { (opening, grown) = (Unfolding(room: shown, from: .zero), true) } }
    }

    private func place(_ room: Room, in window: CGSize) -> CGRect {
        let size = CGSize(width: min(room.size.width, window.width - 48), height: min(room.size.height, window.height - 48))
        return CGRect(x: (window.width - size.width) / 2, y: (window.height - size.height) / 2, width: size.width, height: size.height)
    }

    private func close() {
        withAnimation(reduceMotion ? Glide.touch : Glide.close) { grown = false } completion: {
            // Another card may have been pressed on the way home.
            if !grown { opening = nil }
        }
    }
}

/// Between a card and the middle of the window. The content is laid out once, at full size, and only scaled, so nothing reflows on the way.
private struct Zoom: ViewModifier, Animatable {
    var t: Double
    let from: CGRect
    let to: CGRect
    var animatableData: Double {
        get { t }
        set { t = newValue }
    }

    func body(content: Content) -> some View {
        let mix = { (a: CGFloat, b: CGFloat) -> CGFloat in a + (b - a) * CGFloat(t) }
        let width = max(mix(from.width, to.width), 1), height = max(mix(from.height, to.height), 1)
        let shape = RoundedRectangle.corner(mix(Corner.large, Corner.sheet))
        return content
            .frame(width: to.width, height: to.height)
            .opacity(min(max((t - 0.2) / 0.5, 0), 1))
            .scaleEffect(width / max(to.width, 1), anchor: .topLeading)
            .frame(width: width, height: height, alignment: .topLeading)
            .clipShape(shape)
            .glass(shape, .sheet)
            .opacity(min(max(t * 5, 0), 1))
            .shadow(color: .black.opacity(0.48 * min(max(t, 0), 1)), radius: 32, y: 16) // drawn
            .position(x: mix(from.midX, to.midX), y: mix(from.midY, to.midY))
    }
}

private struct CloseButton: View {
    let act: () -> Void
    var body: some View {
        Button("Close", systemImage: "xmark", action: act).labelStyle(.iconOnly).buttonStyle(Quiet(round: true)).keyboardShortcut(.cancelAction).help("Close")
    }
}

/// The desktop behind every picture of a Mac: night, and a planet large and low.
struct Wallpaper: View {
    var body: some View {
        GeometryReader { geo in
            Color(red: 0.10, green: 0.13, blue: 0.22)
            Stars(seed: 5, count: 60, size: 0.5, area: geo.size)
            let side = min(geo.size.width * 0.44, 380)
            SmallSphere(graha: .saturn, size: side).position(x: geo.size.width * 0.80, y: geo.size.height + side * 0.02)
        }
        .clipped().accessibilityHidden(true)
    }
}

// MARK: - Buttons and tiles that sit on glass

/// A button on a pane or a sheet. Solid on purpose: glass on glass turns to mud.
struct Quiet: ButtonStyle {
    var main = false
    var round = false
    @Environment(\.isEnabled) private var isEnabled
    @State private var over = false

    func makeBody(configuration: Configuration) -> some View {
        QuietFace(main: main, round: round, over: over && isEnabled) { configuration.label }
            .opacity(isEnabled ? 1 : 0.4)
            .gives(configuration.isPressed, over: false, lit: over && isEnabled).animation(Glide.touch, value: over)
            .onHover { over = $0 }
    }
}

/// How that button looks. A card that is itself the button wears this and nothing presses twice.
struct QuietFace<Label: View>: View {
    var main = false
    var round = false
    var over = false
    @ViewBuilder let label: Label

    var body: some View {
        label.type(.body, .semibold).lineLimit(1)
            .padding(.horizontal, round ? 0 : 16).frame(minWidth: 32, minHeight: 32)
            .foregroundStyle(main ? Color.black : .white)
            .background(main ? Color.white.opacity(over ? 1 : 0.96) : over ? .white.opacity(0.24) : Ink.raised, in: .capsule)
            .contentShape(.capsule)
    }
}

/// A preference as something to press, the way Control Centre does it: the whole pane is the switch.
struct SwitchTile: View {
    let icon: String
    let title: String
    let line: String
    var colour = Ink.accent
    @Binding var isOn: Bool

    var body: some View {
        Button { withAnimation(Glide.quick) { isOn.toggle() } } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    Lamp(icon: icon, colour: colour, isOn: isOn)
                    Spacer(minLength: 0)
                    Text(isOn ? "On" : "Off").type(.note, .semibold).foregroundStyle(isOn ? Ink.words : Ink.soft).contentTransition(.opacity)
                }
                Spacer(minLength: 16)
                Text(title).type(.lead, .semibold).foregroundStyle(Ink.words).lineLimit(1).minimumScaleFactor(0.8)
                Text(line).type(.note).foregroundStyle(Ink.soft).lineLimit(2, reservesSpace: true).padding(.top, 4)
            }
            .multilineTextAlignment(.leading).pane(16, presses: true)
        }
        .buttonStyle(Press(card: true))
        .accessibilityRepresentation { Toggle(isOn: $isOn) { Text(title); Text(line) } }
    }
}

/// A round symbol that lights up in its own colour.
struct Lamp: View {
    let icon: String
    let colour: Color
    let isOn: Bool
    var size: CGFloat = 40

    var body: some View {
        Image(systemName: icon).type(size > 48 ? .title : size > 40 ? .heading : .lead, .semibold).foregroundStyle(isOn ? .white : Ink.soft)
            .frame(width: size, height: size)
            .background(isOn ? AnyShapeStyle(colour) : AnyShapeStyle(Ink.wash), in: Circle())
            .bloom(colour, 8, isOn ? 0.7 : 0)
    }
}

/// The large words at the head of a page.
struct PageTitle: View {
    let title: String
    let line: String
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).type(.hero, .bold).accessibilityAddTraits(.isHeader)
            Text(line).type(.lead).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: 520, alignment: .leading).padding(.top, 24).padding(.bottom, 16)
    }
}

/// The name of a pane, and what it says.
struct PaneTitle: View {
    let title: String
    var line: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).type(.heading, .bold).foregroundStyle(Ink.words)
            if let line { Text(line).type(.body).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true) }
        }
        .multilineTextAlignment(.leading)
    }
}

/// Panes come up once, one after another, and can be pressed from the first frame.
struct Settle: ViewModifier {
    let turn: Int
    @State private var here = false
    @Environment(\.naadiStill) private var still
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let done = here || still
        content.opacity(done ? 1 : 0).offset(y: done || reduceMotion ? 0 : 16)
            .onAppear { withAnimation(Glide.turn.delay([0, 0.05, 0.09, 0.12, 0.14, 0.15][min(turn, 5)])) { here = true } }
    }
}
extension View { func settles(_ turn: Int) -> some View { modifier(Settle(turn: turn)) } }
