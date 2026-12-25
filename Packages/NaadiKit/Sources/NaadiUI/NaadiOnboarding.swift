//
//  NaadiOnboarding.swift
//  NaadiUI
//
//  Three questions, one a screen, then your star. The picture on each screen is
//  the answer: the Moon on your birth night, the Sun or Moon at your birth hour,
//  the place on the map. Laid out like Gibbon's setup: one column from the left,
//  a badge and step ticks on top, Back and Continue at the bottom.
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
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                SmallSphere(graha: .moon, elongation: 100, size: 30).opacity(step == .hello ? 0 : 1)
                Spacer()
                StepTicks(step: step)
            }
            .frame(height: 30)
            Group {
                switch step {
                case .hello: hello
                case .date: dateScreen
                case .time: timeScreen
                case .place: placeScreen
                case .star: star
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.top, 16)
            .id(step)
            HStack {
                if step != .hello {
                    Button { move(-1) } label: {
                        Label("Back", systemImage: "chevron.left").font(.system(size: 15, weight: .medium)).padding(.vertical, 8).padding(.trailing, 12).contentShape(.rect)
                    }
                    .buttonStyle(.plain).foregroundStyle(Ink.soft)
                }
                Spacer()
                Button(step == .hello ? "Get Started" : step == .star ? "Show me today" : "Continue", action: advance)
                    .buttonStyle(BigButton())
                    .keyboardShortcut(ready ? .defaultAction : nil)
                    .disabled(!ready)
            }
            .padding(.top, 24)
        }
        .padding(.horizontal, 44).padding(.top, 40).padding(.bottom, 30)
        .background(Ink.panel.ignoresSafeArea())
        .foregroundStyle(Ink.words)
        .preferredColorScheme(.dark)
        .tint(Ink.accent)
    }

    // MARK: Screens

    private var hello: some View {
        VStack(alignment: .leading, spacing: 0) {
            Sphere(elongation: 100, arrives: true).frame(maxWidth: .infinity, maxHeight: .infinity).padding(.horizontal, -30)
            title("नाडी", "Naadi", 120)
        }
    }

    private var dateScreen: some View {
        VStack(alignment: .leading, spacing: 0) {
            title("जन्म", "Your birthday")
            Sphere(elongation: MoonPhase.angle(at: date)).frame(maxWidth: .infinity, maxHeight: .infinity).padding(.vertical, 6)
            card {
                DatePicker("Birthday", selection: $date, in: NaadiSettingsView.earliest...Date(), displayedComponents: .date)
                    .datePickerStyle(.stepperField).labelsHidden().fixedSize().scaleEffect(2.2)
            }
        }
    }

    private var timeScreen: some View {
        VStack(alignment: .leading, spacing: 0) {
            title("समय", "Your birth time")
            ZStack {
                if !timeKnown || (6..<18).contains(hour) { Sphere(.sun).padding(-20).transition(.blurReplace) }
                else { Sphere(elongation: MoonPhase.angle(at: date)).transition(.blurReplace) }
            }
            .animation(.smooth, value: hour)
            .frame(maxWidth: .infinity, maxHeight: .infinity).padding(.vertical, 6)
            card {
                DatePicker("Birth time", selection: $date, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.stepperField).labelsHidden().fixedSize().scaleEffect(2.2)
            }
            .disabled(!timeKnown).opacity(timeKnown ? 1 : 0.35)
            Toggle(isOn: Binding(get: { !timeKnown }, set: { on in withAnimation(.smooth) { timeKnown = !on } })) {
                Text("Not sure").frame(maxWidth: .infinity, alignment: .leading)
            }
            .toggleStyle(.switch).font(.system(size: 15, weight: .medium))
            .padding(.horizontal, 16).frame(height: 48).background(Ink.wash, in: .rect(cornerRadius: 14, style: .continuous))
            .padding(.top, 8)
        }
    }

    private var placeScreen: some View {
        VStack(alignment: .leading, spacing: 0) {
            title("स्थान", "Your birthplace")
            PlacePicker(place: $place, camera: $camera).padding(.top, 20).zIndex(1)
            PlaceMap(place: place, camera: $camera).clipShape(.rect(cornerRadius: 22, style: .continuous)).padding(.top, 8)
        }
    }

    @ViewBuilder
    private var star: some View {
        if let reading = store.reading {
            let chart = reading.chart
            VStack(alignment: .leading, spacing: 0) {
                Sphere(elongation: MoonPhase.angle(at: date)).frame(maxWidth: .infinity, maxHeight: .infinity).padding(.horizontal, -30)
                if chart.isMoonCertain {
                    title(Names.nakshatrasDevanagari[chart.nakshatra], "Your star is \(Names.nakshatras[chart.nakshatra])", 100)
                } else {
                    title(Names.signsDevanagari[chart.moonSign], "Your Moon is in \(Names.signsEnglish[chart.moonSign])", 100)
                }
            }
        } else {
            ContentUnavailableView("No chart yet", systemImage: "moon.zzz", description: Text(store.errorText ?? ""))
        }
    }

    private func title(_ word: String, _ english: String, _ size: CGFloat = 72) -> some View {
        VStack(alignment: .leading, spacing: -size * 0.12) {
            Text(word).font(.display(size)).lineLimit(1).minimumScaleFactor(0.35).fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true).modifier(Reveal(line: 0))
            Text(english).font(.system(size: 26, weight: .bold)).modifier(Reveal(line: 1))
        }
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }

    private func card(@ViewBuilder _ content: () -> some View) -> some View {
        content().frame(maxWidth: .infinity).frame(height: 92).background(Ink.wash, in: .rect(cornerRadius: 20, style: .continuous))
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

/// Each line comes up out of a blur, one after the other.
private struct Reveal: ViewModifier {
    let line: Double
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var still

    func body(content: Content) -> some View {
        content.opacity(shown ? 1 : 0).blur(radius: shown || still ? 0 : 8).offset(y: shown || still ? 0 : 22)
            .onAppear { withAnimation(.smooth(duration: 0.5).delay(0.06 * line)) { shown = true } }
    }
}

private struct StepTicks: View {
    let step: NaadiOnboarding.Step

    var body: some View {
        HStack(spacing: 5) {
            ForEach(NaadiOnboarding.Step.allCases, id: \.self) { item in
                Capsule().fill(item == step ? Ink.accent : .white.opacity(item.rawValue < step.rawValue ? 0.45 : 0.16))
                    .frame(width: item == step ? 22 : 7, height: 5)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(step.rawValue + 1) of \(NaadiOnboarding.Step.allCases.count)")
    }
}

/// The map under the question. It flies to the city you choose.
struct PlaceMap: View {
    let place: Place?
    @Binding var camera: MapCameraPosition

    var body: some View {
        Map(position: $camera, interactionModes: []) {
            if let place {
                Marker(place.shortName, coordinate: CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude)).tint(Ink.accent)
            }
        }
        .mapStyle(.imagery(elevation: .realistic))
        .mapControlVisibility(.hidden)
        .allowsHitTesting(false)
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
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                Image(systemName: "mappin.and.ellipse").font(.system(size: 18, weight: .medium)).foregroundStyle(Ink.soft)
                TextField("City", text: $query).textFieldStyle(.plain)
                    .font(.system(size: 24, weight: .bold)).focused($focused).onSubmit(search)
                    .onChange(of: query) { if query != place?.shortName { place = nil } }
                Button(action: search) {
                    if searching { ProgressView().controlSize(.small) } else {
                        Image(systemName: place == nil ? "magnifyingglass" : "checkmark.circle.fill").font(.system(size: 20, weight: .semibold))
                    }
                }
                .buttonStyle(.plain).foregroundStyle(place == nil ? Ink.soft : Ink.good).frame(width: 30)
                .accessibilityLabel("Find")
            }
            .padding(.horizontal, 18).frame(height: 60)
            .background(Ink.wash, in: .rect(cornerRadius: 20, style: .continuous))
            if let message { Text(message).font(.system(size: 13)).foregroundStyle(Ink.mild).frame(maxWidth: .infinity, alignment: .leading) }
            if matches.count > 1 {
                VStack(spacing: 2) {
                    ForEach(matches.prefix(4), id: \.self) { match in
                        Button { choose(match) } label: {
                            Text(match.name).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 16).frame(height: 44)
                                .background(Ink.wash, in: .rect(cornerRadius: 14, style: .continuous)).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .font(.system(size: 15, weight: .medium))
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
