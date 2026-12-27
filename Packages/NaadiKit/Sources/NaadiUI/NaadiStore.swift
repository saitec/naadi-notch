//
//  NaadiStore.swift
//  NaadiUI
//
//  Holds the birth details (on this Mac only), keeps the reading current, and
//  schedules the optional morning note.
//

import AppKit
import Combine
import NaadiKit
import SwiftUI
import UserNotifications

@MainActor
public final class NaadiStore: ObservableObject {
    public static let shared = NaadiStore()

    @Published public private(set) var reading: DayReading? {
        didSet { if reading?.chart.longitudes != analysis?.chart.longitudes { analysis = reading.map { ChartAnalysis($0.chart) } } }
    }
    /// The birth chart read whole.
    public private(set) var analysis: ChartAnalysis?
    /// Where the window should go next. The window clears it.
    @Published public var spot: Spot?
    @Published public private(set) var errorText: String?
    /// Ticks twice a minute while the app runs, so "now" markers move.
    @Published public private(set) var now = Date()

    @Published public var birth: BirthDetails? { didSet { save(birth, "naadi.birth"); refresh(force: true) } }
    /// Where the person is today. Sunrise, and so the whole day, depends on it.
    @Published public var place: Place? { didSet { save(place, "naadi.place"); refresh(force: true) } }
    @Published public var ayanamsa: Ayanamsa { didSet { save(ayanamsa, "naadi.ayanamsa"); refresh(force: true) } }
    /// Plain English, or Tamil or Hindi: names, script and calendar.
    @Published public var tradition: Tradition { didSet { save(tradition, "naadi.tradition") } }
    /// Drawn the southern or the northern way. Follows the tradition until picked.
    @Published public var chartStyle: ChartStyle { didSet { save(chartStyle, "naadi.chartStyle") } }
    @Published public var isDefaultTab: Bool { didSet { defaults.set(isDefaultTab, forKey: "naadi.defaultTab") } }
    @Published public var showWhenClosed: Bool { didSet { defaults.set(showWhenClosed, forKey: "naadi.closed") } }
    @Published public private(set) var morningNote: Bool { didSet { defaults.set(morningNote, forKey: "naadi.morningNote") } }

    private let defaults: UserDefaults
    private var timer: Timer?
    private var wake: AnyCancellable?

    public init(defaults: UserDefaults = .standard, live: Bool = true) {
        self.defaults = defaults
        func load<T: Decodable>(_ key: String) -> T? {
            defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
        }
        birth = load("naadi.birth")
        place = load("naadi.place")
        ayanamsa = load("naadi.ayanamsa") ?? .lahiri
        let tradition = load("naadi.tradition") ?? Tradition.english
        self.tradition = tradition
        chartStyle = load("naadi.chartStyle") ?? tradition.chart
        isDefaultTab = defaults.object(forKey: "naadi.defaultTab") as? Bool ?? true
        showWhenClosed = defaults.object(forKey: "naadi.closed") as? Bool ?? true
        morningNote = defaults.bool(forKey: "naadi.morningNote")
        refresh(force: true)
        guard live else { return }
        let timer = Timer(timeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
        timer.tolerance = 5
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        wake = NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didWakeNotification)
            .merge(with: NotificationCenter.default.publisher(for: .NSSystemClockDidChange))
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in Task { @MainActor in self?.refresh(force: true) } }
    }

    private func save<T: Encodable>(_ value: T?, _ key: String) {
        defaults.set(value.flatMap { try? JSONEncoder().encode($0) }, forKey: key)
    }

    /// Changes the words and the calendar, and the chart with them.
    public func use(_ tradition: Tradition) {
        self.tradition = tradition
        if !defaults.bool(forKey: "naadi.chartPicked") { chartStyle = tradition.chart }
    }

    /// Someone chose how their chart is drawn, so a change of language leaves it alone from now on.
    public func pick(_ style: ChartStyle) {
        defaults.set(true, forKey: "naadi.chartPicked")
        chartStyle = style
    }

    public var todayPlace: Place? { place ?? birth?.place }

    /// Recomputes when the panchang day has turned, or when forced.
    public func refresh(force: Bool = false, at date: Date = Date()) {
        now = date
        guard let birth, let place = todayPlace else {
            reading = nil
            errorText = nil
            return
        }
        if !force, let reading, reading.panchang.window.contains(date) { return }
        do {
            reading = try Naadi.reading(at: date, place: place, birth: birth, ayanamsa: ayanamsa)
            errorText = nil
        } catch {
            reading = nil
            errorText = error.localizedDescription
        }
        if morningNote { scheduleNotes() }
    }

    // MARK: - Morning note

    /// Returns false when macOS notifications are refused for this app.
    @discardableResult
    public func setMorningNote(_ on: Bool) async -> Bool {
        guard on else {
            morningNote = false
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: Self.noteIDs)
            return true
        }
        let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
        morningNote = granted
        if granted { scheduleNotes() }
        return granted
    }

    private static let noteIDs = (0..<7).map { "naadi.morning.\($0)" }

    /// Queues the next week, so the note still arrives after a few days away.
    private func scheduleNotes() {
        guard let birth, let place = todayPlace else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: Self.noteIDs)
        guard let chart = try? BirthChart(birth, ayanamsa: ayanamsa) else { return }
        for (offset, id) in Self.noteIDs.enumerated() {
            guard let day = place.calendar.date(byAdding: .day, value: offset, to: now),
                  let panchang = try? Panchang(on: day, at: place, ayanamsa: ayanamsa),
                  panchang.sunrise > now,
                  let reading = try? DayReading(panchang: panchang, chart: chart, ayanamsa: ayanamsa) else { continue }
            let content = UNMutableNotificationContent()
            content.title = reading.headline
            content.body = reading.noteBody
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: panchang.sunrise.timeIntervalSince(now), repeats: false)
            center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
    }
}

extension DayReading {
    var noteBody: String {
        let rahu = panchang.muhurtas.first { $0.kind == .rahu }!.window
        let clock = Clock(panchang)
        return "Wear \(colours.map { $0.name.lowercased() }.joined(separator: " or ")). "
            + "Numbers \(numbers.map(String.init).joined(separator: ", ")). Rahu Kaal \(clock.range(rahu))."
    }
}

/// Times in the zone of the place the panchang was cast for.
struct Clock {
    private let panchang: Panchang
    private let formatter = DateFormatter()

    init(_ panchang: Panchang) {
        self.panchang = panchang
        formatter.timeZone = panchang.place.timeZone
        formatter.dateStyle = .none
        formatter.timeStyle = .short
    }

    /// A time that falls on the next calendar date carries its weekday.
    func time(_ date: Date) -> String {
        let days = panchang.place.calendar.dateComponents([.day], from: panchang.civilDate, to: date).day ?? 0
        guard days > 0 else { return formatter.string(from: date) }
        var day = Date.FormatStyle.dateTime.weekday(.abbreviated)
        day.timeZone = panchang.place.timeZone
        return formatter.string(from: date) + " " + date.formatted(day)
    }

    /// Start times on the bar: "11:03", no AM or PM.
    func short(_ date: Date) -> String {
        let parts = panchang.place.calendar.dateComponents([.hour, .minute], from: date)
        let is12 = (DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current) ?? "").contains("a")
        let hour = is12 ? (parts.hour! + 11) % 12 + 1 : parts.hour!
        return "\(hour):" + String(format: "%02d", parts.minute!)
    }

    func range(_ window: TimeWindow) -> String {
        "\(formatter.string(from: window.start)) – \(time(window.end))"
    }
}
