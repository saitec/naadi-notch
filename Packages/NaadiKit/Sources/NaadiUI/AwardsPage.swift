//
//  AwardsPage.swift
//  NaadiUI
//
//  The medal cabinet: the newest one large, the rest by where they came from,
//  and a room for each where it can be picked up and turned over.
//

import NaadiKit
import SwiftUI

extension Award {
    /// The few words under a medal.
    func stamp(_ now: Date) -> String {
        switch state {
        case .now: return "\(Int(((progress(at: now) ?? 0) * 100).rounded()))% through"
        case .earned(let day): return family == .gifts ? "Since birth" : times > 1 ? "\(times) times, last \(day.formatted(.dateTime.year()))" : day.formatted(.dateTime.year())
        case .ahead(let day): return day.timeIntervalSince(now) < 60 * 86400 ? day.formatted(.dateTime.day().month(.abbreviated)) : day.formatted(.dateTime.year())
        }
    }
    /// The words over it, in its room.
    func standing(_ now: Date) -> String {
        switch state {
        case .now: return "Happening now"
        case .earned: return family == .gifts ? "Yours since birth" : "Earned \(stamp(now))"
        case .ahead: return "Still to come"
        }
    }
    var chapter: ReportChapter {
        switch family {
        case .chapters: return id.hasPrefix("saturn") ? .checks : .life
        case .gifts: return id == "star" ? .birthday : id.hasPrefix("strong") ? .houses : id.hasPrefix("dignity") ? .planets : id == "elements" || id == "same" ? .strength : .combinations
        case .milestones, .now: return id.hasPrefix("years") ? .life : id == "year" ? .year : .now
        }
    }
}

extension Graha {
    /// Its colour as light on black: bright enough to read as words.
    var glow: Color {
        [.orange, .cyan, .red, .green, .yellow, .pink, .blue, .purple, .mint][rawValue]
    }
}

struct AwardsPage: View {
    @ObservedObject var store: NaadiStore
    let awards: [Award]
    @Environment(\.openRoom) private var open

    var body: some View {
        VStack(alignment: .leading, spacing: 48) {
            if let first = awards.first {
                Door(room: .award(first.id)) { lead(first) }.buttonStyle(Press(card: true)).settles(0)
                ForEach(Array(Award.Family.allCases.enumerated()), id: \.element) { i, family in
                    let list = awards.filter { $0.family == family && $0.id != first.id }
                    if !list.isEmpty { section(family, list).settles(i + 1) }
                }
            } else {
                PageTitle(title: "Awards", line: store.birth == nil ? "Medals for the life you're living. Add your birthday and they're struck from your own chart." : "Striking your medals.")
                if store.birth == nil {
                    Door(room: .birth) { Text("Add your birthday") }.buttonStyle(BigButton())
                    HStack(spacing: 0) {
                        ForEach([MedalDesign(.rings, .silver, .saturn, .graha(.saturn)), MedalDesign(.petals(6), .gold, .jupiter, .graha(.jupiter)), MedalDesign(.dial(8), .copper, .moon, .number(100)), MedalDesign(.star(5), .silver, .mars, .graha(.mars)), MedalDesign(.petals(8), .gold, .mercury, .graha(.mercury))], id: \.self) { SmallMedal(design: $0, size: 168).frame(maxWidth: .infinity) }
                    }
                    .padding(.top, 24).settles(1)
                } else { ProgressView().controlSize(.large).frame(maxWidth: .infinity, minHeight: 304) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func lead(_ award: Award) -> some View {
        HStack(spacing: 32) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Awards").type(.hero, .bold).padding(.top, 24).accessibilityAddTraits(.isHeader)
                Text("\(awards.filter(\.isEarned).count) are yours. \(awards.filter { !$0.isEarned }.count) are on their way.").type(.lead).foregroundStyle(Ink.soft).padding(.top, 8)
                Spacer(minLength: 40)
                Text(award.standing(store.now)).type(.body, .semibold).foregroundStyle(award.graha.glow)
                Text(award.title).type(.large, .bold).fixedSize(horizontal: false, vertical: true).padding(.top, 4)
                Text(award.line).type(.body).lineSpacing(4).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true).padding(.top, 8)
            }
            .multilineTextAlignment(.leading).foregroundStyle(Ink.words).frame(maxWidth: 424, alignment: .leading)
            SmallMedal(award: award, size: 328).floats().frame(maxWidth: .infinity)
        }
        .frame(minHeight: 328).contentShape(Rectangle())
    }

    private func section(_ family: Award.Family, _ list: [Award]) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(family.title).type(.title, .bold).accessibilityAddTraits(.isHeader)
                Text(family.line).type(.body).foregroundStyle(Ink.soft)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 168, maximum: 240), spacing: 16)], spacing: 16) {
                ForEach(list) { one in Door(room: .award(one.id)) { MedalTile(award: one, now: store.now) }.buttonStyle(Press(card: true)) }
            }
        }
    }
}

