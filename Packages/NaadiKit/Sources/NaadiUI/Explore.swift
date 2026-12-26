//
//  Explore.swift
//  NaadiUI
//
//  Everything there is to open: one large picture at a time across the top, then
//  shelves of the report, the parts of a life, and what the app can do.
//

import NaadiKit
import SwiftUI

struct DiscoverPage: View {
    @ObservedObject var store: NaadiStore
    let offers: [Offer]
    let awards: [Award]
    let read: (ReportChapter) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 44) {
            Billboard(store: store, award: awards.first, read: read)
            if let analysis = store.analysis {
                Shelf(title: "In your report", line: "\(ReportChapter.allCases.count) chapters. Start anywhere.") {
                    ForEach(ReportChapter.shelf) { one in
                        Button { read(one) } label: { ChapterCard(chapter: one, analysis: analysis, now: store.now, award: awards.first { $0.id == "star" }) }.buttonStyle(Press())
                    }
                }
                .settles(1)
            }
            VStack(alignment: .leading, spacing: 16) {
                ShelfTitle(title: "What it can do", line: "Seven quick stops. You set the pace.")
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 3), spacing: 16) {
                    ForEach(TourStop.allCases.dropFirst()) { stop in Door(room: .tour(stop)) { StopPane(stop: stop, store: store) }.buttonStyle(Press()) }
                }
                HStack(spacing: 16) {
                    Door(room: .science) { SciencePane() }.buttonStyle(Press())
                    Door(room: .stars) { AccuracyPane() }.buttonStyle(Press())
                }
                .fixedSize(horizontal: false, vertical: true)
                if offers.isEmpty {
                    Text("All of this is free, and the code is open. New things show up here first.").font(.system(size: 14)).foregroundStyle(Ink.soft).frame(maxWidth: .infinity).padding(.top, 14)
                } else {
                    ShelfTitle(title: "Go further", line: "Nothing above ever needs these.").padding(.top, 28)
                    ForEach(offers) { offer in Door(room: .offer(offer.id)) { OfferPane(offer: offer) }.buttonStyle(Press()) }
                }
            }
            .column().settles(2)
        }
    }
}

extension View {
    /// The middle of the window, where words sit.
    func column() -> some View { frame(maxWidth: 1000).padding(.horizontal, 36).frame(maxWidth: .infinity) }
}

struct ShelfTitle: View {
    let title: String
    let line: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 24, weight: .bold)).tracking(-0.4).accessibilityAddTraits(.isHeader)
            Text(line).font(.system(size: 14)).foregroundStyle(Ink.soft)
        }
    }
}

/// A row that runs off the edge, so it is plain there is more.
struct Shelf<Cards: View>: View {
    let title: String
    let line: String
    @ViewBuilder let cards: Cards
    @State private var wide: CGFloat = 1000
    var body: some View {
        let edge = max(36, (wide - 1000) / 2)
        VStack(alignment: .leading, spacing: 16) {
            ShelfTitle(title: title, line: line).padding(.horizontal, edge)
            ScrollView(.horizontal) { HStack(spacing: 14) { cards }.scrollTargetLayout().padding(.vertical, 4) }
                .contentMargins(.horizontal, edge, for: .scrollContent).scrollTargetBehavior(.viewAligned).scrollIndicators(.never).scrollClipDisabled()
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { wide = $0 }
    }
}

// MARK: - The billboard

/// One thing at a time, the full width of the window. It turns when you turn it.
private struct Billboard: View {
    @ObservedObject var store: NaadiStore
    let award: Award?
    let read: (ReportChapter) -> Void
    @State private var at: Int? = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openRoom) private var open

    private struct Slide: Identifiable {
        let id: Int
        let small: String, title: String, line: String, button: String
        let graha: Graha
        let act: () -> Void
    }

