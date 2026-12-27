//
//  PlaceField.swift
//  NaadiUI
//
//  Looks up a town, or takes a latitude and longitude as typed.
//

import NaadiKit
import SwiftUI

struct PlaceField: View {
    let label: String
    @Binding var place: Place?
    var fallback: Place?
    /// On a page it is a row like the others. In a form it follows the form.
    var icon: String?

    @State private var query = ""
    @State private var matches: [Place] = []
    @State private var message: String?
    @State private var searching = false
    @State private var editing = false

    var body: some View {
        if let shown = place ?? fallback, !editing {
            HStack(spacing: 16) {
                if let icon {
                    Image(systemName: icon).type(.lead, .semibold).frame(width: 32)
                    VStack(alignment: .leading, spacing: 4) { Text(shown.name).type(.lead, .semibold); Text(label).type(.body).foregroundStyle(Ink.soft) }
                    Spacer()
                } else {
                    Text(label)
                Spacer()
                VStack(alignment: .trailing) {
                    Text(shown.name)
                    Text("\(shown.coordinates) · \(shown.timeZoneID)")
                        .type(.note).foregroundStyle(Ink.soft)
                }
                }
                Button("Change") { editing = true }.buttonStyle(Quiet())
            }
        } else {
            HStack {
                if icon == nil {
                    TextField(label, text: $query, prompt: Text("City, or latitude, longitude")).onSubmit(search)
                } else {
                    TextField(label, text: $query, prompt: Text("City, or latitude, longitude").foregroundStyle(Ink.soft)).textFieldStyle(.plain).type(.lead).onSubmit(search)
                        .padding(.horizontal, 16).frame(height: 40).background(Ink.raised, in: .rect(cornerRadius: 16, style: .continuous))
                }
                if searching { ProgressView().controlSize(.small) } else { Button("Find", action: search).buttonStyle(Quiet()).disabled(query.isEmpty) }
                if editing { Button("Cancel") { reset() }.buttonStyle(Quiet()) }
            }
                .task(id: query) {
                    guard query.count > 2, (try? await Task.sleep(for: .milliseconds(350))) != nil else { return }
                    if let found = try? await PlaceFinder.find(query), !Task.isCancelled { (matches, message) = (found, nil) }
                }
            if let message { Text(message).type(.note).foregroundStyle(Ink.mild) }
            ForEach(matches, id: \.self) { match in
                Button { place = match; reset() } label: {
                    PlaceRow(place: match)
                }
                .buttonStyle(Press())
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
