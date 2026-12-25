//
//  NaadiOnboarding.swift
//  NaadiUI
//
//  Three questions, one a screen, then your star. The sky behind each answer
//  is the answer: the Moon on your birth night, the light at your birth hour,
//  the place on the map.
//

import MapKit
import NaadiKit
import SwiftUI

public struct NaadiOnboarding: View {
    public enum Step: Int, CaseIterable, Sendable { case hello, date, time, place, star }

    @ObservedObject var store: NaadiStore
    let onDone: () -> Void

    @State private var step: Step
    /// One moment for both pickers, in this Mac's own zone. Only its digits are used.
    @State private var date = Calendar(identifier: .gregorian).date(from: DateComponents(year: 1995, month: 1, day: 12, hour: 6))!
    @State private var timeKnown = true
    @State private var place: Place?
    @State private var camera = MapCameraPosition.region(MKCoordinateRegion(center: .init(latitude: 21, longitude: 79), span: .init(latitudeDelta: 32, longitudeDelta: 32)))

    public init(store: NaadiStore = .shared, step: Step = .hello, onDone: @escaping () -> Void) {
        self.store = store
        _step = State(initialValue: step)
        self.onDone = onDone
    }

    private static let calendar = Calendar(identifier: .gregorian)
    private var hour: Double { Double(Self.calendar.component(.hour, from: date)) + Double(Self.calendar.component(.minute, from: date)) / 60 }
    private var ready: Bool { step != .place || place != nil }

    public var body: some View { content.alwaysActive() }

    @ViewBuilder private var content: some View {
        VStack(spacing: 0) {
            Group {
                switch step {
                case .hello: hello
                case .date: dateScreen
                case .time: timeScreen
                case .place: placeScreen
                case .star: star
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .transition(.asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .leading)).combined(with: .opacity))
            .id(step)
            Button(action: advance) {
                Text(step == .hello ? "Begin" : step == .star ? "Show me today" : "Next")
                    .font(.title.bold()).frame(maxWidth: .infinity).padding(.vertical, 18)
            }
            .buttonStyle(BigButton())
            .keyboardShortcut(ready ? .defaultAction : nil)
            .disabled(!ready)
            .padding(.top, 20)
        }
        .padding(.horizontal, 36).padding(.top, 44).padding(.bottom, 34)
        .overlay(alignment: .topLeading) {
            if step != .hello && step != .star {
                Button { move(-1) } label: { Image(systemName: "chevron.left").font(.title2.bold()).padding(6) }
                .plainGlassButton().buttonBorderShape(.circle).tint(nil as Color?).padding(.top, 24).padding(.leading, 24)
                .accessibilityLabel("Back")
            }
        }
        .background {
            if step == .place {
                PlaceMap(place: place, camera: $camera).transition(.opacity)
            } else {
                Studio(hour: step == .time && timeKnown ? hour : nil)
            }
        }
        .foregroundStyle(.white)
        .preferredColorScheme(.dark)
        .tint(Ink.saffron)
    }

    // MARK: Screens

    private var hello: some View {
        VStack(spacing: 0) {
            LiveMoon(elongation: 100, arrives: true).frame(maxWidth: .infinity, maxHeight: .infinity).padding(.horizontal, -36)
            title("नाडी", "Naadi", 132)
        }
    }

    private var dateScreen: some View {
        VStack(spacing: 0) {
            title("जन्म", "Your birthday")
            LiveMoon(elongation: MoonPhase.angle(at: date)).frame(maxHeight: .infinity).padding(.vertical, 4)
            DatePicker("Birthday", selection: $date, in: NaadiSettingsView.earliest...Date(), displayedComponents: .date)
                .datePickerStyle(.stepperField).labelsHidden().fixedSize().scaleEffect(2.4).frame(height: 90)
        }
    }

    private var timeScreen: some View {
        VStack(spacing: 0) {
            title("समय", "Your birth time")
            Spacer()
            DatePicker("Birth time", selection: $date, displayedComponents: .hourAndMinute)
                .datePickerStyle(.stepperField).labelsHidden().fixedSize().scaleEffect(3.4).frame(height: 130)
            .disabled(!timeKnown).opacity(timeKnown ? 1 : 0.2)
            Spacer()
            Toggle("Not sure", isOn: Binding(get: { !timeKnown }, set: { on in withAnimation(.smooth) { timeKnown = !on } }))
                .toggleStyle(.switch).controlSize(.large).font(.title2.bold())
        }
    }