    private var slides: [Slide] {
        var out: [Slide] = []
        func add(_ small: String, _ title: String, _ line: String, _ button: String, _ graha: Graha, _ act: @escaping () -> Void) {
            out.append(Slide(id: out.count, small: small, title: title, line: line, button: button, graha: graha, act: act))
        }
        if let analysis = store.analysis {
            add("In depth", "Your chart, taken apart", "Every planet lifted out, one at a time, and what it is said to mean for you.", "Open it", .saturn) { read(.anatomy) }
            if let period = analysis.periods.first(where: { $0.window.contains(store.now) }) {
                let years = "\(period.window.start.formatted(.dateTime.year())) to \(period.window.end.formatted(.dateTime.year()))"
                add("Where you are in life", "Your \(period.lord.english) years", "\(years). See the whole of it, start to end.", "See your life", period.lord) { read(.life) }
            }
            if let award { add(award.standing(store.now), award.title, "A medal, struck from your own chart.", "Pick it up", award.graha) { open(.award(award.id), .zero) } }
        }
        add("A quick tour", "Your day lives in the notch", "Point at it and it opens. Seven stops, at your own pace.", "Take the tour", .moon) { open(.tour(.day), .zero) }
        return out
    }

    var body: some View {
        let slides = slides, here = min(at ?? 0, slides.count - 1)
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(slides) { slide in face(slide).containerRelativeFrame(.horizontal).id(slide.id) }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging).scrollPosition(id: $at).scrollIndicators(.never)
        .frame(height: 500)
        .overlay(alignment: .bottom) {
            HStack(spacing: 8) {
                ForEach(slides) { one in
                    Button { turn(one.id) } label: { Circle().fill(.white.opacity(one.id == here ? 1 : 0.36)).frame(width: 8, height: 8).padding(6).contentShape(Rectangle()) }
                        .buttonStyle(.plain).accessibilityLabel(one.title).accessibilityAddTraits(one.id == here ? .isSelected : [])
                }
            }
            .padding(.bottom, 12)
        }
        .overlay(alignment: .leading) { arrow("chevron.left", "Before", here - 1, slides.count) }
        .overlay(alignment: .trailing) { arrow("chevron.right", "Next", here + 1, slides.count) }
    }

    private func turn(_ to: Int) { withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.5, dampingFraction: 1)) { at = to } }

    @ViewBuilder private func arrow(_ icon: String, _ name: String, _ to: Int, _ count: Int) -> some View {
        if (0..<count).contains(to) {
            Button(name, systemImage: icon) { turn(to) }.labelStyle(.iconOnly).font(.system(size: 15, weight: .semibold)).frame(width: 40, height: 40).contentShape(Circle())
                .buttonStyle(.plain).glass(Circle(), interactive: true).padding(.horizontal, 20)
        }
    }

    private func face(_ slide: Slide) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                // The picture falls away into the page, so there is no edge to see.
                picture(slide, geo.size)
                    .mask { LinearGradient(stops: [.init(color: .black, location: 0.40), .init(color: .black.opacity(0.16), location: 0.76), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom) }
                VStack(spacing: 0) {
                    Text(slide.small).font(.system(size: 15, weight: .semibold)).foregroundStyle(slide.graha.glow)
                    Text(slide.title).font(.system(size: 46, weight: .bold)).tracking(-1).lineLimit(1).minimumScaleFactor(0.6).padding(.top, 4).accessibilityAddTraits(.isHeader)
                    Text(slide.line).font(.system(size: 16)).foregroundStyle(.white.opacity(0.72)).lineLimit(2).padding(.top, 6)
                    Button(slide.button, action: slide.act).buttonStyle(Quiet(main: true)).controlSize(.large).padding(.top, 18)
                }
                .multilineTextAlignment(.center).foregroundStyle(Ink.words).padding(.horizontal, 90).padding(.bottom, 46)
            }
            .frame(width: geo.size.width, height: geo.size.height).clipped()
        }
    }

    @ViewBuilder private func picture(_ slide: Slide, _ size: CGSize) -> some View {
        let wide = size.width
        ZStack {
            Stars(seed: UInt64(slide.id + 40), count: 90, size: 0.7, area: size)
            // The planet's own light on the haze.
            Circle().fill(RadialGradient(colors: [slide.graha.glow.opacity(0.42), slide.graha.glow.opacity(0.10), .clear], center: .center, startRadius: 0, endRadius: wide * 0.55)).frame(width: wide * 1.1, height: wide * 1.1).position(x: wide * 0.5, y: 150)
            if slide.button == "Pick it up", let award {
                SmallMedal(award: award, size: 290).shadow(color: .black.opacity(0.6), radius: 30, y: 20).position(x: wide / 2, y: 180)
            } else if slide.button == "Take the tour" {
                MockMac(open: true, scale: 0.98) { if let reading = NotchTour.example { TodayPage(reading: reading, now: NotchTour.morning) } }.frame(width: 700, height: 420).position(x: wide / 2, y: 270).accessibilityHidden(true)
            } else {
                let side = slide.graha == .saturn ? min(wide * 0.33, 370) : min(wide * 0.56, 620)
                SmallSphere(graha: slide.graha, size: side).position(x: wide / 2, y: slide.graha == .saturn ? 172 : side * 0.5 + 60)
            }
        }
    }
}

