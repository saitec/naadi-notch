//
//  CrossBar.swift
//  NaadiUI
//
//  The one menu, in the notch and in the window: places across, things down.
//  The place you look at never moves. One piece of glass stays put and the
//  rows slide beneath it, so only positions, sizes and opacities ever change.
//

import AppKit
import NaadiKit
import SwiftUI

// MARK: - What a row is

struct BarItem: Identifiable {
    enum Face { case symbol(String), planet(Graha), moon(Double), medal(Award) }
    enum Act { case none, run(String, () -> Void), room(String, Room), flip(Binding<Bool>) }

    let id: String
    let face: Face
    let title: String
    let line: String
    /// Whose light falls on the wall while this is chosen. None keeps the day's.
    let tint: Graha?
    let act: Act
    /// Rows that share one picture, which then changes in place.
    let group: String?
    let stage: () -> AnyView

    init<Stage: View>(_ id: String, _ face: Face, _ title: String, _ line: String = "", tint: Graha? = nil, act: Act = .none, group: String? = nil, @ViewBuilder stage: @escaping () -> Stage) {
        (self.id, self.face, self.title, self.line, self.tint, self.act, self.group) = (id, face, title, line, tint, act, group)
        self.stage = { AnyView(stage()) }
    }

    var isOn: Bool? {
        if case .flip(let on) = act { return on.wrappedValue }
        return nil
    }
}

/// How far apart things are. The notch has the same menu, closer together.
struct BarSize {
    /// From one resting row to the next, and from the chosen row to the first on either side.
    let row: CGFloat, above: CGFloat, below: CGFloat
    let pill: CGSize
    let face: CGFloat
    let title: Step, line: Step
    let lines: Int

    static let window = BarSize(row: 48, above: 160, below: 80, pill: CGSize(width: 72, height: 48), face: 32, title: .heading, line: .body, lines: 2)
    static let notch = BarSize(row: 40, above: 44, below: 44, pill: CGSize(width: 56, height: 40), face: 28, title: .lead, line: .note, lines: 1)
}

// MARK: - The glass

/// Where the eye rests. It never moves.
struct FocusPill: View {
    @Environment(\.naadiStill) private var still

    var body: some View {
        let shape = Capsule(style: .continuous)
        Group { if still { shape.fill(.white.opacity(0.16)) } else { Color.clear.glass(shape) } }
            // Light caught on the rim, brightest where it comes in and where it leaves.
            .overlay {
                shape.strokeBorder(LinearGradient(stops: [.init(color: .white.opacity(0.96), location: 0), .init(color: .white.opacity(0.16), location: 0.35), .init(color: .white.opacity(0.08), location: 0.65), .init(color: .white.opacity(0.64), location: 1)],
                                                  startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
            }
            .lifts().allowsHitTesting(false).accessibilityHidden(true)
    }
}

// MARK: - Down

struct BarColumn: View {
    let items: [BarItem]
    let at: Int
    let size: BarSize
    /// The middle of the chosen row.
    let slot: CGFloat
    let height: CGFloat
    let press: (Int) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func middle(_ i: Int) -> CGFloat {
        i == at ? slot : i < at ? slot - size.above - CGFloat(at - i - 1) * size.row : slot + size.below + CGFloat(i - at - 1) * size.row
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear.allowsHitTesting(false)
            // Only the rows there is room for are ever made.
            ForEach(items.indices.filter { middle($0) >= 24 && middle($0) <= height - 8 }, id: \.self) { i in
                row(i).offset(y: middle(i) - tall(i) / 2).animation(reduceMotion ? nil : Glide.step, value: at)
            }
        }
        .frame(height: height, alignment: .topLeading)
        .accessibilityElement(children: .contain)
    }

    private func tall(_ i: Int) -> CGFloat { i == at ? max(size.below, size.row) : size.row - 4 }

    private func row(_ i: Int) -> some View {
        let item = items[i], on = i == at
        return Button { press(i) } label: {
            HStack(spacing: 16) {
                BarFace(face: item.face, size: size.face).scaleEffect(on ? 1 : 0.8).frame(width: size.pill.width)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(item.title).type(size.title, on ? .bold : .semibold).lineLimit(1).minimumScaleFactor(0.7).reads().bloom(.white, 8, on ? 0.4 : 0)
                        if let isOn = item.isOn {
                            Text(isOn ? "On" : "Off").type(.note, .semibold).foregroundStyle(.white.opacity(isOn ? 0.96 : 0.64)).padding(.horizontal, 8).frame(height: 24)
                                .background(.white.opacity(isOn ? 0.24 : 0.08), in: .capsule)
                        }
                    }
                    if on, !item.line.isEmpty {
                        Rectangle().fill(LinearGradient(colors: [.white.opacity(0.64), .white.opacity(0)], startPoint: .leading, endPoint: .trailing)).frame(height: 1)
                        Text(item.line).type(size.line, .medium).foregroundStyle(.white.opacity(0.96)).reads().lineLimit(size.lines).minimumScaleFactor(0.8).multilineTextAlignment(.leading)
                    }
                }
                .scaleEffect(on ? 1 : 0.88, anchor: .leading)
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white).opacity(on ? 1 : max(0.92 - 0.06 * Double(abs(i - at)), 0.56))
            .frame(height: tall(i)).contentShape(Rectangle())
            .animation(reduceMotion ? nil : Glide.grow, value: on)
        }
        .buttonStyle(Press(card: true)).id(item.id)
        .accessibilityLabel(item.isOn == nil ? item.title : "\(item.title), \(item.isOn! ? "on" : "off")").accessibilityHint(item.line).accessibilityAddTraits(on ? .isSelected : [])
    }
}

