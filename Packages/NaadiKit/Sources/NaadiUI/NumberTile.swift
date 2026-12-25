//
//  NumberTile.swift
//  NaadiUI
//

import SwiftUI

/// One big number to type. Up and down arrows step it; a full tile hands over to the next.
struct NumberTile: View {
    let label: String
    let prompt: String
    @Binding var text: String
    let range: ClosedRange<Int>
    var next: () -> Void = {}

    var body: some View {
        Tile(label: label) {
            TextField(label, text: $text, prompt: Text(""))
                .textFieldStyle(.plain).labelsHidden().monospacedDigit()
                .background(alignment: .leading) {
                    if text.isEmpty { Text(prompt).foregroundStyle(.white.opacity(0.25)).allowsHitTesting(false).accessibilityHidden(true) }
                }
                .onChange(of: text) { old, new in
                    let digits = String(new.filter { $0.isASCII && $0.isNumber }.prefix(prompt.count))
                    if digits != new { text = digits }
                    if digits.count == prompt.count, digits.count > old.count { next() }
                }
                .onKeyPress(.upArrow) { step(1) }
                .onKeyPress(.downArrow) { step(-1) }
        }
    }

    private func step(_ by: Int) -> KeyPress.Result {
        let value = Int(text).map { $0 + by } ?? range.lowerBound
        text = String(min(max(value, range.lowerBound), range.upperBound))
        return .handled
    }
}

/// A label over a big value, on Gibbon's grey.
struct Tile<Content: View>: View {
    let label: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.system(size: 12, weight: .medium)).foregroundStyle(Ink.soft)
            content.font(.system(size: 28, weight: .bold))
        }
        .padding(.horizontal, 16).frame(maxWidth: .infinity, alignment: .leading).frame(height: 78)
        .background(Ink.card, in: .rect(cornerRadius: 20, style: .continuous))
    }
}
