//
//  Pieces.swift
//  NaadiUI
//
//  What the words on the right are made of: rows, folds, facts and passages.
//  Everything lies on black and starts on the same left edge.
//

import NaadiKit
import SwiftUI

/// A page opens with one large line, and at most one more under it.
struct Top: View {
    let title: String
    var line = ""
    @Environment(\.wayBack) private var back

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let back {
                Button(action: back.act) {
                    HStack(spacing: 8) { Image(systemName: "chevron.left").type(.note, .bold); Text(back.name).type(.body, .semibold) }.foregroundStyle(Ink.soft).frame(height: 32).contentShape(Rectangle())
                }
                .buttonStyle(Press()).keyboardShortcut("[", modifiers: .command).accessibilityLabel("Back to \(back.name)").padding(.bottom, 8)
            }
            Text(title).type(.large, .bold).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            if !line.isEmpty { Say(line, .lead) }
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 24)
    }
}

/// The page this one was opened from, by name.
struct WayBack {
    let name: String
    let act: () -> Void
}

private struct WayBackKey: EnvironmentKey { static let defaultValue: WayBack? = nil }
extension EnvironmentValues {
    var wayBack: WayBack? {
        get { self[WayBackKey.self] }
        set { self[WayBackKey.self] = newValue }
    }
}

/// Plain words, a little quieter than a title.
struct Say: View {
    let text: String
    let step: Step
    init(_ text: String, _ step: Step = .body) { (self.text, self.step) = (text, step) }
    var body: some View { Text(text).type(step).lineSpacing(4).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading) }
}

/// A part of a page, under its own title.
struct Block<Content: View>: View {
    let title: String
    let line: String
    @ViewBuilder let content: Content
    init(_ title: String, _ line: String = "", @ViewBuilder content: () -> Content) { (self.title, self.line, self.content) = (title, line, content()) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).type(.heading, .bold).accessibilityAddTraits(.isHeader)
                if !line.isEmpty { Say(line) }
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 40)
    }
}

/// A line that leads somewhere.
struct Way<Face: View>: View {
    let title: String
    var line = ""
    var value = ""
    var colour = Ink.soft
    /// False for something that happens here and leads nowhere.
    var leads = true
    let act: () -> Void
    @ViewBuilder let face: Face

    var body: some View {
        Button(action: act) {
            HStack(spacing: 16) {
                face.frame(width: 32, height: 32)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).type(.lead, .semibold).lineLimit(2).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    if !line.isEmpty { Text(line).type(.body).foregroundStyle(Ink.soft).multilineTextAlignment(.leading).lineLimit(2) }
                }
                Spacer(minLength: 8)
                if !value.isEmpty { Text(value).type(.body, .semibold).foregroundStyle(colour).lineLimit(1) }
                if leads { Image(systemName: "chevron.right").type(.note, .bold).foregroundStyle(Ink.soft) }
            }
            .padding(.vertical, 8).frame(minHeight: 48).contentShape(Rectangle())
        }
        .buttonStyle(Press(card: true)).accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
    }
}

extension Way where Face == AnyView {
    init(_ icon: String, _ title: String, _ line: String = "", value: String = "", leads: Bool = true, act: @escaping () -> Void) {
        self.init(title: title, line: line, value: value, leads: leads, act: act) { AnyView(Image(systemName: icon).type(.lead, .semibold)) }
    }
}

/// The same line, opening a sheet that grows out of it.
struct RoomWay: View {
    let icon: String
    let title: String
    let line: String
    let room: Room
    @State private var place = CGRect.zero
    @Environment(\.openRoom) private var open
    init(_ icon: String, _ title: String, _ line: String, _ room: Room) { (self.icon, self.title, self.line, self.room) = (icon, title, line, room) }
    var body: some View {
        Way(icon, title, line) { open(room, place) }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("naadi.studio")) } action: { place = $0 }
    }
}

