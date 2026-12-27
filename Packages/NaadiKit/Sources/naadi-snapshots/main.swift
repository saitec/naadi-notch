//
//  naadi-snapshots
//
//  swift run naadi-snapshots <folder>    renders the notch pages with sample data
//

import AppKit
import NaadiKit
import NaadiUI
import SceneKit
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

/// This program is rarely the active one, and a gesture in an inactive window ignores the first press.
@MainActor
func welcome(_ view: NSView?) {
    guard let view else { return }
    let yes: @convention(block) (AnyObject, NSEvent?) -> Bool = { _, _ in true }
    class_replaceMethod(object_getClass(view), #selector(NSView.acceptsFirstMouse(for:)), imp_implementationWithBlock(yes), "c@:@")
    view.subviews.forEach(welcome)
}

/// A window that believes the pointer is where it is told, and that it is in front.
final class PretendWindow: NSWindow {
    var pointer = NSPoint(x: 1, y: 1)
    override var mouseLocationOutsideOfEventStream: NSPoint { pointer }
    override var isKeyWindow: Bool { true }
    override var isMainWindow: Bool { true }
    override var canBecomeKey: Bool { true }
}

/// Finds every button on a screen, points at it, then holds it down, and says which ones don't answer.
/// Each press slides away before letting go, so nothing is set off.
@MainActor
func feel(_ view: some View, _ name: String) -> Int {
    let host = NSHostingView(rootView: view.environment(\.colorScheme, .dark).environment(\.naadiStill, true))
    host.appearance = NSAppearance(named: .darkAqua)
    (Pressable.found, Pressable.lit) = ([:], 0)
    host.frame = NSRect(origin: .zero, size: host.fittingSize)
    let window = PretendWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.acceptsMouseMovedEvents = true
    window.contentView = host
    window.setFrameOrigin(NSPoint(x: -6000, y: 0))
    window.orderBack(nil)
    defer {
        window.contentView = nil
        window.close()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.2))
    }
    func rest(_ seconds: Double) { RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds)) }
    rest(1.5)
    welcome(host)
    let found = Pressable.found.values.sorted { ($0.minY, $0.minX) < ($1.minY, $1.minX) }
    // A menu waits for a choice, so it is closed as soon as it opens. Opening is its answer.
    var menus = 0
    let watch = NotificationCenter.default.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: nil) { note in
        menus += 1
        let menu = note.object as? NSMenu, timer = Timer(timeInterval: 0.1, repeats: false) { _ in menu?.cancelTrackingWithoutAnimation() }
        RunLoop.main.add(timer, forMode: .common)
        RunLoop.main.add(timer, forMode: .eventTracking)
    }
    defer { NotificationCenter.default.removeObserver(watch) }
    func send(_ kind: NSEvent.EventType, _ at: NSPoint) {
        guard let event = NSEvent.mouseEvent(with: kind, location: host.convert(at, to: nil), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) else { return }
        window.pointer = event.locationInWindow
        if kind == .mouseMoved { host.mouseMoved(with: event) } else { window.sendEvent(event) }
    }
    func picture(_ area: NSRect) -> [UInt8] {
        guard let map = host.bitmapImageRepForCachingDisplay(in: area) else { return [] }
        host.cacheDisplay(in: area, to: map)
        return Array(UnsafeBufferPointer(start: map.bitmapData, count: map.bytesPerRow * map.pixelsHigh))
    }
    func change(_ a: [UInt8], _ b: [UInt8]) -> Int { a.count == b.count ? zip(a, b).reduce(0) { $0 + (abs(Int($1.0) - Int($1.1)) > 6 ? 1 : 0) } : -1 }
    var quiet = 0
    let away = NSPoint(x: 1, y: 1)
    for frame in found {
        let area = frame.insetBy(dx: -4, dy: -4).intersection(host.bounds), middle = NSPoint(x: frame.midX, y: frame.midY)
        guard area.width > 8, area.height > 8, host.bounds.contains(middle) else { continue }
        send(.mouseMoved, away); rest(0.25)
        let before = Pressable.lit
        let calm = picture(area)
        send(.mouseMoved, middle); rest(0.25)
        let over = Pressable.lit
        menus = 0
        send(.leftMouseDown, middle); rest(0.25)
        let down = menus > 0 ? 9999 : change(calm, picture(area))
        send(.leftMouseDragged, away); rest(0.1); send(.leftMouseUp, away); rest(0.15)
        if over != 1 || down < 20 { quiet += 1 }
        print("  \(over != 1 || down < 20 ? "QUIET" : "ok   ") \(name) at \(Int(frame.minX)),\(Int(frame.minY)) \(Int(frame.width))x\(Int(frame.height)) pointer \(before)>\(over) press \(down)")
    }
    print("\(name): \(found.count) buttons, \(quiet) quiet")
    return quiet
}

