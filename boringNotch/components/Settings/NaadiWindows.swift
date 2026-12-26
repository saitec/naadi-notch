//
//  NaadiWindows.swift
//  boringNotch
//
//  The app's own windows: settings, the in-depth report and the first hello.
//

import AppKit
import Defaults
import LaunchAtLogin
import NaadiUI
import SwiftUI

extension NoNotchLook: @retroactive Defaults.Serializable {}

// MARK: - Windows

/// The app shows in the Dock while one is open.
class NaadiWindowController: NSWindowController, NSWindowDelegate {
    private static var open: Set<ObjectIdentifier> = []

    init(title: String, size: NSSize, smallest: NSSize, content: () -> NSView) {
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        super.init(window: window)
        window.title = title
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.backgroundColor = NSColor(Ink.page)
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentMinSize = smallest
        window.collectionBehavior = [.managed, .participatesInCycle, .fullScreenPrimary]
        window.isRestorable = false
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentView = content()
        window.setContentSize(size)
        window.center()
        window.setFrameAutosaveName(title + ", 2")
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func showWindow() {
        Self.open.insert(ObjectIdentifier(self))
        NSApp.setActivationPolicy(.regular)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        // Going from accessory to regular can leave the window behind for a moment.
        DispatchQueue.main.async { [weak self] in self?.window?.makeKeyAndOrderFront(nil) }
    }

    func windowWillClose(_ notification: Notification) {
        Self.open.remove(ObjectIdentifier(self))
        if Self.open.isEmpty { NSApp.setActivationPolicy(.accessory) }
    }
}

final class SettingsWindowController: NaadiWindowController {
    static let shared = SettingsWindowController()

