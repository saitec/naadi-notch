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
        VStack(alignment: .leading, spacing: 44) {
            if let first = awards.first {
                Door(room: .award(first.id)) { lead(first) }.buttonStyle(Press()).settles(0)
                ForEach(Array(Award.Family.allCases.enumerated()), id: \.element) { i, family in
                    let list = awards.filter { $0.family == family && $0.id != first.id }
                    if !list.isEmpty { section(family, list).settles(i + 1) }
                }
            } else {
                PageTitle(title: "Awards", line: store.birth == nil ? "Medals for the life you're living. Add your birthday and they're struck from your own chart." : "Striking your medals.")
                if store.birth == nil {
                    Door(room: .birth) { Text("Add your birthday") }.buttonStyle(BigButton())
                    HStack(spacing: 0) {
                        ForEach([MedalDesign(.rings, .silver, .saturn, .graha(.saturn)), MedalDesign(.petals(6), .gold, .jupiter, .graha(.jupiter)), MedalDesign(.dial(8), .copper, .moon, .number(100)), MedalDesign(.star(5), .silver, .mars, .graha(.mars)), MedalDesign(.petals(8), .gold, .mercury, .graha(.mercury))], id: \.self) { SmallMedal(design: $0, size: 170).frame(maxWidth: .infinity) }
                    }
                    .padding(.top, 20).settles(1)
                } else { ProgressView().controlSize(.large).frame(maxWidth: .infinity, minHeight: 300) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func lead(_ award: Award) -> some View {
        HStack(spacing: 28) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Awards").font(.system(size: 44, weight: .bold)).tracking(-0.9).accessibilityAddTraits(.isHeader)
                Text("\(awards.filter(\.isEarned).count) are yours. \(awards.filter { !$0.isEarned }.count) are on their way.").font(.system(size: 17)).foregroundStyle(Ink.soft).padding(.top, 6)
                Spacer(minLength: 36)
                Text(award.standing(store.now)).font(.system(size: 15, weight: .semibold)).foregroundStyle(award.graha.glow)
                Text(award.title).font(.system(size: 34, weight: .bold)).tracking(-0.7).fixedSize(horizontal: false, vertical: true).padding(.top, 4)
                Text(award.line).font(.system(size: 15)).lineSpacing(2).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true).padding(.top, 8)
            }
            .multilineTextAlignment(.leading).foregroundStyle(Ink.words).frame(maxWidth: 420, alignment: .leading)
            SmallMedal(award: award, size: 330).shadow(color: .black.opacity(0.5), radius: 30, y: 18).frame(maxWidth: .infinity)
        }
        .frame(minHeight: 330).contentShape(Rectangle())
    }

    private func section(_ family: Award.Family, _ list: [Award]) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text(family.title).font(.system(size: 24, weight: .bold)).tracking(-0.4).accessibilityAddTraits(.isHeader)
                Text(family.line).font(.system(size: 14)).foregroundStyle(Ink.soft)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 168, maximum: 240), spacing: 14)], spacing: 14) {
                ForEach(list) { one in Door(room: .award(one.id)) { MedalTile(award: one, now: store.now) }.buttonStyle(Press()) }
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
            SmallMedal(award: award, size: 132)
                .rotation3DEffect(.degrees(over && !reduceMotion ? -14 : 0), axis: (x: 0.2, y: 1, z: 0), perspective: 0.5)
                .animation(.spring(response: 0.35, dampingFraction: 0.8), value: over)
            Text(award.title).font(.system(size: 14, weight: .semibold)).foregroundStyle(award.isEarned ? Ink.words : Ink.soft).lineLimit(1).minimumScaleFactor(0.75).padding(.top, 10)
            Text(award.stamp(now)).font(.system(size: 13)).monospacedDigit().foregroundStyle(Ink.soft).lineLimit(1).padding(.top, 2)
            GeometryReader { geo in
                if let part = award.progress(at: now) {
                    Capsule().fill(award.graha.glow.opacity(0.22)).overlay(alignment: .leading) { Capsule().fill(award.graha.glow).frame(width: max(4, geo.size.width * part)) }
                }
            }
            .frame(width: 84, height: award.family == .now ? 4 : 0).padding(.top, award.family == .now ? 8 : 0)
        }
        .frame(maxWidth: .infinity).pane(16, radius: 24, presses: true).onHover { over = $0 }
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
                .overlay(alignment: .bottom) { Text("Drag it, or click to turn it over").font(.system(size: 12)).foregroundStyle(Ink.line).padding(.bottom, 26) }
            VStack(alignment: .leading, spacing: 0) {
                ScrollView {
                    words(award).padding(.top, 64).padding(.bottom, 20).frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollIndicators(.never).scrollBounceBehavior(.basedOnSize)
                HStack(spacing: 10) {
                    Button("Read more") { read(award.chapter) }.buttonStyle(Quiet(main: true)).help("Opens your report at \(award.chapter.title)")
                    if let picture { ShareLink(item: Image(decorative: picture, scale: 1), preview: SharePreview(award.title, image: Image(decorative: picture, scale: 1))) { Image(systemName: "square.and.arrow.up") }.buttonStyle(Quiet(round: true)).accessibilityLabel("Share this medal").help("Share this medal") }
                    Spacer()
                    step(-1, "chevron.left", "Medal before", .leftArrow)
                    step(1, "chevron.right", "Next medal", .rightArrow)
                }
                .padding(.bottom, 28)
            }
            .padding(.trailing, 36)
        }
        .foregroundStyle(Ink.words)
        .task(id: award.id) { picture = nil; picture = await Mint.shared.picture(MedalDesign(award)) }
    }

    private func words(_ award: Award) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(award.standing(now)).font(.system(size: 15, weight: .semibold)).foregroundStyle(award.isEarned ? award.graha.glow : Ink.soft)
            Text(award.title).font(.system(size: 36, weight: .bold)).tracking(-0.8).fixedSize(horizontal: false, vertical: true).padding(.top, 4).accessibilityAddTraits(.isHeader)
            Text(award.line).font(.system(size: 16)).lineSpacing(3).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true).padding(.top, 12)
            if let part = award.progress(at: now) {
                VStack(alignment: .leading, spacing: 8) {
                    GeometryReader { geo in Capsule().fill(award.graha.glow.opacity(0.2)).overlay(alignment: .leading) { Capsule().fill(award.graha.glow).frame(width: max(8, geo.size.width * part)) } }.frame(height: 8)
                    Text(award.stamp(now)).font(.system(size: 13, weight: .medium)).monospacedDigit().foregroundStyle(Ink.soft)
                }
                .padding(.top, 22)
            }
            Text("Why it's yours").font(.system(size: 15, weight: .bold)).padding(.top, 28).opacity(award.isEarned ? 1 : 0).frame(height: award.isEarned ? nil : 0)
            VStack(alignment: .leading, spacing: 12) {
                ForEach(award.reasons) { why in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(why.text).font(.system(size: 14)).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                        Text(why.source).font(.system(size: 12)).foregroundStyle(Ink.soft)
                    }
                }
            }
            .padding(.top, award.isEarned ? 10 : 28)
        }
        .id(award.id).transition(.opacity)
    }

    private func step(_ by: Int, _ icon: String, _ name: String, _ key: KeyEquivalent) -> some View {
        Button(name, systemImage: icon) { withAnimation(.easeOut(duration: 0.18)) { at = (at + by + awards.count) % awards.count } }
            .labelStyle(.iconOnly).buttonStyle(Quiet(round: true)).keyboardShortcut(key, modifiers: []).help(name)
    }
}
