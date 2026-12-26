//
//  naadi-snapshots
//
//  swift run naadi-snapshots <folder>    renders the notch pages with sample data
//

import AppKit
import NaadiKit
import NaadiUI
import SwiftUI

/// Draws the view into a bitmap inside this process. Glass comes out plain.
@MainActor
func render(_ view: some View, _ name: String, _ folder: URL, wait: Double = 0.4) throws {
    // naadi-snapshots <folder> chart report    draws only names starting so
    let only = CommandLine.arguments.dropFirst(2)
    guard only.isEmpty || only.contains(where: { name.hasPrefix($0) }) else { return }
    let host = NSHostingView(rootView: view.environment(\.colorScheme, .dark).environment(\.naadiStill, true))
    host.appearance = NSAppearance(named: .darkAqua)
    host.frame = NSRect(origin: .zero, size: host.fittingSize)
    let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    RunLoop.main.run(until: Date(timeIntervalSinceNow: wait))
    let size = host.bounds.size
    guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2), bitsPerSample: 8, samplesPerPixel: 4,
                                        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else {
        throw NaadiError.ephemeris("could not render \(name)")
    }
    bitmap.size = size
    host.cacheDisplay(in: host.bounds, to: bitmap)
    try bitmap.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name + ".png"))
    print(name)
}

@MainActor
func places(_ text: String) async {
    do { for place in try await PlaceFinder.find(text) { print("  \(place.name)  \(place.latitude), \(place.longitude)  \(place.timeZoneID)") } } catch { print("  \(error.localizedDescription)") }
}

