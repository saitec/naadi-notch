//
//  NaadiSettingsView.swift
//  NaadiUI
//

import CoreLocation
import NaadiKit
import SwiftUI

public struct NaadiSettingsView: View {
    @ObservedObject var store: NaadiStore
    @State private var name = ""
    @State private var date = Calendar.current.date(from: DateComponents(year: 1995, month: 1, day: 1))!
    @State private var time = Calendar.current.date(from: DateComponents(year: 1995, month: 1, day: 1, hour: 12))!
    @State private var timeKnown = true
    @State private var birthPlace: Place?
    @State private var noteRefused = false

    public init(store: NaadiStore = .shared) {
        self.store = store
    }

    /// The Settings window outlives onboarding, so the form follows the store.
    /// The pickers work in this Mac's own zone; only their digits are read back,
    /// so a birth abroad is never shifted.
    private func load() {
        guard let birth = store.birth else { return }
        let calendar = Calendar(identifier: .gregorian)
        name = birth.name
        date = calendar.date(from: DateComponents(year: birth.year, month: birth.month, day: birth.day, hour: 12)) ?? date
        time = calendar.date(from: DateComponents(year: 2000, month: 1, day: 1, hour: birth.hour, minute: birth.minute)) ?? time
        timeKnown = birth.timeKnown
        birthPlace = birth.place
    }

    private var draft: BirthDetails? {
        guard let birthPlace else { return nil }
        // Gregorian on purpose: the Mac may be set to another calendar.
        let calendar = Calendar(identifier: .gregorian)
        let d = calendar.dateComponents([.year, .month, .day], from: date)
        let t = calendar.dateComponents([.hour, .minute], from: time)
        return BirthDetails(name: name.trimmingCharacters(in: .whitespaces), year: d.year!, month: d.month!, day: d.day!,
                            hour: t.hour!, minute: t.minute!, timeKnown: timeKnown, place: birthPlace)
    }

