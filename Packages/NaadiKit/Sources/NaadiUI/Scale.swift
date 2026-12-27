//
//  Scale.swift
//  NaadiUI
//
//  The measurements everything shares. Gaps, insets and heights are eights, with
//  one half step, 4, for things that belong together. Words come in ten sizes,
//  corners in four, shadows in two, and motion is `Glide`.
//  `scripts/check-design.py` fails if a file goes its own way.
//

import SwiftUI

// MARK: - Words

/// Apple's own text sizes up to 34, then three for words that are the picture.
enum Step: CGFloat {
    case caption = 11, note = 13, body = 15, lead = 17, heading = 20, title = 28, large = 34, hero = 48, giant = 64, poster = 88

    /// San Francisco already spaces small sizes. Large words are drawn a little closer.
    var tracking: CGFloat {
        switch self {
        case .caption, .note, .body, .lead: return 0
        case .heading, .title: return rawValue * -0.01
        case .large, .hero, .giant, .poster: return rawValue * -0.02
        }
    }
}

extension Font {
    static func step(_ step: Step, _ weight: Font.Weight = .regular, _ design: Font.Design = .default) -> Font { .system(size: step.rawValue, weight: weight, design: design) }
}

extension Text {
    func type(_ step: Step, _ weight: Font.Weight = .regular, _ design: Font.Design = .default) -> Text { font(.step(step, weight, design)).tracking(step.tracking) }
}

extension View {
    func type(_ step: Step, _ weight: Font.Weight = .regular, _ design: Font.Design = .default) -> some View { font(.step(step, weight, design)).tracking(step.tracking) }
}

// MARK: - Touch

extension View {
    /// How everything that can be pressed answers: a little brighter under the pointer, a little smaller under the finger.
    /// The brightness is for things that are not glass. Glass in a group ignores it, so glass is lit from inside with `lights`.
    func gives(_ pressed: Bool, over: Bool, lit: Bool? = nil, card: Bool = false) -> some View {
        background { Pressable(over: lit ?? over) }.brightness(over ? 0.08 : 0).scaleEffect(pressed ? (card ? 0.97 : 0.96) : 1)
            .animation(Glide.touch, value: pressed).animation(Glide.touch, value: over)
    }
}

extension View {
    /// Light laid on glass, under what is written on it. Goes before `glass`.
    func lights(_ over: Bool, in shape: some Shape, _ light: Color = Ink.raised) -> some View {
        background { shape.fill(light).opacity(over ? 1 : 0).animation(Glide.touch, value: over) }
    }
}

private struct BehindKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    /// Under an open sheet, or part of a picture of the app: nothing here can be pressed.
    var isBehind: Bool {
        get { self[BehindKey.self] }
        set { self[BehindKey.self] = newValue }
    }
}

/// Tells `naadi-snapshots feel` where the buttons are, so it can try each one. Does nothing in the app.
public struct Pressable: View {
    @MainActor public static var found: [UUID: CGRect] = [:]
    @MainActor public static var lit = 0
    let over: Bool
    @State private var id = UUID()
    @Environment(\.naadiStill) private var still
    @Environment(\.isBehind) private var isBehind
    @Environment(\.isEnabled) private var isEnabled

    public var body: some View {
        if still, isEnabled, !isBehind {
            GeometryReader { geo in
                Color.clear.onChange(of: geo.frame(in: .global), initial: true) { _, now in Self.found[id] = now }
            }
            .onDisappear { Self.found[id] = nil }
            .onChange(of: over) { _, now in Self.lit += now ? 1 : -1 }
        }
    }
}

/// The same for things that are touched but are not buttons: a wheel, a map, a sphere.
public struct Touchable: View {
    @MainActor public static var found: [String: CGRect] = [:]
    let name: String
    @Environment(\.naadiStill) private var still
    @Environment(\.isBehind) private var isBehind

    public var body: some View {
        if still, !isBehind {
            GeometryReader { geo in Color.clear.onChange(of: geo.frame(in: .global), initial: true) { _, now in Self.found[name] = now } }
        }
    }
}

/// For a control that brings its own look, or a card with `card: true`. One that sits on glass, like a tab, has `onGlass: true`.
public struct Press: ButtonStyle {
    var card = false
    var onGlass = false
    @Environment(\.isEnabled) private var isEnabled
    @State private var over = false

    public init(card: Bool = false, onGlass: Bool = false) { (self.card, self.onGlass) = (card, onGlass) }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label.lights(onGlass && over && isEnabled, in: Capsule(style: .circular), Ink.wash)
            .gives(configuration.isPressed, over: over && isEnabled, card: card).onHover { over = $0 }
    }
}

// MARK: - Corners

/// A corner inside another is the outer one less the gap between them.
enum Corner {
    static let small: CGFloat = 8, medium: CGFloat = 16, large: CGFloat = 24, sheet: CGFloat = 32
}

extension Shape where Self == RoundedRectangle {
    static func corner(_ radius: CGFloat) -> RoundedRectangle { RoundedRectangle(cornerRadius: radius, style: .continuous) }
}

// MARK: - Depth

extension View {
    /// Words on a wall of light: a thin dark edge that keeps white apart from bright colour.
    func reads() -> some View { shadow(color: .black.opacity(0.32), radius: 3, y: 1) }
    /// Just off the surface: a list over a field, a card in a fan.
    func lifts() -> some View { shadow(color: .black.opacity(0.32), radius: 16, y: 8) }
    /// Held well above it: a sheet, a medal in the hand.
    func floats() -> some View { shadow(color: .black.opacity(0.48), radius: 32, y: 16) }
}

// MARK: - Motion

/// One family of springs, so everything moves like one thing. Nothing bounces unless a hand threw it.
enum Glide {
    /// Answering a finger or a pointer.
    static let touch = Animation.easeOut(duration: 0.12)
    /// Switches, picks, tabs and pages.
    static let quick = Animation.spring(response: 0.28, dampingFraction: 1)
    /// One picture giving way to the next.
    static let turn = Animation.spring(response: 0.5, dampingFraction: 1)
    /// A sheet leaving its card.
    static let open = Animation.spring(response: 0.42, dampingFraction: 0.86)
    /// Going home is quicker than coming out.
    static let close = Animation.spring(response: 0.32, dampingFraction: 1)
    /// Flying the map to another town.
    static let fly = Animation.smooth(duration: 2.2)
    /// Large, slow things nothing waits for: the Moon crossing the room, a ring filling.
    static let drift = Animation.spring(response: 0.9, dampingFraction: 1)
}

extension Glide {
    /// The menu's own timing. A press lands before the next one can be made, so nothing here waits.
    /// Rows moving under the place that stays still.
    static let step = Animation.timingCurve(0.5, 1, 0.89, 1, duration: 0.167)
    /// The chosen one growing.
    static let grow = Animation.timingCurve(0.16, 1, 0.3, 1, duration: 0.167)
    /// One picture giving way to another.
    static let fade = Animation.timingCurve(0, 0.55, 0.45, 1, duration: 0.18)
    /// The light on the wall changing from one planet's to another's.
    static let wash = Animation.easeOut(duration: 0.45)
}