@MainActor
func run() throws {
    let folder = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "snapshots")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let suite = "naadi.snapshots"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.removePersistentDomain(forName: suite)
    defer { defaults.removePersistentDomain(forName: suite) }
    let store = NaadiStore(defaults: defaults, live: false)
    func notch(_ page: NaadiPage) -> some View {
        // The app's open notch: 640 x 190, less the header row and padding.
        NaadiNotchView(store: store, page: page, openSettings: {})
            .frame(width: 578, height: 138).padding(.horizontal, 31).padding(.top, 40).padding(.bottom, 12).background(.black)
    }

    try render(notch(.today), "0-setup", folder)
    for step in [NaadiOnboarding.Step.hello, .date, .time, .place] {
        try render(NaadiOnboarding(store: store, step: step) {}.frame(width: 1512, height: 982), "setup-0-empty-\(step)", folder, wait: step == .place ? 14 : 1.2)
    }
    for scene in [NotchTour.Scene.chart, .hours] {
        try render(NotchTour(scene: scene).padding(44).frame(width: 520, height: 480).background(.black), "tour-\(scene)", folder)
    }
    let delhi = Place(name: "New Delhi", latitude: 28.6358, longitude: 77.2245, timeZoneID: "Asia/Kolkata")
    func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        delhi.calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }
    // Sample person: the chart cast for India's independence.
    store.birth = BirthDetails(year: 1947, month: 8, day: 15, hour: 0, minute: 0, place: delhi)
    store.refresh(force: true, at: at(25, 9, 30))
    for (i, step) in [NaadiOnboarding.Step.hello, .tour, .date, .time, .place, .star].enumerated() {
        try render(NaadiOnboarding(store: store, step: step) {}.frame(width: 1512, height: 982), "setup-\(i + 1)-\(step)", folder, wait: 1.2)
    }
    for tradition in Tradition.allCases {
        store.use(tradition)
        for (i, page) in NaadiPage.allCases.enumerated() { try render(notch(page), "\(i + 1)-\(page.rawValue)-\(tradition.rawValue)", folder) }
        let chart = store.reading!.chart, places = Graha.allCases.map { ($0, Int(chart.longitudes[$0]! / 30)) }
        try render(KundliChart(style: tradition.chart, first: chart.lagnaSign!, places: places, middle: tradition == .tamil ? "ராசி" : nil).naadi(store).frame(width: 420, height: 420).padding(40).background(.black), "chart-\(tradition.rawValue)", folder)
    }
    // The chart taken apart for a northern chart, and for someone who doesn't know the time.
    let sample = store.birth
    for (name, birth, step) in [("north", sample, 1.0), ("north-stars", sample, 13), ("untimed", BirthDetails(year: 1990, month: 1, day: 15, timeKnown: false, place: delhi), 12), ("untimed-looks", BirthDetails(year: 1990, month: 1, day: 15, timeKnown: false, place: delhi), 11)] {
        store.use(name.hasPrefix("north") ? .hindi : .tamil)
        store.birth = birth
        store.refresh(force: true, at: at(25, 9, 30))
        try render(ReportView(store: store, only: .anatomy, stage: step, depth: try Depth(store.analysis!, now: store.now)).frame(width: 900, height: 700), "report-01-anatomy-\(name)", folder, wait: 0.6)
    }
    store.birth = sample
    store.use(.english)
    store.refresh(force: true, at: at(25, 9, 30))
    // The report, a chapter at a time.
    let depth = try Depth(store.analysis!, now: store.now)
    for (i, stage) in [0.0, 0.45, 1].enumerated() {
        try render(ReportView(store: store, only: .opening, stage: stage, depth: depth).frame(width: 1100, height: 920), "report-00-opening-\(i)", folder, wait: 1)
    }
    // The chart taken apart, a step at a time. A half step shows the reasons open.
    for step in 0..<18 {
        try render(ReportView(store: store, only: .anatomy, stage: Double(step), depth: depth).frame(width: 1100, height: 920), String(format: "report-01-anatomy-%02d", step), folder, wait: 0.6)
    }
    try render(ReportView(store: store, only: .anatomy, stage: 0.45, depth: depth).frame(width: 1100, height: 920), "report-01-anatomy-tilt", folder, wait: 0.6)
    for one in ReportChapter.allCases.dropFirst(2) {
        try render(ReportView(store: store, only: one, depth: depth).frame(width: 1100), String(format: "report-%02d-", one.rawValue) + "\(one)", folder, wait: 1)
    }
    try render(NaadiClosedView(store: store, notchWidth: 185, height: 32).padding(.horizontal, 14).background(.black), "5-closed", folder)
    try render(NaadiClosedView(store: store, notchWidth: 116, height: 24, hasCamera: false).padding(.horizontal, 14).background(.black, in: Capsule()), "5-pill", folder)
    for graha in [Graha.saturn, .rahu] {
        try render(ChartPage(reading: store.reading!, now: store.now, looking: graha).foregroundStyle(.white)
            .frame(width: 578, height: 138).padding(.horizontal, 31).padding(.top, 40).padding(.bottom, 12).background(.black), "4-close-\(graha)", folder)
    }
    store.refresh(force: true, at: at(25, 11, 30))
    try render(notch(.today), "6-today-rahu", folder)
    try render(notch(.tactical), "7-tactical-rahu", folder)
    try render(NaadiClosedView(store: store, notchWidth: 185, height: 32).padding(.horizontal, 14).background(.black), "8-closed-rahu", folder)
    for (i, angle) in [25.0, 90, 140, 180, 250, 320].enumerated() {
        try render(Sphere(elongation: angle).frame(width: 240, height: 240).background(.black), "moon-\(i)", folder)
    }
    let screens = [ScreenInfo(id: "a", name: "Built-in", frame: CGRect(x: 0, y: 0, width: 1512, height: 982), hasNotch: true),
                   ScreenInfo(id: "b", name: "Studio Display", frame: CGRect(x: 1512, y: 0, width: 2560, height: 1440), hasNotch: false)]
    let options = NotchOptions(screens: screens, screen: .constant("b"), everywhere: .constant(false), look: .constant(.pill), opensOnHover: .constant(true),
                               delay: .constant(0.12), atLogin: .constant(false), inMenuBar: .constant(true), inFullScreen: .constant(false))
    let extras = [Extra("music", icon: "music.note", title: "Music", line: "What's playing, with controls and the cover.", isOn: .constant(true), adjust: {}),
                  Extra("speakers", icon: "airplayaudio", title: "Speakers and AirPlay", line: "Switch where the sound goes, from the notch.", isOn: .constant(true)),
                  Extra("levels", icon: "speaker.wave.2.fill", title: "Volume and brightness", line: "Shows them in the notch, not over your work.", asks: "Asks for Accessibility", isOn: .constant(false)),
                  Extra("battery", icon: "battery.75percent", title: "Battery", line: "Your charge, and a word when you plug in.", isOn: .constant(false))]
    for (page, height) in [(SettingsPage.you, 1250.0), (.notch, 1500), (.extras, 1000), (.sky, 900), (.about, 6900)] {
        try render(SettingsPages(store: store, page: page, notch: options, extras: extras, version: "1.0", openReport: {}, quit: {}).frame(width: 980, height: height).background(Color(nsColor: .windowBackgroundColor)), "settings-\(page)", folder, wait: 1)
    }
    // The real settings window, title bar and all, off the edge of the screen.
    if CommandLine.arguments.count < 3 || CommandLine.arguments.dropFirst(2).contains(where: { "window-settings".hasPrefix($0) }) {
        let window = NSWindow(contentRect: NSRect(x: -4000, y: 0, width: 980, height: 760), styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.titlebarAppearsTransparent = true
        window.title = "Settings"
        window.dressForSettings(SettingsPages(store: store, notch: options, extras: extras, version: "1.0", openReport: {}, quit: {}).environment(\.naadiStill, true))
        window.orderBack(nil)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 1.5))
        let whole = window.contentView!.superview!, bitmap = whole.bitmapImageRepForCachingDisplay(in: whole.bounds)!
        whole.cacheDisplay(in: whole.bounds, to: bitmap)
        try bitmap.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent("window-settings.png"))
        print("window-settings \(window.title) \(window.frame.size) toolbar items: \(window.toolbar?.items.count ?? -1)")
        window.close()
    }
    try render(HStack(spacing: 0) { ForEach(Graha.allCases, id: \.self) { Sphere($0, elongation: 110).frame(width: 220, height: 220) } }.background(.black), "planets", folder)
    // Longest text the pages have to hold, on a Chandrashtama night.
    store.birth = BirthDetails(year: 1990, month: 4, day: 5, timeKnown: false, place: delhi)
    store.refresh(force: true, at: at(28, 23, 10))
    for page in NaadiPage.allCases { try render(notch(page).environment(\.colorScheme, .dark), "9-late-\(page.rawValue)", folder) }
}

MainActor.assumeIsolated {
    NSApplication.shared.setActivationPolicy(.accessory)
    NSApplication.shared.finishLaunching()
    // naadi-snapshots places bangalore    prints what the birthplace search finds
    if CommandLine.arguments.count > 2, CommandLine.arguments[1] == "places" {
        Task { for text in CommandLine.arguments.dropFirst(2) { print(text); await places(text) }; exit(0) }
        RunLoop.main.run()
    }
    do { try run() } catch { print(error.localizedDescription); exit(1) }
}
