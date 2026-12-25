//
//  Places.swift
//  NaadiUI
//
//  Finding a place: a list as you type, a pasted latitude and longitude, or a
//  pin on the map. Every result carries its own coordinates and time zone.
//

import MapKit
import NaadiKit
import SwiftUI

@MainActor
public enum PlaceFinder {
    struct Failure: LocalizedError { let errorDescription: String? }

    /// Cities and towns that match, best first. Coordinates give exactly one place.
    public static func find(_ text: String) async throws -> [Place] {
        if let spot = Coordinate.parse(text) { return [try await at(spot.latitude, spot.longitude)] }
        if let kept = kept[text] { return kept }
        let guesses = await Completer().results(for: text).prefix(5)
        var places: [Place] = []
        try await withThrowingTaskGroup(of: (Int, Place?).self) { group in
            for (i, guess) in guesses.enumerated() {
                let request = MKLocalSearch.Request(completion: guess)
                group.addTask { @MainActor in
                    guard let item = try? await MKLocalSearch(request: request).start().mapItems.first else { return (i, nil) }
                    return (i, await place(item.placemark, zone: item.timeZone))
                }
            }
            var found: [(Int, Place)] = []
            for try await (i, place) in group { if let place { found.append((i, place)) } }
            places = found.sorted { $0.0 < $1.0 }.map(\.1)
        }
        try Task.checkCancellation()
        if places.isEmpty {
            do {
                for mark in try await CLGeocoder().geocodeAddressString(text) { if let place = await place(mark, zone: mark.timeZone) { places.append(place) } }
            } catch { throw failure(error) }
        }
        places = places.reduce(into: []) { list, one in if !list.contains(where: { $0.name == one.name }) { list.append(one) } }
        if places.isEmpty { throw Failure(errorDescription: "No match. Add the country, or paste its latitude and longitude.") }
        if kept.count > 60 { kept.removeAll() }
        kept[text] = places
        return places
    }
    private static var kept: [String: [Place]] = [:]

    /// The exact spot given, named after the nearest town.
    public static func at(_ latitude: Double, _ longitude: Double) async throws -> Place {
        do {
            let marks = try await CLGeocoder().reverseGeocodeLocation(CLLocation(latitude: latitude, longitude: longitude))
            guard let mark = marks.first, let zone = mark.timeZone else { throw Failure(errorDescription: "No town there. Try nearer land.") }
            return Place(name: name(mark) ?? "Your pin", latitude: latitude, longitude: longitude, timeZoneID: zone.identifier)
        } catch let error as Failure { throw error } catch { throw failure(error) }
    }

    private static func failure(_ error: Error) -> Error {
        if error is CancellationError { return error }
        return Failure(errorDescription: (error as? CLError)?.code == .network ? "You seem to be offline." : "No match. Add the country, or paste its latitude and longitude.")
    }

    private static func place(_ mark: CLPlacemark, zone: TimeZone?) async -> Place? {
        guard let spot = mark.location?.coordinate, let name = name(mark, district: true) else { return nil }
        var zone = zone ?? mark.timeZone
        if zone == nil { zone = try? await CLGeocoder().reverseGeocodeLocation(CLLocation(latitude: spot.latitude, longitude: spot.longitude)).first?.timeZone }
        return zone.map { Place(name: name, latitude: spot.latitude, longitude: spot.longitude, timeZoneID: $0.identifier) }
    }

    private static func name(_ mark: CLPlacemark, district: Bool = false) -> String? {
        var parts: [String] = []
        for part in [district ? mark.subLocality : nil, mark.locality ?? mark.name, mark.administrativeArea, mark.country].compactMap({ $0 }) where !parts.contains(part) { parts.append(part) }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }
}

/// One question to Apple's place suggestions, one answer back.
@MainActor
private final class Completer: NSObject, @preconcurrency MKLocalSearchCompleterDelegate {
    private let completer = MKLocalSearchCompleter()
    private var answer: CheckedContinuation<[MKLocalSearchCompletion], Never>?