// MARK: - The report's cards

extension ReportChapter {
    /// The ones worth a picture. The opening and the sources are found on the way.
    static let shelf: [ReportChapter] = [.anatomy, .life, .planets, .houses, .combinations, .strength, .year, .now, .checks, .birthday, .relations, .lalKitab, .numbers]
    var hook: String {
        switch self {
        case .anatomy: return "Eighteen pieces, lifted out"
        case .life: return "Nine periods, start to end"
        case .planets: return "Where each one stood"
        case .houses: return "Every part of a life"
        case .combinations: return "Named patterns you have"
        case .strength: return "Who does the heavy lifting"
        case .year: return "From this birthday to the next"
        case .now: return "What is passing over you"
        case .checks: return "What people worry about"
        case .birthday: return "The sky that morning"
        case .relations: return "Friends, rivals and neutrals"
        case .lalKitab: return "The red book's view"
        default: return "Your digits, days and stones"
        }
    }
}

/// A picture on its own colour, with its name beneath.
private struct ChapterCard: View {
    let chapter: ReportChapter
    let analysis: ChartAnalysis
    let now: Date
    let award: Award?
    @State private var over = false
    @Environment(\.chartStyle) private var style
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var ground: Color {
        switch chapter {
        case .anatomy: return Color(red: 0.20, green: 0.19, blue: 0.48)
        case .life: return Color(red: 0.13, green: 0.13, blue: 0.16)
        case .planets: return Color(red: 0.07, green: 0.20, blue: 0.36)
        case .houses: return Color(red: 0.10, green: 0.10, blue: 0.12)
        case .combinations: return Color(red: 0.36, green: 0.13, blue: 0.30)
        case .strength: return Color(red: 0.36, green: 0.20, blue: 0.05)
        case .year: return Color(red: 0.42, green: 0.16, blue: 0.06)
        case .now: return Color(red: 0.28, green: 0.24, blue: 0.14)
        case .checks: return Color(red: 0.40, green: 0.10, blue: 0.10)
        case .birthday: return Color(red: 0.11, green: 0.16, blue: 0.30)
        case .relations: return Color(red: 0.05, green: 0.28, blue: 0.26)
        case .lalKitab: return Color(red: 0.55, green: 0.08, blue: 0.10)
        default: return Color(red: 0.10, green: 0.26, blue: 0.16)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack { ground; picture.scaleEffect(over && !reduceMotion ? 1.05 : 1).animation(.spring(response: 0.4, dampingFraction: 1), value: over) }
                .frame(width: 216, height: 216).clipped()
            VStack(alignment: .leading, spacing: 3) {
                Text(chapter.title).font(.system(size: 15, weight: .semibold)).foregroundStyle(Ink.words).lineLimit(1).minimumScaleFactor(0.8)
                Text(chapter.hook).font(.system(size: 13)).foregroundStyle(Ink.soft).lineLimit(1).minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 16).frame(width: 216, height: 66, alignment: .leading).background(Color(white: 0.13))
        }
        .clipShape(.rect(cornerRadius: 24, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(.white.opacity(0.10), lineWidth: 1) }
        .contentShape(Rectangle()).onHover { over = $0 }.accessibilityElement(children: .ignore).accessibilityLabel("\(chapter.title). \(chapter.hook)")
    }

    private func chart(_ style: ChartStyle, _ side: CGFloat) -> some View {
        KundliChart(style: style, first: analysis.first, hasLagna: !analysis.countsFromMoon, places: analysis.placements.map { ($0.graha, $0.sign) }).frame(width: side, height: side)
    }

    @ViewBuilder private var picture: some View {
        Group {
            switch chapter {
            case .anatomy:
                // Three plates of one chart, coming apart.
                ZStack { ForEach([2, 1, 0], id: \.self) { i in chart(style, 112).padding(6).background(ground, in: .rect(cornerRadius: 10)).rotationEffect(.degrees(45)).scaleEffect(x: 1.05, y: 0.56).offset(y: CGFloat(i) * 46 - 46).opacity(1 - Double(i) * 0.28) } }
            case .life: LifeRing(periods: analysis.periods, now: now).frame(width: 178, height: 178)
            case .planets: ZStack { SmallSphere(graha: .jupiter, size: 170).offset(x: 46, y: 44); SmallSphere(graha: .venus, size: 62).offset(x: -58, y: -48); SmallSphere(graha: .mars, size: 34).offset(x: 6, y: -74) }
            case .houses: PetalWheel(houses: analysis.houses, picked: .constant(nil)).frame(width: 190, height: 190)
            case .combinations: ZStack { SmallSphere(graha: .moon, size: 118).offset(x: -34, y: 14); SmallSphere(graha: .jupiter, size: 84).offset(x: 52, y: -28) }
            case .strength:
                HStack(alignment: .bottom, spacing: 9) {
                    ForEach(analysis.placements.prefix(7)) { one in
                        VStack(spacing: 6) { SmallSphere(graha: one.graha, size: 18).frame(width: 18); Capsule().fill(one.graha.glow).frame(width: 14, height: 40 + CGFloat(one.dignity.lift) * 90) }
                    }
                }
            case .year: SmallSphere(graha: .sun, size: 210).offset(y: 78)
            case .now: SmallSphere(graha: .saturn, size: 118)
            case .checks: SmallSphere(graha: .mars, size: 236).offset(x: 56, y: 60)
            case .birthday: if let award { SmallMedal(award: award, size: 176) } else { SmallSphere(graha: .moon, size: 160) }
            case .relations: HStack(spacing: -8) { SmallSphere(graha: .sun, size: 84); SmallSphere(graha: .saturn, size: 76) }
            case .lalKitab: chart(.north, 146)
            default: Text("\(analysis.chart.details.birthNumber)").font(.system(size: 170, weight: .bold, design: .rounded)).foregroundStyle(.green)
            }
        }
        .allowsHitTesting(false)
    }
}

private extension Dignity {
    var lift: Double { [.exalted: 1, .moolatrikona: 0.86, .own: 0.78, .friend: 0.6, .neutral: 0.45, .enemy: 0.28, .debilitated: 0.12][self]! }
}

struct AccuracyPane: View {
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 26) {
            VStack(alignment: .leading, spacing: 4) { Text("7 seconds").font(.system(size: 28, weight: .bold)).tracking(-0.5); Text("largest gap from NASA JPL").font(.system(size: 13)).foregroundStyle(Ink.soft) }
            VStack(alignment: .leading, spacing: 4) { Text("21 of 21").font(.system(size: 28, weight: .bold)).tracking(-0.5); Text("almanac days matched").font(.system(size: 13)).foregroundStyle(Ink.soft) }
            Spacer(minLength: 0)
        }
        .monospacedDigit().lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(Ink.words).pane(presses: true).accessibilityElement(children: .combine)
    }
}
