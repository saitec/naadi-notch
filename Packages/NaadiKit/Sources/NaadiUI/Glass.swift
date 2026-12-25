//
//  Glass.swift
//  NaadiUI
//
//  Apple's Liquid Glass on macOS 26 and later, frosted material before that.
//

import SwiftUI

extension View {
    @ViewBuilder
    public func glass(_ shape: some Shape, tint: Color? = nil, interactive: Bool = false) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            glassEffect(.regular.tint(tint).interactive(interactive), in: shape)
        } else {
            frosted(shape, tint)
        }
        #else
        frosted(shape, tint)
        #endif
    }

    private func frosted(_ shape: some Shape, _ tint: Color?) -> some View {
        background { shape.fill(.ultraThinMaterial).overlay(shape.fill(tint ?? .clear)).overlay(shape.stroke(.white.opacity(0.18), lineWidth: 1)) }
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

    @ViewBuilder
    func plainGlassButton() -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) { buttonStyle(.glass) } else { buttonStyle(.bordered) }
        #else
        buttonStyle(.bordered)
        #endif
    }
}

/// The main button: flat colour under clear glass. The system's prominent style
/// loses its colour in any window that isn't in front, and the notch never is.
public struct BigButton: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold)).lineLimit(1).padding(.horizontal, 26).frame(minWidth: 150, minHeight: 46)
            .foregroundStyle(.white.opacity(isEnabled ? 1 : 0.4))
            .background(isEnabled ? Ink.accent : .white.opacity(0.12), in: Capsule())
            .overlay { Capsule().fill(.black.opacity(configuration.isPressed ? 0.2 : 0)) }
            .contentShape(Capsule())
            .clearGlass()
            .scaleEffect(configuration.isPressed ? 0.96 : 1).animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

extension View {
    @ViewBuilder
    fileprivate func clearGlass() -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) { glassEffect(.clear.interactive(), in: Capsule()) } else { self }
        #else
        self
        #endif
    }
}