    func results(for text: String) async -> [MKLocalSearchCompletion] {
        completer.delegate = self
        completer.resultTypes = .address
        completer.region = MKCoordinateRegion(.world)
        if #available(macOS 15.0, *) { completer.addressFilter = MKAddressFilter(including: [.locality, .subLocality, .subAdministrativeArea]) }
        return await withCheckedContinuation { waiting in
            answer = waiting
            completer.queryFragment = text
            Task { try? await Task.sleep(for: .seconds(4)); reply([]) }
        }
    }

    private func reply(_ results: [MKLocalSearchCompletion]) {
        answer?.resume(returning: results)
        answer = nil
    }
    func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) { reply(completer.results) }
    func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) { reply([]) }
}

extension Place {
    var shortName: String { name.split(separator: ",").first.map(String.init) ?? name }
    var region: String { name.split(separator: ",").dropFirst().joined(separator: ",").trimmingCharacters(in: .whitespaces) }
    /// "12.9716° N, 77.5946° E"
    var coordinates: String {
        String(format: "%.4f° %@, %.4f° %@", abs(latitude), latitude < 0 ? "S" : "N", abs(longitude), longitude < 0 ? "W" : "E")
    }
}

/// A field with the list under it. The map behind belongs to the whole window.
struct PlacePicker: View {
    @Binding var place: Place?
    @Binding var camera: MapCameraPosition
    @Binding var message: String?
    @State private var query: String
    @State private var matches: [Place]
    @State private var searching = false
    @FocusState private var focused: Bool

    init(place: Binding<Place?>, camera: Binding<MapCameraPosition>, message: Binding<String?>, query: String = "", matches: [Place] = []) {
        (_place, _camera, _message) = (place, camera, message)
        _query = State(initialValue: query)
        _matches = State(initialValue: matches)
    }

    var body: some View {
        VStack(spacing: 8) {
            field
            list
            Spacer(minLength: 0).allowsHitTesting(false)
            HStack { Spacer(); status }
        }
        .onChange(of: place) { if let place, query != place.shortName { (query, matches) = (place.shortName, []) } }
        .onAppear {
            focused = true
            if let place { show(place) }
        }
        .task(id: query) {
            let text = query.trimmingCharacters(in: .whitespaces)
            guard place == nil, text.count > 2, matches.isEmpty || !text.isEmpty else { return }
            do {
                try await Task.sleep(for: .milliseconds(350))
                searching = true
                let found = try await PlaceFinder.find(text)
                try Task.checkCancellation()
                searching = false
                Coordinate.parse(text) != nil ? choose(found[0]) : (matches = found)
            } catch {
                guard !Task.isCancelled else { return }
                (searching, matches, message) = (false, [], error.localizedDescription)
            }
        }
    }

