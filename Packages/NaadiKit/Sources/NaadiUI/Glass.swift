//
//  Glass.swift
//  NaadiUI
//
//  Apple's Liquid Glass on macOS 26 and later, frosted material before that.
//

import SwiftUI

/// How heavy a piece of glass is. Larger glass is thicker and darker, so there is always something to read on.
public enum GlassWeight {
    /// A button or a row of tabs. A pane that holds other things. A bar with the page passing under it. A sheet over everything.
    case control, pane, bar, sheet

    /// Darkness added to Apple's glass.
    var tint: Color? { self == .control ? nil : .black.opacity(self == .sheet ? 0.64 : 0.40) }
    /// The same, over the frosted material that stands in for it before macOS 26.
    var frost: Double { [.control: 0.16, .pane: 0.64, .bar: 0.64, .sheet: 0.80][self]! }
}

extension View {
    public func glass(_ shape: some InsettableShape, _ weight: GlassWeight = .control, tint: Color? = nil, interactive: Bool = false) -> some View {
        modifier(Pane(shape: shape, weight: weight, tint: tint, interactive: interactive))
    }
}

private struct Pane<Edge: InsettableShape>: ViewModifier {
    let shape: Edge
    let weight: GlassWeight
    let tint: Color?
    let interactive: Bool
    /// A picture taken inside the process can't hold tinted glass and comes out empty, so it gets the frosted kind.
    @Environment(\.naadiStill) private var still
    @Environment(\.accessibilityReduceTransparency) private var solid
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        surface(content).overlay { if contrast == .increased { shape.strokeBorder(.white.opacity(0.64), lineWidth: 1).allowsHitTesting(false) } }
    }

    @ViewBuilder private func surface(_ content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *), !still, !solid {
            content.glassEffect(.regular.tint(tint ?? weight.tint).interactive(interactive), in: shape)
        } else { frosted(content) }
        #else
        frosted(content)
        #endif
    }

    /// Before macOS 26: frost, and a rim lit from the Moon's side.
    private func frosted(_ content: Content) -> some View {
        content.background {
            if !still, !solid { shape.fill(.ultraThinMaterial) }
            if weight == .control, !solid { shape.fill(Ink.raised) } else { shape.fill(Ink.slab.opacity(solid ? 1 : still ? (weight == .sheet ? 1 : max(weight.frost, 0.80)) : weight.frost)) }
            if let tint { shape.fill(tint) }
            shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.32), .white.opacity(0.08)], startPoint: .topTrailing, endPoint: .bottomLeading), lineWidth: 1)
        }
    }
}

/// Glass shapes near each other share one pass and melt together.
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 8
    @ViewBuilder let content: Content

    var body: some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
        #else
        content
        #endif
    }
}

/// The notch is never the front window, and system controls turn grey there.
/// This tells everything inside that it is active, so colours stay.
struct AlwaysActive<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        if #available(macOS 15.0, *) {
            content.environment(\.appearsActive, true).environment(\.controlActiveState, .key)
        } else {
            content.environment(\.controlActiveState, .key)
        }
    }
}

extension View {
    public func alwaysActive() -> some View { AlwaysActive { self } }

    /// The one button a page is for.
    @ViewBuilder
    public func mainGlassButton() -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) { buttonStyle(.glassProminent) } else { buttonStyle(.borderedProminent) }
        #else
        buttonStyle(.borderedProminent)
        #endif
    }

}

/// The main button: tinted Liquid Glass. The system's prominent style loses its
/// colour in any window that isn't in front, and the notch never is, so the
/// glass is asked for directly.
public struct BigButton: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @State private var over = false

    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .type(.body, .semibold).lineLimit(1).padding(.horizontal, 24).frame(minHeight: 40)
            .foregroundStyle(isEnabled ? Color.white : .white.opacity(0.32))
            .lights(over && isEnabled, in: Capsule(style: .circular))
            .glass(Capsule(style: .circular), tint: isEnabled ? Ink.accent : nil, interactive: isEnabled)
            .contentShape(Capsule(style: .circular))
            .gives(configuration.isPressed, over: false, lit: over && isEnabled).onHover { over = $0 }
    }
}

/// A round glass button for one symbol, the size of the notch's own tools.
public struct RoundButton: ButtonStyle {
    let isOn: Bool
    let size: CGFloat
    @Environment(\.isEnabled) private var isEnabled
    @State private var over = false

    public init(isOn: Bool = false, size: CGFloat = 24) { (self.isOn, self.size) = (isOn, size) }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(.iconOnly).type(size > 32 ? .body : .note, .medium).foregroundStyle(.white)
            .frame(width: size, height: size).lights(over && isEnabled, in: Circle()).glass(Circle(), tint: isOn ? Ink.accent : nil, interactive: true).contentShape(Circle())
            .gives(configuration.isPressed, over: false, lit: over && isEnabled).onHover { over = $0 }
    }
}

/// A small glass button with a word or two, as tall as the tabs beside it.
struct Pill: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @State private var over = false

    func makeBody(configuration: Configuration) -> some View {
        let shape = Capsule(style: .circular)
        configuration.label
            .padding(.horizontal, 16).frame(height: 24).lights(over && isEnabled, in: shape).glass(shape, interactive: true).contentShape(shape)
            .gives(configuration.isPressed, over: false, lit: over && isEnabled).onHover { over = $0 }
    }
}

/// A row of choices in one piece of glass, with a lit lens that slides to the
/// chosen one. The system's segmented control falls back to its old look in a
/// panel that is never the front window, which is where the notch lives.
public struct GlassTabs<Value: Hashable, Item: View>: View {
    let values: [Value]
    @Binding var picked: Value
    let height: CGFloat
    let item: (Value) -> Item
    @Namespace private var space

    public init(_ values: [Value], picked: Binding<Value>, height: CGFloat = 24, @ViewBuilder item: @escaping (Value) -> Item) {
        (self.values, self.height, self.item) = (values, height, item)
        _picked = picked
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(values, id: \.self) { value in
                let on = value == picked
                Button { withAnimation(Glide.quick) { picked = value } } label: {
                    item(value).type(height > 24 ? .body : .note, .semibold).foregroundStyle(on ? Color.white : Ink.soft)
                        .padding(.horizontal, height > 24 ? 16 : 8).frame(minWidth: 40).frame(height: height - 4)
                        .background { if on { Capsule(style: .circular).fill(.white.opacity(0.24)).matchedGeometryEffect(id: "lens", in: space) } }
                        .contentShape(Capsule(style: .circular))
                }
                .buttonStyle(Press(onGlass: true)).accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(2).glass(Capsule(style: .circular)).fixedSize()
    }
}
