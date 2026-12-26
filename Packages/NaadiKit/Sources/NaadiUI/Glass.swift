//
//  Glass.swift
//  NaadiUI
//
//  Apple's Liquid Glass on macOS 26 and later, frosted material before that.
//

import SwiftUI

extension View {
    public func glass(_ shape: some Shape, tint: Color? = nil, interactive: Bool = false) -> some View {
        modifier(Pane(shape: shape, tint: tint, interactive: interactive))
    }
}

private struct Pane<Edge: Shape>: ViewModifier {
    let shape: Edge
    let tint: Color?
    let interactive: Bool
    /// A picture taken inside the process can't hold tinted glass and comes out empty, so it gets the frosted kind.
    @Environment(\.naadiStill) private var still

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *), !still {
            content.glassEffect(.regular.tint(tint).interactive(interactive), in: shape)
        } else {
            frosted(content)
        }
        #else
        frosted(content)
        #endif
    }

    private func frosted(_ content: Content) -> some View {
        content.background { shape.fill(.white.opacity(0.12)).overlay(shape.fill(tint ?? .clear)).overlay(shape.stroke(.white.opacity(0.18), lineWidth: 1)) }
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

    @ViewBuilder
    func plainGlassButton() -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) { buttonStyle(.glass) } else { buttonStyle(.bordered) }
        #else
        buttonStyle(.bordered)
        #endif
    }
}

/// The main button: tinted Liquid Glass. The system's prominent style loses its
/// colour in any window that isn't in front, and the notch never is, so the
/// glass is asked for directly.
public struct BigButton: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .semibold)).lineLimit(1).padding(.horizontal, 24).frame(minHeight: 40)
            .foregroundStyle(isEnabled ? Color.white : .white.opacity(0.4))
            .glass(Capsule(), tint: isEnabled ? Ink.accent : nil, interactive: isEnabled)
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1).animation(.spring(response: 0.3, dampingFraction: 1), value: configuration.isPressed)
    }
}

/// A round glass button for one symbol, the size of the notch's own tools.
public struct RoundButton: ButtonStyle {
    let isOn: Bool
    let size: CGFloat

    public init(isOn: Bool = false, size: CGFloat = 28) { (self.isOn, self.size) = (isOn, size) }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(.iconOnly).font(.system(size: size * 0.45, weight: .medium)).foregroundStyle(.white)
            .frame(width: size, height: size).glass(Circle(), tint: isOn ? Ink.accent : nil, interactive: true).contentShape(Circle())
            .scaleEffect(configuration.isPressed ? 0.94 : 1).animation(.spring(response: 0.3, dampingFraction: 1), value: configuration.isPressed)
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

    public init(_ values: [Value], picked: Binding<Value>, height: CGFloat = 28, @ViewBuilder item: @escaping (Value) -> Item) {
        (self.values, self.height, self.item) = (values, height, item)
        _picked = picked
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(values, id: \.self) { value in
                let on = value == picked
                Button { withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) { picked = value } } label: {
                    item(value).font(.system(size: height * 0.45, weight: .semibold)).foregroundStyle(on ? Color.white : Ink.soft)
                        .padding(.horizontal, height * 0.42).frame(minWidth: height * 1.3).frame(height: height - 4)
                        .background { if on { Capsule().fill(.white.opacity(0.2)).matchedGeometryEffect(id: "lens", in: space) } }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(2).glass(Capsule()).fixedSize()
    }
}