/// Clicks or drags something that isn't a button, and says whether what it should change did change.
/// `at` is a part of its size. A medal turns in SceneKit, which only draws itself, so it is asked for its own picture.
@MainActor
func touch(_ view: some View, _ what: String, at: UnitPoint, drag: CGSize = .zero, still: Bool = true, all: Bool = false) -> Int {
    let host = NSHostingView(rootView: view.environment(\.colorScheme, .dark).environment(\.naadiStill, still))
    host.appearance = NSAppearance(named: .darkAqua)
    Touchable.found = [:]
    host.frame = NSRect(origin: .zero, size: host.fittingSize)
    let window = PretendWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    window.setFrameOrigin(NSPoint(x: -6000, y: 0))
    window.orderBack(nil)
    defer { window.contentView = nil; window.close() }
    func rest(_ seconds: Double) { RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds)) }
    rest(3)
    welcome(host)
    func scenes(_ view: NSView) -> [any Pictured] { (view as? any Pictured).map { [$0] } ?? view.subviews.flatMap(scenes) }
    let scene = still ? nil : scenes(host).first
    guard let frame = scene.map({ host.convert($0.bounds, from: $0) }) ?? Touchable.found[what] else { print("  QUIET \(what): not found"); return 1 }
    func picture() -> [UInt8] {
        if let scene { return scene.picture()?.tiffRepresentation.map(Array.init) ?? [] }
        let area = all ? host.bounds : frame.intersection(host.bounds)
        guard let map = host.bitmapImageRepForCachingDisplay(in: area) else { return [] }
        host.cacheDisplay(in: area, to: map)
        return Array(UnsafeBufferPointer(start: map.bitmapData, count: map.bytesPerRow * map.pixelsHigh))
    }
    func send(_ kind: NSEvent.EventType, _ at: NSPoint) {
        guard let event = NSEvent.mouseEvent(with: kind, location: host.convert(at, to: nil), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) else { return }
        window.pointer = event.locationInWindow
        window.sendEvent(event)
    }
    func change(_ a: [UInt8], _ b: [UInt8]) -> Int { a.count == b.count ? zip(a, b).reduce(0) { $0 + (abs(Int($1.0) - Int($1.1)) > 6 ? 1 : 0) } : -1 }
    let start = NSPoint(x: frame.minX + frame.width * at.x, y: frame.minY + frame.height * at.y), end = NSPoint(x: start.x + drag.width, y: start.y + drag.height)
    // Anything that moves by itself must not count as an answer.
    let first = picture(); rest(1)
    let calm = picture(), noise = change(first, calm)
    send(.leftMouseDown, start); rest(0.1)
    if drag != .zero { for step in 1...6 { send(.leftMouseDragged, NSPoint(x: start.x + drag.width * Double(step) / 6, y: start.y + drag.height * Double(step) / 6)); rest(0.05) } }
    let held = drag == .zero ? 0 : change(calm, picture())
    send(.leftMouseUp, end); rest(drag == .zero ? 1.5 : 0.3)
    let answer = max(held, change(calm, picture())), good = answer > max(200, noise * 3)
    print("  \(good ? "ok   " : "QUIET") \(what) \(drag == .zero ? "click" : "drag") changed \(answer), by itself \(noise)")
    return good ? 0 : 1
}

