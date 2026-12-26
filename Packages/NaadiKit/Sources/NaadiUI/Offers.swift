//
//  Offers.swift
//  NaadiUI
//
//  Something offered beyond what the app does, and the sheet that says what it is.
//

import NaadiKit
import SwiftUI

/// Something offered beyond what the app already does. The app hands these in;
/// with none, nothing is advertised. It sits on Explore and nowhere else.
public struct Offer: Identifiable {
    public let id: String
    public let icon: String
    public let title: String
    public let line: String
    /// What you get, each with a symbol.
    public let points: [(icon: String, text: String)]
    /// Said in full before anything is pressed: "₹499 once".
    public let price: String
    public let button: String
    public let act: () -> Void

    public init(_ id: String, icon: String, title: String, line: String, points: [(icon: String, text: String)], price: String, button: String, act: @escaping () -> Void) {
        (self.id, self.icon, self.title, self.line, self.points, self.price, self.button, self.act) = (id, icon, title, line, points, price, button, act)
    }
}

/// What it is, what you get and what it costs, before any button.
struct OfferRoom: View {
    let offer: Offer
    let done: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Lamp(icon: offer.icon, colour: Ink.accent, isOn: true, size: 64)
            Text(offer.title).type(.large, .bold).padding(.top, 24).accessibilityAddTraits(.isHeader)
            Text(offer.line).type(.lead).foregroundStyle(Ink.soft).padding(.top, 8)
            VStack(alignment: .leading, spacing: 16) {
                ForEach(offer.points, id: \.text) { point in
                    HStack(spacing: 16) { Image(systemName: point.icon).type(.lead, .medium).foregroundStyle(Ink.accent).frame(width: 32); Text(point.text).type(.lead) }
                }
            }
            .padding(.top, 32)
            Spacer(minLength: 24)
            HStack(spacing: 16) {
                Text(offer.price).type(.lead, .semibold).monospacedDigit()
                Spacer()
                Button("Not now", action: done).buttonStyle(Quiet())
                Button(offer.button, action: offer.act).buttonStyle(Quiet(main: true))
            }
        }
        .foregroundStyle(Ink.words).padding(40)
    }
}
