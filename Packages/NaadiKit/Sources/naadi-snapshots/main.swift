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

/// The app icon, 1024 points square on Apple's macOS grid.
struct IconView: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 185, style: .continuous).fill(Color(red: 0.996, green: 0.8, blue: 0.082))
            Circle().fill(Color(red: 0.04, green: 0.04, blue: 0.04)).padding(118)
            Sphere(elongation: 78).environment(\.naadiStill, true).padding(110).rotationEffect(.degrees(-18))
        }
        .frame(width: 824, height: 824)
        .frame(width: 1024, height: 1024)
    }
}

@MainActor
func places(_ text: String) async {
    do { for place in try await PlaceFinder.find(text) { print("  \(place.name)  \(place.latitude), \(place.longitude)  \(place.timeZoneID)") } } catch { print("  \(error.localizedDescription)") }
}

@MainActor
func run() throws {
    let folder = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "snapshots")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let icon = ImageRenderer(content: IconView())
    try NSBitmapImageRep(cgImage: icon.cgImage!).representation(using: .png, properties: [:])!
        .write(to: folder.appendingPathComponent("icon.png"))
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
        try render(NaadiOnboarding(store: store, step: step) {}.frame(width: 520, height: 680), "setup-0-empty-\(step)", folder, wait: step == .place ? 14 : 1.2)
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
        try render(NaadiOnboarding(store: store, step: step) {}.frame(width: 520, height: 680), "setup-\(i + 1)-\(step)", folder, wait: 1.2)
    }
    for (i, page) in NaadiPage.allCases.enumerated() { try render(notch(page), "\(i + 1)-\(page.rawValue)", folder) }
    try render(NaadiClosedView(store: store, notchWidth: 185, height: 32).padding(.horizontal, 14).background(.black), "5-closed", folder)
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
    try render(NaadiSettingsView(store: store).frame(width: 500, height: 900), "settings", folder)
    try render(HStack(spacing: 0) { ForEach(Graha.allCases, id: \.self) { Sphere($0, elongation: 110).frame(width: 220, height: 220) } }.background(.black), "planets", folder)
    // Longest text the pages have to hold, on a Chandrashtama night.
    store.birth = BirthDetails(year: 1990, month: 4, day: 5, timeKnown: false, place: delhi)
    store.refresh(force: true, at: at(28, 23, 10))
    for page in NaadiPage.allCases { try render(notch(page), "9-late-\(page.rawValue)", folder) }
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