    public var body: some View {
        Form {
            Section {
                TextField("Name", text: $name, prompt: Text("Optional"))
                DatePicker("Birth date", selection: $date, in: Self.earliest...Date(), displayedComponents: .date)
                Toggle("I know my birth time", isOn: $timeKnown)
                if timeKnown {
                    DatePicker("Birth time", selection: $time, displayedComponents: .hourAndMinute)
                }
                PlaceField(label: "Birthplace", place: $birthPlace)
                HStack {
                    Spacer()
                    Button(store.birth == nil ? "Cast my chart" : "Update my chart") { store.birth = draft }
                        .buttonStyle(.borderedProminent)
                        .disabled(draft == nil || draft == store.birth)
                }
            } header: {
                Text("Your birth details")
            } footer: {
                Text("Stays on this Mac. Only the city name goes to Apple Maps.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            if let reading = store.reading {
                Section("Your chart") {
                    let chart = reading.chart
                    HStack(spacing: 0) {
                        ForEach(Graha.allCases, id: \.self) { graha in
                            let sign = Int(chart.longitudes[graha]! / 30)
                            VStack(spacing: 6) {
                                SmallSphere(graha: graha, size: 34)
                                Text(graha.english).font(.system(size: 11)).foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .help("\(graha.name) in \(Names.signs[sign]) (\(Names.signsEnglish[sign]))")
                        }
                    }
                    .padding(.vertical, 6)
                    LabeledContent("Birth star", value: chart.possibleNakshatras.map { Names.nakshatras[$0] }.joined(separator: " or ")
                                   + (chart.isMoonCertain ? ", pada \(chart.pada)" : ""))
                    LabeledContent("Moon sign", value: chart.possibleMoonSigns.map { "\(Names.signs[$0]) (\(Names.signsEnglish[$0]))" }.joined(separator: " or "))
                    LabeledContent("Rising sign", value: chart.lagnaSign.map { "\(Names.signs[$0]) (\(Names.signsEnglish[$0]))" } ?? "Needs a birth time")
                    if !chart.isMoonCertain {
                        Text("The Moon changed star or sign on your birth date. Readings use its midday position until you add a time.")
                            .font(.caption).foregroundStyle(.orange)
                    }
                }
            }
            if let error = store.errorText {
                Section { Text(error).foregroundStyle(.red) }
            }

            Section {
                PlaceField(label: "Where you are now", place: $store.place, fallback: store.birth?.place)
                if let place = store.todayPlace, place.timeZone.secondsFromGMT() != TimeZone.current.secondsFromGMT() {
                    Text("This Mac's clock is in a different time zone from \(place.name). Times below follow \(place.name).")
                        .font(.caption).foregroundStyle(.orange)
                }
                Picker("Ayanamsa", selection: $store.ayanamsa) {
                    ForEach(Ayanamsa.allCases) { Text($0.label).tag($0) }
                }
            } header: {
                Text("Today's panchang")
            } footer: {
                Text("Update your city when you travel. The day starts at its sunrise.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section {
                Toggle("Open the notch on Naadi", isOn: $store.isDefaultTab)
                Toggle("Show the Moon and day number when closed", isOn: $store.showWhenClosed)
                Toggle("Send the reading at sunrise", isOn: Binding(
                    get: { store.morningNote },
                    set: { on in Task { noteRefused = await !store.setMorningNote(on) } }))
                if noteRefused {
                    Text("Notifications are off for Naadi Notch. Turn them on in System Settings, Notifications.")
                        .font(.caption).foregroundStyle(.orange)
                }
            } header: {
                Text("In the notch")
            } footer: {
                Text("Timings are astronomy. Meanings are tradition, not advice.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Naadi")
        .onAppear(perform: load)
        .onChange(of: store.birth) { load() }
    }

    static let earliest = Calendar(identifier: .gregorian).date(from: DateComponents(year: 1800, month: 1, day: 2))!
}

/// Type a city, press Return, pick a match. Coordinates can be typed instead.
struct PlaceField: View {
    let label: String
    @Binding var place: Place?
    var fallback: Place?

    @State private var query = ""
    @State private var matches: [Place] = []
    @State private var message: String?
    @State private var searching = false
    @State private var editing = false

    var body: some View {
        if let shown = place ?? fallback, !editing {
            LabeledContent(label) {
                HStack {
                    VStack(alignment: .trailing) {
                        Text(shown.name)
                        Text(String(format: "%.3f, %.3f · %@", shown.latitude, shown.longitude, shown.timeZoneID))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Button("Change") { editing = true }
                }
            }
        } else {
            HStack {
                TextField(label, text: $query, prompt: Text("City, or latitude, longitude")).onSubmit(search)
                if searching { ProgressView().controlSize(.small) } else { Button("Find", action: search).disabled(query.isEmpty) }
                if editing { Button("Cancel") { reset() } }
            }
            if let message { Text(message).font(.caption).foregroundStyle(.orange) }
            ForEach(matches, id: \.self) { match in
                Button { place = match; reset() } label: {
                    HStack {
                        Text(match.name)
                        Spacer()
                        Text(match.timeZoneID).foregroundStyle(.secondary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func reset() {
        (query, matches, message, editing) = ("", [], nil, false)
    }

    private func search() {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty, !searching else { return }
        (searching, message, matches) = (true, nil, [])
        Task {
            defer { searching = false }
            do { matches = try await PlaceFinder.find(text) } catch { message = error.localizedDescription }
        }
    }
}

enum PlaceFinder {
    struct Failure: LocalizedError { let errorDescription: String? }

    /// Accepts a city name, or "latitude, longitude".
    static func find(_ text: String) async throws -> [Place] {
        let geocoder = CLGeocoder()
        let numbers = text.split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
        let marks: [CLPlacemark]
        do {
            if numbers.count == 2, abs(numbers[0]) <= 90, abs(numbers[1]) <= 180 {
                marks = try await geocoder.reverseGeocodeLocation(CLLocation(latitude: numbers[0], longitude: numbers[1]))
            } else {
                marks = try await geocoder.geocodeAddressString(text)
            }
        } catch {
            throw Failure(errorDescription: (error as? CLError)?.code == .network ? "You seem to be offline" : "No match. Add the country?")
        }
        let places: [Place] = marks.compactMap { mark in
            guard let location = mark.location, let zone = mark.timeZone else { return nil }
            var parts: [String] = []
            for part in [mark.locality ?? mark.name, mark.administrativeArea, mark.country].compactMap({ $0 }) where !parts.contains(part) {
                parts.append(part)
            }
            return Place(name: parts.joined(separator: ", "), latitude: location.coordinate.latitude,
                         longitude: location.coordinate.longitude, timeZoneID: zone.identifier)
        }
        if places.isEmpty { throw Failure(errorDescription: "No match. Add the country?") }
        return places
    }
}