/// Measures what the pointer does to real glass, on GitHub's Mac: how much lighter it gets, and whether what shows through
/// is still as soft. `parts` are where to point and the patch to measure, from the top left.
@MainActor
func glass(_ view: some View, _ parts: [(String, NSPoint, CGRect)], _ folder: URL) -> Int {
    let host = NSHostingView(rootView: view.environment(\.colorScheme, .dark))
    host.appearance = NSAppearance(named: .darkAqua)
    host.frame = NSRect(origin: .zero, size: host.fittingSize)
    let window = PretendWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.acceptsMouseMovedEvents = true
    window.contentView = host
    window.setFrameOrigin(NSPoint(x: 20, y: 20))
    window.makeKeyAndOrderFront(nil)
    defer { window.contentView = nil; window.close() }
    func rest(_ seconds: Double) { RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds)) }
    rest(4)
    welcome(host)
    func point(_ at: NSPoint) {
        guard let event = NSEvent.mouseEvent(with: .mouseMoved, location: host.convert(at, to: nil), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 0, pressure: 0) else { return }
        window.pointer = event.locationInWindow
        host.mouseMoved(with: event)
        rest(0.6)
    }
    /// Brightness of each point in the patch, 0 to 255, row by row.
    func look(_ patch: CGRect) -> [[Double]] {
        let file = folder.appendingPathComponent("glass.png"), camera = Process()
        camera.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        camera.arguments = ["-x", "-o", "-l\(window.windowNumber)", file.path]
        try? camera.run()
        camera.waitUntilExit()
        guard let data = try? Data(contentsOf: file), let map = NSBitmapImageRep(data: data) else { return [] }
        let scale = Double(map.pixelsWide) / host.bounds.width
        return stride(from: patch.minY, to: patch.maxY, by: 1).map { y in
            stride(from: patch.minX, to: patch.maxX, by: 1).map { x in
                guard let c = map.colorAt(x: Int(x * scale), y: Int(y * scale))?.usingColorSpace(.deviceRGB) else { return 0 }
                return 255 * (0.299 * c.redComponent + 0.587 * c.greenComponent + 0.114 * c.blueComponent)
            }
        }
    }
    func mean(_ all: [Double]) -> Double { all.reduce(0, +) / Double(max(all.count, 1)) }
    /// How sharp it is: the average step from one point to the next.
    func grain(_ rows: [[Double]]) -> Double { mean(rows.flatMap { row in zip(row, row.dropFirst()).map { abs($0 - $1) } }) }
    var bad = 0
    for (name, at, patch) in parts {
        point(NSPoint(x: 1, y: 1))
        let first = look(patch), calm = look(patch)
        point(at)
        let over = look(patch)
        guard !calm.isEmpty, !over.isEmpty else { print("  QUIET \(name): no picture"); bad += 1; continue }
        let drift = mean(calm.joined().map { $0 }) - mean(first.joined().map { $0 }), lift = mean(over.joined().map { $0 }) - mean(calm.joined().map { $0 })
        let good = name.contains("behind") ? abs(lift) < 2 : lift > 6 && lift < 48 && grain(over) < grain(calm) * 1.35 + 0.3 && grain(over) > grain(calm) * 0.6 - 0.3
        if !good { bad += 1 }
        print(String(format: "  %@ glass %@: brightness %.1f to %.1f, by itself %.1f, sharpness %.2f to %.2f", good ? "ok   " : "QUIET", name, mean(calm.joined().map { $0 }), mean(over.joined().map { $0 }), drift, grain(calm), grain(over)))
        for (what, rows) in [("off", calm), ("on ", over)] {
            for y in 0..<4 { print("    \(what)", (0..<10).map { x in String(format: "%3.0f", rows[(2 * y + 1) * rows.count / 8][(2 * x + 1) * rows[0].count / 20]) }.joined(separator: " ")) }
        }
    }
    return bad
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
        // The app's open notch: 640 x 200, less the header row and padding.
        NaadiNotchView(store: store, page: page, openSettings: {})
            .frame(width: 576, height: 136).padding(.horizontal, 32).padding(.top, 48).padding(.bottom, 16).background(.black)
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
    store.use(.english)
    store.refresh(force: true, at: at(25, 9, 30))
    func read() throws -> LifeRead { try LifeRead(store.analysis!, today: delhi, now: store.now, ayanamsa: store.ayanamsa) }
    try render(NaadiClosedView(store: store, notchWidth: 185, height: 32).padding(.horizontal, 14).background(.black), "5-closed", folder)
    try render(NaadiClosedView(store: store, notchWidth: 116, height: 24, hasCamera: false).padding(.horizontal, 14).background(.black, in: Capsule()), "5-pill", folder)
    for graha in [Graha.saturn, .rahu] {
        try render(ChartPage(reading: store.reading!, now: store.now, looking: graha).foregroundStyle(.white)
            .frame(width: 576, height: 136).padding(.horizontal, 32).padding(.top, 48).padding(.bottom, 16).background(.black), "4-close-\(graha)", folder)
    }
    store.refresh(force: true, at: at(25, 11, 30))
    try render(notch(.today), "6-today-rahu", folder)
    try render(notch(.tactical), "7-tactical-rahu", folder)
    try render(NaadiClosedView(store: store, notchWidth: 185, height: 32).padding(.horizontal, 14).background(.black), "8-closed-rahu", folder)
    for (i, angle) in [25.0, 90, 140, 180, 250, 320].enumerated() {
        try render(Sphere(elongation: angle).frame(width: 240, height: 240).background(.black), "moon-\(i)", folder)
    }
    // The board: both ways of drawing it, a house up, a planet close, and in the notch.
    let table = BoardChart(store.analysis!)
    for (name, style, picked, near, small) in [("north", ChartStyle.north, nil, nil, false), ("north-house", .north, 1, nil, false), ("north-jupiter", .north, nil, Graha.jupiter, false), ("north-mercury", .north, nil, .mercury, false),
                                               ("south", .south, nil, nil, false), ("south-house", .south, 5, nil, false), ("notch-north", .north, 1, nil, true), ("notch-south", .south, 2, nil, true)] as [(String, ChartStyle, Int?, Graha?, Bool)] {
        try render(Board(table, style: style, picked: picked, near: near, small: small).environment(\.chartStyle, style).frame(width: small ? 288 : 640, height: small ? 176 : 720).background(.black), "board-" + name, folder, wait: 0.6)
    }
    let medals = try Award.found(store.analysis!, Depth(store.analysis!, now: store.now), today: delhi, now: store.now)
    try render(MedalWall(awards: medals).frame(width: 1240, height: 1120).background(.black), "medals", folder, wait: 6)
    try render(MedalWall(awards: Array(medals.prefix(14)), backs: true).frame(width: 1240, height: 420).background(.black), "medals-back", folder, wait: 2)
    let screens = [ScreenInfo(id: "a", name: "Built-in", frame: CGRect(x: 0, y: 0, width: 1512, height: 982), hasNotch: true),
                   ScreenInfo(id: "b", name: "Studio Display", frame: CGRect(x: 1512, y: 0, width: 2560, height: 1440), hasNotch: false)]
    let options = NotchOptions(screens: screens, screen: .constant("b"), everywhere: .constant(false), look: .constant(.pill), opensOnHover: .constant(true),
                               delay: .constant(0.12), atLogin: .constant(false), inMenuBar: .constant(true), inFullScreen: .constant(false))
    let extras = [Extra("music", icon: "music.note", title: "Music", line: "What's playing, with controls and the cover.", isOn: .constant(true), adjust: {}),
                  Extra("speakers", icon: "airplayaudio", title: "Speakers and AirPlay", line: "Switch where the sound goes, from the notch.", isOn: .constant(true)),
                  Extra("levels", icon: "speaker.wave.2.fill", title: "Volume and brightness", line: "Shows them in the notch, not over your work.", asks: "Asks for Accessibility", isOn: .constant(false)),
                  Extra("battery", icon: "battery.75percent", title: "Battery", line: "Your charge, and a word when you plug in.", isOn: .constant(false)),
                  Extra("calendar", icon: "calendar", title: "Calendar", line: "Your next meetings, beside the good hours.", asks: "Asks for Calendar", isOn: .constant(false)),
                  Extra("shelf", icon: "tray.and.arrow.down.fill", title: "Shelf and AirDrop", line: "Drop files on the notch. Keep them, or send them on.", isOn: .constant(false)),
                  Extra("mirror", icon: "web.camera", title: "Mirror", line: "A quick look at yourself before a call.", asks: "Asks for the camera", isOn: .constant(false)),
                  Extra("awake", icon: "cup.and.saucer.fill", title: "Stay awake", line: "A cup in the notch. Press it and the screen won't sleep.", isOn: .constant(false))]
    let offer = Offer("sample", icon: "sparkles", title: "A sample offer", line: "Only in this picture. The app has none.", points: [("heart.fill", "One thing you would get"), ("calendar", "And another")], price: "Sample price", button: "Sample", act: {})
    func home(_ store: NaadiStore, _ spot: Spot, offers: [Offer] = []) -> HomeWindow {
        HomeWindow(store: store, spot: spot, app: .init(notch: options, extras: extras, offers: offers, version: "1.0", quit: {}))
    }
    // One of each kind of page, and every page by name.
    let kinds: [(String, Spot)] = [("today", .today), ("life", .life), ("part", .part(9)), ("planet", .planet(.jupiter)), ("time", .time), ("year", .year), ("sky", .sky), ("cuts", .cuts), ("together", .together), ("patterns", .patterns), ("you", .you), ("birthday", .birthday), ("numbers", .numbers), ("notch", .notch), ("extras", .extras), ("sources", .sources)]
    let pages = kinds + [("part-07", .part(6)), ("part-02", .part(1))] + [Graha.moon, .mars, .saturn, .rahu].map { ("planet-\($0)", .planet($0)) }
    if CommandLine.arguments.last == "glass" {
        setvbuf(stdout, nil, _IOLBF, 0)
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate(ignoringOtherApps: true)
        print("reduce transparency \(NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency)")
        var bad = 0
        let pair = ZStack {
            Color(white: 0.12)
            Button("Continue") {}.buttonStyle(BigButton()).position(x: 120, y: 60)
            Button("Next", systemImage: "chevron.right") {}.buttonStyle(RoundButton(size: 40)).position(x: 320, y: 60)
        }
        bad += glass(pair.frame(width: 440, height: 120), [("main button", NSPoint(x: 120, y: 60), CGRect(x: 80, y: 46, width: 80, height: 28)), ("round button alone", NSPoint(x: 320, y: 60), CGRect(x: 306, y: 46, width: 28, height: 28))], folder)
        print("glass that went wrong: \(bad)")
        return
    }
    if CommandLine.arguments.contains("feel") {
        setvbuf(stdout, nil, _IOLBF, 0)
        var quiet = 0
        let only = CommandLine.arguments.last ?? ""
        let science = AboutPage(store: store, version: "1.0").padding(48).frame(width: 736).foregroundStyle(.white).background(.black)
        let whole = try read()
        if only != "notch" {
            let sheet = home(store, .life).showing("award-star", read: whole).frame(width: 980, height: 760)
            quiet += touch(home(store, .life).showing(read: whole).frame(width: 1104, height: 760), "board", at: UnitPoint(x: 0.5, y: 0.35), all: true)
            quiet += touch(home(store, .notch).frame(width: 1104, height: 760), "preview", at: UnitPoint(x: 0.5, y: 0.3))
            quiet += touch(notch(.today), "sphere", at: .center, drag: CGSize(width: 40, height: 10))
            quiet += touch(NaadiOnboarding(store: store, step: .place) {}.frame(width: 1512, height: 982), "map", at: UnitPoint(x: 0.5, y: 0.25), all: true)
            quiet += touch(sheet, "medal", at: .center, still: false)
            quiet += touch(sheet, "medal", at: .center, drag: CGSize(width: 90, height: 0), still: false)
        }
        if only == "touch" { exit(quiet == 0 ? 0 : 1) }
        for page in NaadiPage.allCases { quiet += feel(notch(page), "notch \(page)") }
        if only == "notch" { return }
        for step in [NaadiOnboarding.Step.hello, .tour, .date, .time, .place, .star] { quiet += feel(NaadiOnboarding(store: store, step: step) {}.frame(width: 1512, height: 982), "setup \(step)") }
        for (name, spot) in kinds {
            quiet += feel(home(store, spot).showing(read: whole).frame(width: 1104, height: 760), "window \(name)")
            quiet += feel(home(store, spot).words(spot, read: whole), "words \(name)")
        }
        for name in ["birth", "stars", "science", "sample", "award-star"] + (0..<7).map({ "tour-\($0)" }) {
            quiet += feel(home(store, .life, offers: [offer]).showing(name, read: whole).frame(width: 980, height: 760), "sheet \(name)")
        }
        quiet += feel(science, "science page")
        print("quiet buttons: \(quiet)")
        exit(quiet == 0 ? 0 : 1)
    }
    if CommandLine.arguments.dropFirst(2).contains(where: { "home-".hasPrefix($0) || "words-".hasPrefix($0) || $0.hasPrefix("home") || $0.hasPrefix("words") }) || CommandLine.arguments.count < 3 {
        let whole = try read()
        for (name, spot) in pages {
            try render(home(store, spot).showing(read: whole).alwaysActive().frame(width: 1104, height: 760), "home-" + name, folder, wait: 1)
            try render(home(store, spot).words(spot, read: whole), "words-" + name, folder, wait: 1)
        }
        try render(home(store, .life).showing(read: whole).frame(width: 904, height: 600), "home-small", folder, wait: 1)
        store.pick(.south)
        try render(home(store, .part(9)).showing(read: whole).frame(width: 1104, height: 760), "home-south", folder, wait: 1)
        store.pick(.north)
        // Someone who doesn't know their birth time.
        store.birth = BirthDetails(year: 1990, month: 1, day: 15, timeKnown: false, place: delhi)
        store.refresh(force: true, at: at(25, 9, 30))
        try render(home(store, .life).words(.life, read: try read()), "words-untimed", folder, wait: 1)
        store.birth = BirthDetails(year: 1947, month: 8, day: 15, hour: 0, minute: 0, place: delhi)
        store.refresh(force: true, at: at(25, 9, 30))
        for name in ["birth", "stars", "science", "sample", "award-star"] + (0..<7).map({ "tour-\($0)" }) {
            try render(home(store, .life, offers: [offer]).showing(name, read: whole).frame(width: 1104, height: 760), "home-sheet-\(name)", folder, wait: 1.5)
        }
        let nobody = NaadiStore(defaults: UserDefaults(suiteName: suite + ".empty")!, live: false)
        try render(home(nobody, .today).frame(width: 1104, height: 760), "home-empty", folder, wait: 1)
        try render(home(nobody, .you).frame(width: 1104, height: 760), "home-empty-you", folder, wait: 1)
    }
    for page in NaadiPage.allCases {
        for row in 0..<(page == .chart ? 13 : page == .today ? 5 : 7) { try render(notch(page).environment(\.menuRow, row), "row-\(page)-" + String(format: "%02d", row), folder) }
    }
    // The real settings window, title bar and all, off the edge of the screen.
    if CommandLine.arguments.count < 3 || CommandLine.arguments.dropFirst(2).contains(where: { "window-settings".hasPrefix($0) }) {
        let window = NSWindow(contentRect: NSRect(x: -4000, y: 0, width: 980, height: 760), styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.titlebarAppearsTransparent = true
        window.title = "Naadi Notch"
        window.dressForSettings(home(store, .life).environment(\.naadiStill, true))
        window.orderBack(nil)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 1.5))
        let whole = window.contentView!.superview!, bitmap = whole.bitmapImageRepForCachingDisplay(in: whole.bounds)!
        whole.cacheDisplay(in: whole.bounds, to: bitmap)
        try bitmap.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent("window-settings.png"))
        print("window-settings \(window.title) \(window.frame.size) toolbar items: \(window.toolbar?.items.count ?? -1)")
        window.close()
    }
    // Only when asked for by name: the window on a real screen, with real glass, pressed and photographed.
    if CommandLine.arguments.dropFirst(2).contains("live") {
        func shoot(_ window: NSWindow, _ name: String) {
            let camera = Process()
            camera.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            camera.arguments = ["-x", "-o", "-l\(window.windowNumber)", folder.appendingPathComponent(name + ".png").path]
            try? camera.run()
            camera.waitUntilExit()
            print(name, camera.terminationStatus)
        }
        func press(_ window: NSWindow, _ x: CGFloat, _ y: CGFloat, dragging: CGFloat = 0) {
            welcome(window.contentView)
            let steps: [(NSEvent.EventType, CGFloat)] = [(.leftMouseDown, 0)] + (dragging == 0 ? [] : (1...6).map { (.leftMouseDragged, CGFloat($0) / 6) }) + [(.leftMouseUp, 1)]
            for (kind, along) in steps {
                let at = NSPoint(x: x + dragging * along, y: window.frame.height - y)
                window.sendEvent(NSEvent.mouseEvent(with: kind, location: at, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!)
                RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.03))
            }
        }
        /// Pictures while something moves: the camera is slower than the motion, so several go off at once.
        func burst(_ window: NSWindow, _ name: String) {
            var cameras: [Process] = []
            for i in 0..<8 {
                let camera = Process()
                camera.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
                camera.arguments = ["-x", "-o", "-l\(window.windowNumber)", folder.appendingPathComponent("\(name)-\(i).png").path]
                try? camera.run()
                cameras.append(camera)
                RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
            }
            while cameras.contains(where: \.isRunning) { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05)) }
        }
        let screen = NSWorkspace.shared
        print("reduce transparency \(screen.accessibilityDisplayShouldReduceTransparency), reduce motion \(screen.accessibilityDisplayShouldReduceMotion)")
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate(ignoringOtherApps: true)
        for (name, spot) in kinds {
            let window = PretendWindow(contentRect: NSRect(x: 20, y: 20, width: 1104, height: 760), styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.appearance = NSAppearance(named: .darkAqua)
            window.title = "Naadi Notch"
            window.dressForSettings(home(store, spot).alwaysActive())
            window.makeKeyAndOrderFront(nil)
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 3))
            shoot(window, "live-\(name)")
            window.close()
        }
        for name in ["birth", "award-star", "tour-0"] {
            let window = PretendWindow(contentRect: NSRect(x: 20, y: 20, width: 1104, height: 760), styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.appearance = NSAppearance(named: .darkAqua)
            window.dressForSettings(home(store, .life).showing(name, read: try read()).alwaysActive())
            window.makeKeyAndOrderFront(nil)
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 3))
            shoot(window, "live-sheet-\(name)")
            window.close()
        }
        // From Life down to a planet, by its tile, while it moves.
        let window = PretendWindow(contentRect: NSRect(x: 20, y: 20, width: 1104, height: 760), styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.dressForSettings(home(store, .life))
        window.makeKeyAndOrderFront(nil)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 3))
        press(window, 300, 230)
        burst(window, "live-rising")
        store.spot = .planet(.saturn)
        burst(window, "live-flying")
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 1.5))
        shoot(window, "live-landed")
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
