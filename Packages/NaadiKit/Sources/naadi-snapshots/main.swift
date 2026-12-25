//
//  naadi-snapshots
//
//  swift run naadi-snapshots <folder>    renders the notch pages with sample data
//

import AppKit
import NaadiKit
import NaadiUI
import SwiftUI

@MainActor
func render(_ view: some View, _ name: String, _ folder: URL) throws {
    let renderer = ImageRenderer(content: view.environment(\.colorScheme, .dark))
    renderer.scale = 2
    guard let image = renderer.cgImage,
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
                .fill(LinearGradient(colors: [Color(red: 0.13, green: 0.13, blue: 0.27), Color(red: 0.04, green: 0.04, blue: 0.09)], startPoint: .top, endPoint: .bottom))
            Circle().stroke(.white.opacity(0.14), lineWidth: 26).padding(120)
            Circle().trim(from: 0.52, to: 0.82).stroke(Color(red: 0.91, green: 0.71, blue: 0.31), style: StrokeStyle(lineWidth: 38, lineCap: .round)).padding(120)
            Circle().trim(from: 0.89, to: 0.97).stroke(Color(red: 0.93, green: 0.39, blue: 0.29), style: StrokeStyle(lineWidth: 38, lineCap: .round)).padding(120)
            MoonDisc(elongation: 62).padding(225).rotationEffect(.degrees(-18))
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
    for (i, page) in NaadiPage.allCases.enumerated() { try render(notch(page), "\(i + 1)-\(page.rawValue)", folder) }
    try render(NaadiClosedView(store: store, notchWidth: 185, height: 32).padding(.horizontal, 14).background(.black), "5-closed", folder)
    store.refresh(force: true, at: at(25, 11, 30))
    try render(notch(.today), "6-today-rahu", folder)
    try render(notch(.timings), "7-timings-rahu", folder)
    try render(NaadiClosedView(store: store, notchWidth: 185, height: 32).padding(.horizontal, 14).background(.black), "8-closed-rahu", folder)
    // Longest text the pages have to hold, on a Chandrashtama night.
    store.birth = BirthDetails(year: 1990, month: 4, day: 5, timeKnown: false, place: delhi)
    store.refresh(force: true, at: at(28, 23, 10))
    for page in NaadiPage.allCases { try render(notch(page), "9-late-\(page.rawValue)", folder) }
}

MainActor.assumeIsolated {
    do { try run() } catch { print(error.localizedDescription); exit(1) }
}