struct MedalTile: View {
    let award: Award
    let now: Date
    @State private var over = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            SmallMedal(award: award, size: 136)
                .rotation3DEffect(.degrees(over && !reduceMotion ? -14 : 0), axis: (x: 0.2, y: 1, z: 0), perspective: 0.5)
                .animation(Glide.quick, value: over)
            Text(award.title).type(.body, .semibold).foregroundStyle(award.isEarned ? Ink.words : Ink.soft).lineLimit(1).minimumScaleFactor(0.75).padding(.top, 8)
            Text(award.stamp(now)).type(.note).monospacedDigit().foregroundStyle(Ink.soft).lineLimit(1).padding(.top, 4)
            GeometryReader { geo in
                if let part = award.progress(at: now) {
                    Capsule().fill(award.graha.glow.opacity(0.24)).overlay(alignment: .leading) { Capsule().fill(award.graha.glow).frame(width: max(4, geo.size.width * part)) }
                }
            }
            .frame(width: 88, height: award.family == .now ? 4 : 0).padding(.top, award.family == .now ? 8 : 0)
        }
        .frame(maxWidth: .infinity).pane(16, presses: true).onHover { over = $0 }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - One medal, in the hand

struct AwardRoom: View {
    let awards: [Award]
    let now: Date
    let read: (ReportChapter) -> Void
    @State private var at: Int
    @State private var picture: CGImage?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(awards: [Award], id: String, now: Date, read: @escaping (ReportChapter) -> Void) {
        (self.awards, self.now, self.read) = (awards, now, read)
        _at = State(initialValue: awards.firstIndex { $0.id == id } ?? 0)
    }

    var body: some View {
        let award = awards[at]
        HStack(spacing: 0) {
            LargeMedal(award: award).id(award.id).frame(width: 400).frame(maxHeight: .infinity).transition(.opacity)
                .overlay(alignment: .bottom) { Text("Drag it, or click to turn it over").type(.note).foregroundStyle(Ink.soft).padding(.bottom, 24) }
            VStack(alignment: .leading, spacing: 0) {
                ScrollView {
                    words(award).padding(.top, 64).padding(.bottom, 24).frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollIndicators(.never).scrollBounceBehavior(.basedOnSize)
                HStack(spacing: 8) {
                    Button("Read more") { read(award.chapter) }.buttonStyle(Quiet(main: true)).help("Opens your report at \(award.chapter.title)")
                    if let picture { ShareLink(item: Image(decorative: picture, scale: 1), preview: SharePreview(award.title, image: Image(decorative: picture, scale: 1))) { Image(systemName: "square.and.arrow.up") }.buttonStyle(Quiet(round: true)).accessibilityLabel("Share this medal").help("Share this medal") }
                    Spacer()
                    step(-1, "chevron.left", "Medal before", .leftArrow)
                    step(1, "chevron.right", "Next medal", .rightArrow)
                }
                .padding(.bottom, 32)
            }
            .padding(.trailing, 40)
        }
        .foregroundStyle(Ink.words)
        .task(id: award.id) { picture = nil; picture = await Mint.shared.picture(MedalDesign(award)) }
    }

    private func words(_ award: Award) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(award.standing(now)).type(.body, .semibold).foregroundStyle(award.isEarned ? award.graha.glow : Ink.soft)
            Text(award.title).type(.large, .bold).fixedSize(horizontal: false, vertical: true).padding(.top, 4).accessibilityAddTraits(.isHeader)
            Text(award.line).type(.lead).lineSpacing(4).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true).padding(.top, 16)
            if let part = award.progress(at: now) {
                VStack(alignment: .leading, spacing: 8) {
                    GeometryReader { geo in Capsule().fill(award.graha.glow.opacity(0.24)).overlay(alignment: .leading) { Capsule().fill(award.graha.glow).frame(width: max(8, geo.size.width * part)) } }.frame(height: 8)
                    Text(award.stamp(now)).type(.note, .medium).monospacedDigit().foregroundStyle(Ink.soft)
                }
                .padding(.top, 24)
            }
            Text("Why it's yours").type(.body, .bold).padding(.top, 32).opacity(award.isEarned ? 1 : 0).frame(height: award.isEarned ? nil : 0)
            VStack(alignment: .leading, spacing: 16) {
                ForEach(award.reasons) { why in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(why.text).type(.body).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
                        Text(why.source).type(.note).foregroundStyle(Ink.soft)
                    }
                }
            }
            .padding(.top, award.isEarned ? 8 : 32)
        }
        .id(award.id).transition(.opacity)
    }

    private func step(_ by: Int, _ icon: String, _ name: String, _ key: KeyEquivalent) -> some View {
        Button(name, systemImage: icon) { withAnimation(Glide.touch) { at = (at + by + awards.count) % awards.count } }
            .labelStyle(.iconOnly).buttonStyle(Quiet(round: true)).keyboardShortcut(key, modifiers: []).help(name)
    }
}