    private var placeScreen: some View {
        VStack(spacing: 20) {
            title("स्थान", "Your birthplace")
            PlacePicker(place: $place, camera: $camera)
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private var star: some View {
        if let reading = store.reading {
            let chart = reading.chart
            VStack(spacing: 0) {
                LiveMoon(elongation: MoonPhase.angle(at: date)).frame(maxHeight: .infinity).padding(.horizontal, -36)
                if chart.isMoonCertain {
                    title(Names.nakshatrasDevanagari[chart.nakshatra], "Your star is \(Names.nakshatras[chart.nakshatra])", 112)
                } else {
                    title(Names.signsDevanagari[chart.moonSign], "Your Moon is in \(Names.signsEnglish[chart.moonSign])", 112)
                }
            }
        } else {
            ContentUnavailableView("No chart yet", systemImage: "moon.zzz", description: Text(store.errorText ?? ""))
        }
    }

    private func title(_ word: String, _ english: String, _ size: CGFloat = 76) -> some View {
        VStack(spacing: -4) {
            Text(word).font(.display(size)).lineLimit(1).minimumScaleFactor(0.35).fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)
            Text(english).font(.system(size: 19, weight: .semibold, design: .rounded)).foregroundStyle(.white.opacity(0.75))
        }
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }

    // MARK: Moving on

    private func advance() {
        if step == .place, let place {
            let d = Self.calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            store.birth = BirthDetails(year: d.year!, month: d.month!, day: d.day!, hour: timeKnown ? d.hour! : 12, minute: timeKnown ? d.minute! : 0, timeKnown: timeKnown, place: place)
        }
        step == .star ? onDone() : move(1)
    }

    private func move(_ by: Int) {
        guard let next = Step(rawValue: step.rawValue + by) else { return }
        withAnimation(.smooth(duration: 0.45)) { step = next }
    }
}

/// The map behind the question. It flies to the city you choose.
struct PlaceMap: View {
    let place: Place?
    @Binding var camera: MapCameraPosition

    var body: some View {
        Map(position: $camera, interactionModes: []) {
            if let place {
                Marker(place.shortName, coordinate: CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude)).tint(Ink.saffron)
            }
        }
        .mapStyle(.imagery(elevation: .realistic))
        .mapControlVisibility(.hidden)
        .overlay { Color.black.opacity(0.35) }
        .ignoresSafeArea()
    }
}

/// One big field. Return finds the city.
struct PlacePicker: View {
    @Binding var place: Place?
    @Binding var camera: MapCameraPosition
    @State private var query = ""
    @State private var matches: [Place] = []
    @State private var message: String?
    @State private var searching = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                TextField("City", text: $query).textFieldStyle(.plain)
                    .font(.system(size: 34, weight: .bold, design: .rounded)).focused($focused).onSubmit(search)
                    .onChange(of: query) { if query != place?.shortName { place = nil } }
                Button(action: search) {
                    if searching { ProgressView().controlSize(.small) } else {
                        Image(systemName: place == nil ? "magnifyingglass" : "checkmark").font(.system(size: 22, weight: .bold))
                    }
                }
                .buttonStyle(.plain).foregroundStyle(place == nil ? .white.opacity(0.6) : Ink.saffron).frame(width: 30)
                .accessibilityLabel("Find")
            }
            .padding(.horizontal, 24).frame(height: 68)
            .glass(Capsule())
            if matches.count > 1 || message != nil {
                VStack(alignment: .leading, spacing: 0) {
                    if let message { Text(message).foregroundStyle(Ink.saffron).padding(16) }
                    ForEach(matches.prefix(4), id: \.self) { match in
                        Button { choose(match) } label: {
                            Text(match.name).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading).padding(16).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .glass(RoundedRectangle(cornerRadius: 24, style: .continuous))
            }
        }
        .onAppear { focused = true; if let place { query = place.shortName; choose(place) } }
    }

    private func choose(_ match: Place) {
        (place, matches, query) = (match, [], match.shortName)
        withAnimation(.smooth(duration: 1.2)) {
            camera = .region(MKCoordinateRegion(center: .init(latitude: match.latitude, longitude: match.longitude), span: .init(latitudeDelta: 1.2, longitudeDelta: 1.2)))
        }
    }

    private func search() {
        guard place == nil, !searching, !query.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        (message, matches, searching) = (nil, [], true)
        Task {
            defer { searching = false }
            do {
                let found = try await PlaceFinder.find(query)
                found.count == 1 ? choose(found[0]) : (matches = found)
            } catch { message = error.localizedDescription }
        }
    }
}

extension Place {
    var shortName: String { name.split(separator: ",").first.map(String.init) ?? name }
}

/// Graphite backdrop, or the light at a given hour.
struct Studio: View {
    var hour: Double?

    var body: some View {
        colour.ignoresSafeArea().animation(.smooth(duration: 0.4), value: hour)
    }

    /// Flat, by the hour of birth: night, dawn or dusk, day.
    private var colour: Color {
        guard let hour else { return Color(red: 0.11, green: 0.11, blue: 0.125) }
        if abs(hour - 6) < 1.5 || abs(hour - 18) < 1.5 { return Color(red: 0.42, green: 0.17, blue: 0.16) }
        return (7.5...16.5).contains(hour) ? Color(red: 0.16, green: 0.35, blue: 0.52) : Color(red: 0.07, green: 0.08, blue: 0.18)
    }
}
