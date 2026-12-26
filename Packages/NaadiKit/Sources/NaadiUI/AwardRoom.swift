//
//  AwardRoom.swift
//  NaadiUI
//
//  The words round a medal, and a room where it can be picked up and turned over.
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