struct BarFace: View {
    let face: BarItem.Face
    let size: CGFloat
    var body: some View {
        switch face {
        case .symbol(let name): Image(systemName: name).type(size > 28 ? .heading : .lead, .semibold).frame(width: size, height: size)
        case .planet(let graha): SmallSphere(graha: graha, size: size).frame(width: size, height: size)
        case .moon(let elongation): SmallSphere(graha: .moon, elongation: elongation, size: size)
        case .medal(let award): SmallMedal(award: award, size: size + 8).frame(width: size, height: size)
        }
    }
}

// MARK: - Across

struct BarRow: View {
    @Binding var page: SettingsPage
    /// Where the chosen one stands.
    let anchor: CGFloat
    static let step: CGFloat = 96
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear.allowsHitTesting(false)
            ForEach(SettingsPage.allCases) { one in
                let on = one == page
                Button { page = one } label: {
                    VStack(spacing: 8) {
                        Image(systemName: one.icon).type(.title, .semibold).frame(width: 48, height: 40).scaleEffect(on ? 1.12 : 0.8).bloom(.white, 12, on ? 0.9 : 0)
                        Text(one.title).type(.note, .semibold).fixedSize().reads().opacity(on ? 1 : 0)
                    }
                    .foregroundStyle(.white).opacity(on ? 1 : 0.72).frame(width: 88, height: 72).contentShape(Rectangle())
                    .animation(reduceMotion ? nil : Glide.grow, value: on)
                }
                .buttonStyle(Press()).keyboardShortcut(KeyEquivalent(Character("\(one.rawValue + 1)")), modifiers: .command).help(one.title)
                .accessibilityLabel(one.title).accessibilityAddTraits(on ? .isSelected : [])
                .offset(x: anchor - 44 + CGFloat(one.rawValue - page.rawValue) * Self.step)
                .animation(reduceMotion ? nil : Glide.step, value: page)
            }
        }
        .frame(height: 72).accessibilityElement(children: .contain).accessibilityLabel("Places")
    }
}