    private init() {
        super.init(title: "Naadi Notch Settings", size: NSSize(width: 980, height: 760), smallest: NSSize(width: 860, height: 560)) {
            NSView()
        }
        window?.dressForSettings(SettingsRoot())
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

final class ReportWindowController: NaadiWindowController {
    static let shared = ReportWindowController()

    private init() {
        super.init(title: "In-depth report", size: NSSize(width: 1100, height: 820), smallest: NSSize(width: 900, height: 600)) {
            NSHostingView(rootView: ReportView(openSetup: { NotificationCenter.default.post(name: .showNaadiSetup, object: nil) }))
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

/// The first hello covers one whole screen, menu bar and all.
final class HelloWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }

    init(on screen: NSScreen, content: NSView) {
        super.init(contentRect: screen.frame, styleMask: [.borderless, .fullSizeContentView], backing: .buffered, defer: false)
        title = "Set up Naadi Notch"
        isReleasedWhenClosed = false
        isRestorable = false
        backgroundColor = .black
        appearance = NSAppearance(named: .darkAqua)
        identifier = NSUserInterfaceItemIdentifier("OnboardingWindow")
        contentView = content
        setFrame(screen.frame, display: false)
    }

    func appear() {
        alphaValue = 0
        NSApp.activate(ignoringOtherApps: true)
        makeKeyAndOrderFront(nil)
        // Only while this app is in front; other apps get their menu bar back.
        NSApp.presentationOptions = [.hideDock, .hideMenuBar]
        NSAnimationContext.runAnimationGroup { $0.duration = 0.6; animator().alphaValue = 1 }
    }

    func leave(_ done: @escaping () -> Void) {
        NSApp.presentationOptions = []
        NSAnimationContext.runAnimationGroup({ $0.duration = 0.5; animator().alphaValue = 0 }, completionHandler: { [self] in
            orderOut(nil)
            done()
        })
    }
}

// MARK: - Settings

struct SettingsRoot: View {
    /// Upstream's own pages, for people who want every knob.
    enum Panel: String, Identifiable {
        case music = "Music", levels = "Volume and brightness", battery = "Battery", calendar = "Calendar", shelf = "Shelf"
        case general = "Sizes and gestures", looks = "Looks", shortcuts = "Keyboard shortcuts", advanced = "Advanced"
        var id: String { rawValue }
    }

    @ObservedObject private var coordinator = BoringViewCoordinator.shared
    @State private var atLogin = LaunchAtLogin.isEnabled
    @StateObject private var vm = BoringViewModel()
    @State private var screens = Self.plugged()
    @State private var panel: Panel?

    @Default(.showOnAllDisplays) private var everywhere
    @Default(.noNotchLook) private var look
    @Default(.openNotchOnHover) private var opensOnHover
    @Default(.minimumHoverDuration) private var delay
    @Default(.menubarIcon) private var inMenuBar
    @Default(.hideNotchOption) private var hideOption

    @Default(.musicExtra) private var music
    @Default(.speakersExtra) private var speakers
    @Default(.hudReplacement) private var levels
    @Default(.showBatteryIndicator) private var battery
    @Default(.showPowerStatusNotifications) private var batteryNotes
    @Default(.showCalendar) private var calendar
    @Default(.boringShelf) private var shelf
    @Default(.showMirror) private var mirror
    @Default(.awakeExtra) private var awake

    var body: some View {
        SettingsPages(notch: notch, extras: extras, version: Bundle.main.releaseVersionNumber ?? "",
                      openReport: { ReportWindowController.shared.showWindow() }, quit: { NSApp.terminate(nil) })
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in screens = Self.plugged() }
            .sheet(item: $panel) { sheet($0) }
    }

    private static func plugged() -> [ScreenInfo] {
        NSScreen.screens.compactMap { screen in
            screen.displayUUID.map { ScreenInfo(id: $0, name: screen.localizedName, frame: screen.frame, hasNotch: screen.safeAreaInsets.top > 0) }
        }
    }

    private var notch: NotchOptions {
        NotchOptions(
            screens: screens,
            // The chosen screen may be unplugged; then this shows where the notch really is.
            screen: Binding(get: { screens.contains { $0.id == coordinator.preferredScreenUUID } ? coordinator.preferredScreenUUID : coordinator.selectedScreenUUID },
                            set: { coordinator.preferredScreenUUID = $0 }),
            everywhere: Binding(get: { everywhere }, set: { on in
                guard on != everywhere else { return }
                everywhere = on
                NotificationCenter.default.post(name: .showOnAllDisplaysChanged, object: nil)
            }),
            look: Binding(get: { look }, set: { look = $0; NotificationCenter.default.post(name: .notchHeightChanged, object: nil) }),
            opensOnHover: $opensOnHover, delay: $delay, atLogin: Binding(get: { atLogin }, set: { LaunchAtLogin.isEnabled = $0; atLogin = LaunchAtLogin.isEnabled }), inMenuBar: $inMenuBar,
            inFullScreen: Binding(get: { hideOption == .never }, set: { hideOption = $0 ? .never : .always }),
            more: [("Sizes and gestures", "hand.draw", { panel = .general }), ("Looks", "paintpalette", { panel = .looks }),
                   ("Keyboard shortcuts", "keyboard", { panel = .shortcuts }), ("Advanced", "gearshape.2", { panel = .advanced })])
    }

    private var extras: [Extra] {
        [Extra("music", icon: "music.note", title: "Music", line: "What's playing, with its cover and controls.", isOn: $music, adjust: { panel = .music }),
         Extra("speakers", icon: "airplayaudio", title: "Speakers and AirPlay", line: "Switch where the sound goes, right from the notch.", isOn: $speakers),
         Extra("levels", icon: "speaker.wave.2.fill", title: "Volume and brightness", line: "Shown in the notch, not over your work.", asks: "Asks for Accessibility", isOn: $levels, adjust: { panel = .levels }),
         Extra("battery", icon: "battery.75percent", title: "Battery", line: "Your charge, and a word when you plug in.",
               isOn: Binding(get: { battery || batteryNotes }, set: { (battery, batteryNotes) = ($0, $0) }), adjust: { panel = .battery }),
         Extra("calendar", icon: "calendar", title: "Calendar", line: "Your next meetings, beside the good hours.", asks: "Asks for Calendar", isOn: $calendar, adjust: { panel = .calendar }),
         Extra("shelf", icon: "tray.and.arrow.down.fill", title: "Shelf and AirDrop", line: "Drop files on the notch. Keep them, or send them on.",
               isOn: Binding(get: { shelf }, set: { shelf = $0; NotificationCenter.default.post(name: .expandedDragDetectionChanged, object: nil) }), adjust: { panel = .shelf }),
         Extra("mirror", icon: "web.camera", title: "Mirror", line: "A quick look at yourself before a call.", asks: "Asks for the camera", isOn: $mirror),
         Extra("awake", icon: "cup.and.saucer.fill", title: "Stay awake", line: "A cup in the notch. Press it and the screen won't sleep.",
               isOn: Binding(get: { awake }, set: { awake = $0; if !$0 { Awake.shared.isOn = false } }))]
    }

    private func sheet(_ panel: Panel) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text(panel.rawValue).font(.system(size: 20, weight: .bold))
                Spacer()
                Button("Done") { self.panel = nil }.mainGlassButton().keyboardShortcut(.defaultAction).controlSize(.large)
            }
            .padding(20)
            NavigationStack {
                switch panel {
                case .music: Media()
                case .levels: HUD()
                case .battery: Charge()
                case .calendar: CalendarSettings()
                case .shelf: Shelf()
                case .general: GeneralSettings()
                case .looks: Appearance()
                case .shortcuts: Shortcuts()
                case .advanced: Advanced()
                }
            }
        }
        .formStyle(.grouped)
        .tint(.effectiveAccent)
        .environmentObject(vm)
        .frame(width: 640, height: 600)
    }
}