    private var field: some View {
        HStack(spacing: 12) {
            Image(systemName: "mappin.and.ellipse").font(.system(size: 18, weight: .medium)).foregroundStyle(Ink.soft)
            TextField("Birthplace", text: $query, prompt: Text(""))
                .background(alignment: .leading) {
                    if query.isEmpty { Text("City, or latitude, longitude").foregroundStyle(.white.opacity(0.35)).allowsHitTesting(false).accessibilityHidden(true) }
                }
                .textFieldStyle(.plain).labelsHidden()
                .font(.system(size: 20, weight: .semibold)).focused($focused)
                .onSubmit { if let first = matches.first { choose(first) } }
                .onChange(of: query) {
                    guard query != place?.shortName else { return }
                    (place, message) = (nil, nil)
                    if query.isEmpty { matches = [] }
                }
            if searching { ProgressView().controlSize(.small) } else if place != nil {
                Image(systemName: "checkmark.circle.fill").font(.system(size: 20, weight: .semibold)).foregroundStyle(Ink.good)
            } else if !query.isEmpty {
                Button { query = "" } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 17)).foregroundStyle(Ink.soft) }
                    .buttonStyle(.plain).accessibilityLabel("Clear")
            }
        }
        .padding(.horizontal, 18).frame(height: 56)
        .background(Ink.card, in: .rect(cornerRadius: 20, style: .continuous))
    }

    @ViewBuilder private var list: some View {
        if place == nil, !matches.isEmpty {
            VStack(spacing: 2) {
                ForEach(matches.prefix(5), id: \.self) { match in
                    Button { choose(match) } label: { PlaceRow(place: match) }.buttonStyle(.plain)
                }
            }
            .padding(6)
            .background(Color(white: 0.16), in: .rect(cornerRadius: 20, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.white.opacity(0.10)) }
            .shadow(color: .black.opacity(0.35), radius: 12, y: 6)
            .transition(.opacity)
        }
    }

    private var status: some View {
        VStack(alignment: .trailing, spacing: 1) {
            if let place {
                Text(place.coordinates).font(.system(size: 13, weight: .semibold)).monospacedDigit().textSelection(.enabled)
                Text(place.region.isEmpty ? place.timeZoneID : place.region).font(.system(size: 11)).foregroundStyle(Ink.soft)
            } else if let message {
                Text(message).font(.system(size: 12, weight: .medium)).foregroundStyle(Ink.mild).lineLimit(2)
            } else {
                Text("Or click the Earth to drop a pin").font(.system(size: 12, weight: .medium))
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 7)
        .background(.black.opacity(0.75), in: .rect(cornerRadius: 12, style: .continuous))
    }

    private func choose(_ match: Place) {
        (place, matches, message, query) = (match, [], nil, match.shortName)
        show(match)
    }

    private func show(_ match: Place) {
        query = match.shortName
        withAnimation(.smooth(duration: 2.2)) {
            camera = .camera(MapCamera(centerCoordinate: .init(latitude: match.latitude, longitude: match.longitude), distance: 90_000))
        }
    }
}

/// The Earth from space. It flies down to the place you choose; a click drops a pin.
struct PlaceMap: View {
    @Binding var place: Place?
    @Binding var camera: MapCameraPosition
    @Binding var message: String?

    static let globe = MapCameraPosition.camera(MapCamera(centerCoordinate: .init(latitude: 14, longitude: 78), distance: 24_000_000))

    var body: some View {
        MapReader { reader in
            Map(position: $camera, interactionModes: [.pan, .zoom]) {
                if let place {
                    Marker(place.shortName, coordinate: CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude)).tint(Ink.accent)
                }
            }
            .mapStyle(.imagery(elevation: .realistic))
            .mapControlVisibility(.hidden)
            .onTapGesture { point in
                if let spot = reader.convert(point, from: .local) { drop(spot) }
            }
        }
        .overlay { Color.black.opacity(place == nil ? 0.10 : 0.45).allowsHitTesting(false) }
        .ignoresSafeArea()
    }

    private func drop(_ spot: CLLocationCoordinate2D) {
        (place, message) = (nil, "Finding that spot")
        Task {
            do { (place, message) = (try await PlaceFinder.at(spot.latitude, spot.longitude), nil) } catch { message = error.localizedDescription }
        }
    }
}

struct PlaceRow: View {
    let place: Place
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(place.shortName).font(.system(size: 15, weight: .semibold))
                Text(place.region).font(.system(size: 12)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Text(place.coordinates).font(.system(size: 11, weight: .medium)).monospacedDigit().foregroundStyle(.secondary)
        }
        .lineLimit(1).padding(.horizontal, 12).frame(height: 44)
        .background(hovering ? Color.primary.opacity(0.10) : .clear, in: .rect(cornerRadius: 14, style: .continuous))
        .contentShape(.rect).onHover { hovering = $0 }
    }
}
