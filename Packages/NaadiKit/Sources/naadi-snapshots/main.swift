//
//  naadi-snapshots
//
//  swift run naadi-snapshots <folder>    renders the notch pages with sample data
//

import AppKit
import NaadiKit
import NaadiUI
import SwiftUI

/// Glass, gauges and pickers only draw in a real window, so this opens one briefly and copies it.
typealias WindowImage = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
let windowImage = unsafeBitCast(dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage"), to: WindowImage.self)

@MainActor
func render(_ view: some View, _ name: String, _ folder: URL, wait: Double = 1.2) throws {
    let host = NSHostingView(rootView: view.environment(\.colorScheme, .dark))
    let window = NSWindow(contentRect: NSRect(origin: .zero, size: host.fittingSize), styleMask: .borderless, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    window.orderFrontRegardless()
    RunLoop.main.run(until: Date(timeIntervalSinceNow: wait))
    defer { window.orderOut(nil) }
    guard let image = windowImage(.null, 8, UInt32(window.windowNumber), 1)?.takeRetainedValue(),
          let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
        throw NaadiError.ephemeris("could not render \(name)")
    }
    try data.write(to: folder.appendingPathComponent(name + ".png"))
    print(name)
}

/// The app icon, 1024 points square on Apple's macOS grid.
struct IconView: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 185, style: .continuous)
                .fill(Color(red: 0.08, green: 0.08, blue: 0.17))
            Circle().stroke(.white.opacity(0.14), lineWidth: 26).padding(120)
            Circle().trim(from: 0.52, to: 0.82).stroke(Color(red: 0.91, green: 0.71, blue: 0.31), style: StrokeStyle(lineWidth: 38, lineCap: .round)).padding(120)
            Circle().trim(from: 0.89, to: 0.97).stroke(Color(red: 0.93, green: 0.39, blue: 0.29), style: StrokeStyle(lineWidth: 38, lineCap: .round)).padding(120)
            LiveMoon(elongation: 78).environment(\.naadiStill, true).padding(150).rotationEffect(.degrees(-18))
        }
        .frame(width: 824, height: 824)
        .frame(width: 1024, height: 1024)
    }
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
    let delhi = Place(name: "New Delhi", latitude: 28.6358, longitude: 77.2245, timeZoneID: "Asia/Kolkata")
    func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        delhi.calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }
    // Sample person: the chart cast for India's independence.
    store.birth = BirthDetails(year: 1947, month: 8, day: 15, hour: 0, minute: 0, place: delhi)
    store.refresh(force: true, at: at(25, 9, 30))
    for (i, step) in [NaadiOnboarding.Step.hello, .date, .time, .place, .star].enumerated() {
        try render(NaadiOnboarding(store: store, step: step) {}.frame(width: 520, height: 680), "setup-\(i + 1)-\(step)", folder, wait: 3.2)
    }
    for (i, page) in NaadiPage.allCases.enumerated() { try render(notch(page), "\(i + 1)-\(page.rawValue)", folder) }
    try render(NaadiClosedView(store: store, notchWidth: 185, height: 32).padding(.horizontal, 14).background(.black), "5-closed", folder)
    store.refresh(force: true, at: at(25, 11, 30))
    try render(notch(.today), "6-today-rahu", folder)
    try render(notch(.tactical), "7-tactical-rahu", folder)
    try render(NaadiClosedView(store: store, notchWidth: 185, height: 32).padding(.horizontal, 14).background(.black), "8-closed-rahu", folder)
    for (i, angle) in [25.0, 90, 140, 180, 250, 320].enumerated() {
        try render(LiveMoon(elongation: angle).frame(width: 240, height: 240).background(.black), "moon-\(i)", folder)
    }
    // Longest text the pages have to hold, on a Chandrashtama night.
    store.birth = BirthDetails(year: 1990, month: 4, day: 5, timeKnown: false, place: delhi)
    store.refresh(force: true, at: at(28, 23, 10))
    for page in NaadiPage.allCases { try render(notch(page), "9-late-\(page.rawValue)", folder) }
}

MainActor.assumeIsolated {
    NSApplication.shared.setActivationPolicy(.accessory)
    NSApplication.shared.finishLaunching()
    do { try run() } catch { print(error.localizedDescription); exit(1) }
}