/// Closed until it is pressed, so a page stays short. In pictures of the app it stands open.
struct Fold<Label: View, Content: View>: View {
    @ViewBuilder let content: () -> Content
    @ViewBuilder let label: Label
    @State private var isOpen = false
    @Environment(\.openFolds) private var all
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let shown = isOpen || all
        VStack(alignment: .leading, spacing: 0) {
            Button { withAnimation(reduceMotion ? Glide.fade : Glide.quick) { isOpen.toggle() } } label: {
                HStack(spacing: 16) {
                    label
                    Spacer(minLength: 8)
                    // Down for what opens here, right for what leads away.
                    Image(systemName: "chevron.down").type(.note, .bold).foregroundStyle(Ink.soft).rotationEffect(.degrees(shown ? 180 : 0))
                }
                .padding(.vertical, 8).frame(minHeight: 48).contentShape(Rectangle())
            }
            .buttonStyle(Press(card: true)).accessibilityValue(shown ? "Open" : "Closed")
            if shown { content().padding(.top, 8).padding(.bottom, 24).transition(.opacity) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension Fold where Label == Text {
    init(_ title: String, @ViewBuilder content: @escaping () -> Content) { self.init(content: content) { Text(title).type(.lead, .semibold) } }
}

private struct OpenFoldsKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    /// Pictures only: everything that can be opened is.
    var openFolds: Bool {
        get { self[OpenFoldsKey.self] }
        set { self[OpenFoldsKey.self] = newValue }
    }
}

/// What a book says, then the book and verse.
struct PassageView: View {
    var label = ""
    let passage: Passage?

    var body: some View {
        if let passage {
            VStack(alignment: .leading, spacing: 8) {
                if !label.isEmpty { Text(label).type(.body, .semibold) }
                Text(passage.text).type(.lead).lineSpacing(4)
                if let remedy = passage.remedy { Label(remedy, systemImage: "leaf.fill").type(.body).foregroundStyle(Ink.good) }
                Text(passage.source + (passage.isTrimmed ? ", shortened" : "") + (passage.isChecked || passage.source.hasPrefix("Common") ? "" : ", from memory")).type(.body).foregroundStyle(Ink.soft)
                    .help(passage.isTrimmed ? "The verse also speaks of death, illness, caste or someone's character. Those lines are left out of this app." : passage.isChecked ? "" : "Written from general knowledge of the book. The page itself wasn't opened.")
            }
            .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct Fact: View {
    let label: String
    let value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).type(.body).foregroundStyle(Ink.soft)
            Text(value).type(.lead, .semibold).lineLimit(2).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
    }
}

/// Facts two by two.
struct Facts: View {
    let all: [(String, String)]
    init(_ all: [(String, String)?]) { self.all = all.compactMap { $0 } }
    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), alignment: .topLeading), GridItem(.flexible(), alignment: .topLeading)], spacing: 16) { ForEach(all, id: \.0) { Fact(label: $0.0, value: $0.1) } }
    }
}

/// A thin bar, for how much.
struct Meter: View {
    let value: Double
    let colour: Color
    var body: some View {
        Capsule().fill(Ink.raised).overlay(alignment: .leading) { GeometryReader { geo in Capsule().fill(colour).frame(width: max(8, geo.size.width * min(max(value, 0), 1))) } }.frame(height: 8).accessibilityHidden(true)
    }
}

/// One piece of the chart: what it is, its drawing, what it means and why.
struct PieceView: View {
    let kind: Anatomy.Piece.Kind
    let analysis: ChartAnalysis
    let read: LifeRead
    let now: Date
    /// What the page has already quoted, so no line is printed twice.
    var said: [Passage?] = []
    /// True where the page itself has said the rest, so it waits in the fold.
    var isBrief = false
    var body: some View {
        if let piece = read.anatomy.pieces.first(where: { $0.kind == kind }) {
            VStack(alignment: .leading, spacing: 16) {
                Text(piece.life).type(.lead, .semibold).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
                Arrive { AnatomyFigure(kind: kind, analysis: analysis, anatomy: read.anatomy, depth: read.depth, now: now, progress: $0) }.padding(.vertical, 8)
                if !isBrief { ForEach(piece.text, id: \.self) { Say($0) } }
                Fold("Why we say this") { VStack(alignment: .leading, spacing: 24) { if isBrief { ForEach(piece.text, id: \.self) { Say($0) } }; ForEach(piece.reasons.filter { one in !said.contains { $0?.text == one.text } }) { PassageView(passage: $0) } } }
            }
        }
    }
}

extension Dignity {
    var tint: Color {
        switch self {
        case .exalted, .moolatrikona, .own: return Ink.good
        case .friend, .neutral: return Ink.words
        case .enemy: return Ink.mild
        case .debilitated: return Ink.bad
        }
    }
}

extension House.Level {
    var tint: Color {
        switch self {
        case .strong: return Ink.good
        case .steady: return .cyan
        case .mixed: return .yellow
        case .care: return Ink.mild
        }
    }
}

extension DayNote.Tone {
    var colour: Color { self == .good ? Ink.good : self == .care ? Ink.bad : Ink.soft }
}

extension Graha {
    /// The Sun and the Moon take "the".
    var the: String { (rawValue < 2 ? "the " : "") + english }
}

extension Date {
    var monthYear: String { formatted(.dateTime.month(.wide).year()) }
    var justYear: String { formatted(.dateTime.year()) }
}

extension Int {
    var ordinal: String {
        let tens = self % 100, ones = self % 10
        return "\(self)" + ((11...13).contains(tens) ? "th" : ones == 1 ? "st" : ones == 2 ? "nd" : ones == 3 ? "rd" : "th")
    }
}