/// The same row, small, for the top of the notch. Every place stays in reach, and the chosen one glows and says its name.
public struct GlowTabs<Value: Hashable>: View {
    let tabs: [(value: Value, icon: String, name: String)]
    @Binding var picked: Value
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(_ tabs: [(value: Value, icon: String, name: String)], picked: Binding<Value>) {
        self.tabs = tabs
        _picked = picked
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(tabs, id: \.value) { tab in
                let on = tab.value == picked
                Button { withAnimation(reduceMotion ? nil : Glide.step) { picked = tab.value } } label: {
                    HStack(spacing: 4) {
                        Image(systemName: tab.icon).type(.body, .semibold).scaleEffect(on ? 1.08 : 0.88).bloom(.white, 8, on ? 0.8 : 0)
                        if on { Text(tab.name).type(.note, .semibold).fixedSize().transition(.opacity) }
                    }
                    .foregroundStyle(.white).opacity(on ? 1 : 0.56).padding(.horizontal, 8).frame(height: 24).contentShape(Rectangle())
                }
                .buttonStyle(Press()).help(tab.name).accessibilityLabel(tab.name).accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}

// MARK: - Small helpers

private struct MenuRowKey: EnvironmentKey { static let defaultValue = 0 }
extension EnvironmentValues {
    /// Pictures only: the row a menu opens on.
    public var menuRow: Int {
        get { self[MenuRowKey.self] }
        set { self[MenuRowKey.self] = newValue }
    }
}

/// A new place arrives from the side it was on. A cut, then a short drift.
struct Arrival: ViewModifier {
    let from: CGFloat
    @State private var here = false
    @Environment(\.naadiStill) private var still
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let done = here || still
        content.opacity(done ? 1 : 0.24).offset(x: done || reduceMotion ? 0 : from).onAppear { withAnimation(Glide.fade) { here = true } }
    }
}

/// Draws its content at one size and scales it to the room there is, so a picture is composed once.
struct Fit<Content: View>: View {
    let ideal: CGSize
    @ViewBuilder let content: Content
    var body: some View {
        GeometryReader { geo in
            content.frame(width: ideal.width, height: ideal.height)
                .scaleEffect(max(min(geo.size.width / ideal.width, geo.size.height / ideal.height, 1.5), 0.1))
                .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

/// Two fingers or a wheel, counted out in steps. It listens only over itself, and only while it is in use.
struct Wheel: NSViewRepresentable {
    var isOn = true
    /// Steps across, then down.
    let turn: (Int, Int) -> Void

    final class Listener: NSView {
        var isOn = true
        var turn: (Int, Int) -> Void = { _, _ in }
        private var monitor: Any?
        private var sum = CGPoint.zero

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            stop()
            guard window != nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
                self?.take(event)
                return event
            }
        }

        private func stop() {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
        }

        private func take(_ event: NSEvent) {
            guard isOn, let window, event.window === window, bounds.contains(convert(event.locationInWindow, from: nil)) else { return }
            if event.phase == .began { sum = .zero }
            guard event.hasPreciseScrollingDeltas else {
                if event.scrollingDeltaY != 0 { turn(0, event.scrollingDeltaY < 0 ? 1 : -1) }
                return
            }
            let across = abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY)
            // One swipe is one place. Only rows carry on by themselves.
            if across, event.momentumPhase != [] { return }
            if across { sum.x += event.scrollingDeltaX; sum.y = 0 } else { sum.y += event.scrollingDeltaY; sum.x = 0 }
            let far = CGPoint(x: 96, y: 36), steps = (Int(-sum.x / far.x), Int(-sum.y / far.y))
            guard steps != (0, 0) else { return }
            sum.x += CGFloat(steps.0) * far.x
            sum.y += CGFloat(steps.1) * far.y
            turn(steps.0, steps.1)
        }
    }

    func makeNSView(context: Context) -> Listener { Listener() }
    func updateNSView(_ view: Listener, context: Context) { (view.isOn, view.turn) = (isOn, turn) }
    static func dismantleNSView(_ view: Listener, coordinator: ()) { view.removeFromSuperview() }
}
