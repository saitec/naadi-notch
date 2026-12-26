//
//  ReportView.swift
//  NaadiUI
//
//  The in-depth report, in its own window: one long scroll. It opens on the Moon
//  you were born under, which shrinks back until the whole sky of that minute is
//  around it. Then the chart, chapter by chapter. Every passage names its book.
//

import NaadiKit
import SwiftUI

public enum ReportChapter: Int, CaseIterable, Identifiable, Sendable {
    case opening, anatomy, you, chart, birthday, planets, strength, relations, houses, combinations, checks, life, year, now, lalKitab, numbers, sources
    public var id: Int { rawValue }

    var title: String {
        ["The opening", "Your chart, taken apart", "You in three", "Your chart", "The day you were born", "Nine planets", "Strength", "Who likes whom", "Twelve houses", "Combinations", "Three famous checks", "A whole life",
         "This birthday year", "The sky now", "Lal Kitab", "Numbers and stones", "Sources"][rawValue]
    }
    var icon: String {
        ["moon.fill", "square.3.layers.3d.down.right", "person.fill", "square.grid.3x3.square", "calendar", "circle.hexagongrid.fill", "chart.bar.fill", "point.3.connected.trianglepath.dotted", "chart.pie.fill", "link", "checklist", "timeline.selection",
         "birthday.cake.fill", "moon.stars.fill", "book.closed.fill", "number", "books.vertical.fill"][rawValue]
    }
}

public struct ReportView: View {
    @ObservedObject var store: NaadiStore
    let openSetup: () -> Void
    /// Pictures only: one chapter by itself, and how far through the opening to stand.
    private let only: ReportChapter?
    private let stage: Double?
    @State private var depth: Depth?
    @State private var here = ReportChapter.opening

    public init(store: NaadiStore = .shared, only: ReportChapter? = nil, stage: Double? = nil, depth: Depth? = nil, openSetup: @escaping () -> Void = {}) {
        (self.store, self.only, self.stage, self.openSetup) = (store, only, stage, openSetup)
        _depth = State(initialValue: depth)
    }

    public var body: some View {
        ZStack {
            Ink.page.ignoresSafeArea()
            if let reading = store.reading {
                let analysis = store.analysis ?? ChartAnalysis(reading.chart)
                if let only { chapter(only, reading, analysis, 920).fixedSize(horizontal: false, vertical: only != .opening && only != .anatomy) } else { scroll(reading, analysis) }
            } else {
                VStack(spacing: 20) {
                    Sphere(elongation: 70).frame(width: 240, height: 240)
                    Text("Tell me when you were born first.").font(.system(size: 24, weight: .bold))
                    Button("Begin", action: openSetup).buttonStyle(BigButton())
                }
            }
        }
        .foregroundStyle(Ink.words)
        .naadi(store)
        .tint(Ink.accent)
        .preferredColorScheme(.dark)
        .task(id: store.birth) {
            guard only == nil, let chart = store.reading?.chart else { return }
            let ayanamsa = store.ayanamsa, now = store.now
            depth = await Task.detached(priority: .userInitiated) { try? Depth(ChartAnalysis(chart), now: now, ayanamsa: ayanamsa) }.value
        }
    }

    private func scroll(_ reading: DayReading, _ analysis: ChartAnalysis) -> some View {
        GeometryReader { geo in
            ScrollViewReader { reader in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(ReportChapter.allCases) { one in
                            chapter(one, reading, analysis, geo.size.height).id(one)
                                .onGeometryChange(for: Bool.self) { proxy in
                                    let frame = proxy.frame(in: .scrollView), line = (proxy.bounds(of: .scrollView)?.height ?? 800) * 0.4
                                    return frame.minY <= line && frame.maxY > line
                                } action: { if $0 { here = one } }
                        }
                    }
                }
                .scrollIndicators(.never)
                .task(id: store.chapter) {
                    guard let next = store.chapter else { return }
                    // Chapters not drawn yet are only guessed at, so it is asked again once they are.
                    for wait in [0.1, 0.4, 0.6] {
                        try? await Task.sleep(for: .seconds(wait))
                        guard !Task.isCancelled else { return }
                        reader.scrollTo(next, anchor: .top)
                    }
                    store.chapter = nil
                }
                .overlay(alignment: .bottom) {
                    Guide(here: here) { next in
                        withAnimation(.smooth(duration: 0.7)) { reader.scrollTo(next, anchor: .top) }
                        // Chapters not drawn yet are only guessed at, so settle once they are.
                        Task { try? await Task.sleep(for: .seconds(0.8)); withAnimation(.smooth(duration: 0.3)) { reader.scrollTo(next, anchor: .top) } }
                    }
                    .padding(.bottom, 20)
                }
            }
        }
        .ignoresSafeArea()
    }

    @ViewBuilder private func chapter(_ one: ReportChapter, _ reading: DayReading, _ analysis: ChartAnalysis, _ height: CGFloat) -> some View {
        if one == .opening { Opening(analysis: analysis, height: height, fixed: stage) }
        else if one == .anatomy {
            if let depth { AnatomyChapter(analysis: analysis, depth: depth, now: store.now, height: height, fixed: stage) } else { ProgressView().frame(maxWidth: .infinity, minHeight: height) }
        } else {
            Group {
                switch one {
                case .opening, .anatomy: EmptyView()
                case .you: YouChapter(analysis: analysis)
                case .chart: ChartChapter(analysis: analysis)
                case .birthday: BirthdayChapter(chart: reading.chart, ayanamsa: store.ayanamsa)
                case .planets: PlanetsChapter(analysis: analysis, depth: depth)
                case .houses: HousesChapter(analysis: analysis, depth: depth)
                case .combinations: CombinationsChapter(analysis: analysis)
                case .lalKitab: LalKitabChapter(analysis: analysis)
                case .sources: SourcesChapter()
                case .strength, .relations, .checks, .life, .year, .now, .numbers:
                    if let depth {
                        switch one {
                        case .strength: StrengthChapter(analysis: analysis, depth: depth)
                        case .relations: RelationsChapter(analysis: analysis, depth: depth)
                        case .checks: ChecksChapter(analysis: analysis, depth: depth, now: store.now)
                        case .life: LifeChapter(analysis: analysis, now: store.now)
                        case .year: YearChapter(analysis: analysis, depth: depth, now: store.now)
                        case .now: NowChapter(reading: reading, depth: depth, now: store.now)
                        default: NumbersChapter(analysis: analysis, depth: depth)
                        }
                    } else { ProgressView().frame(maxWidth: .infinity, minHeight: 500) }
                }
            }
            .frame(maxWidth: 860).padding(.horizontal, 44).padding(.vertical, 84).frame(maxWidth: .infinity)
        }
    }
}

/// Where you are in the scroll, and a way to anywhere else. The one piece of glass on the page.
private struct Guide: View {
    let here: ReportChapter
    let go: (ReportChapter) -> Void

    var body: some View {
        HStack(spacing: 4) {
            step("chevron.up", -1)
            Menu {
                ForEach(ReportChapter.allCases) { one in Button { go(one) } label: { Label(one.title, systemImage: one.icon) } }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: here.icon).frame(width: 20)
                    Text(here.title).contentTransition(.opacity)
                }
                .font(.system(size: 14, weight: .semibold)).frame(width: 190, height: 36).contentShape(Rectangle())
            }
            .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).accessibilityLabel("Chapters, now at \(here.title)")
            step("chevron.down", 1)
        }
        .padding(4).glass(Capsule(), interactive: true)
        .overlay(alignment: .bottom) {
            Capsule().fill(.white.opacity(0.85)).frame(width: 160 * CGFloat(here.rawValue) / CGFloat(ReportChapter.allCases.count - 1), height: 2).frame(width: 160, alignment: .leading).padding(.bottom, 5)
        }
        .animation(.smooth(duration: 0.3), value: here)
    }

    private func step(_ icon: String, _ by: Int) -> some View {
        let next = ReportChapter(rawValue: here.rawValue + by)
        return Button { if let next { go(next) } } label: { Image(systemName: icon).font(.system(size: 13, weight: .bold)).frame(width: 36, height: 36).contentShape(Circle()) }
            .buttonStyle(.plain).disabled(next == nil).opacity(next == nil ? 0.3 : 1).keyboardShortcut(by > 0 ? .rightArrow : .leftArrow, modifiers: [])
            .accessibilityLabel(by > 0 ? "Next chapter" : "Chapter before")
    }
}

// MARK: - The opening

/// Two screens of scrolling, one picture. First the Moon alone; then it draws
/// back and the planets swing out to where they stood that minute.
private struct Opening: View {
    let analysis: ChartAnalysis
    let height: CGFloat
    let fixed: Double?
    @State private var scrolled = 0.0
    @Environment(\.tradition) private var words
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func between(_ a: Double, _ b: Double) -> Double {
        let x = min(max(((fixed ?? scrolled) - a) / (b - a), 0), 1)
        return x * x * (3 - 2 * x)
    }

    var body: some View {
        let chart = analysis.chart, still = reduceMotion && fixed == nil, run = height * 1.25
        scene(chart)
            .frame(maxWidth: .infinity).frame(height: height).clipped()
            .visualEffect { view, proxy in view.offset(y: fixed != nil || still ? 0 : min(max(-proxy.frame(in: .scrollView).minY, 0), run)) }
            .frame(height: fixed != nil || still ? height : height + run, alignment: .top)
            .onGeometryChange(for: Double.self) { min(max(-$0.frame(in: .scrollView).minY / run, 0), 1) } action: { scrolled = $0 }
            .onAppear { if still { scrolled = 1 } }
    }

    private func scene(_ chart: BirthChart) -> some View {
        let back = between(0, 0.5), out = between(0.10, 0.80), home = between(0.42, 0.84), done = between(0.78, 0.96), left = 1 - between(0.02, 0.22)
        let moon = height * 0.62, ring = height * 0.70, start = chart.ascendant ?? Double(chart.moonSign * 30)
        let gap = (chart.longitudes[.moon]! - chart.longitudes[.sun]! + 360).truncatingRemainder(dividingBy: 360)
        // The Moon shrinks where it is, then goes to its own place among the others.
        let own = spot(.moon, chart.longitudes, start, ring), small = ring * 0.072 / (moon * 0.8), middling = 0.34
        let size: CGFloat = (1 - (1 - middling) * back) * (1 - home) + small * home, wheelSize: CGFloat = 1.5 - 0.5 * out, below: CGFloat = own.y + ring * 0.052
        return ZStack {
            // The wheel stands a little above the middle, clear of the words under it.
            ZStack {
                wheel(ring).opacity(out).scaleEffect(wheelSize)
                VStack(spacing: 5) { Circle().fill(.white).frame(width: 7, height: 7); Text("You").font(.system(size: 13, weight: .semibold)) }.offset(y: 11).opacity(home)
                ForEach(Graha.allCases.filter { $0 != .moon }, id: \.self) { planet($0, chart.longitudes, start, ring, out) }
                Text("Moon").font(.system(size: 11, weight: .medium)).foregroundStyle(Ink.soft).offset(x: own.x, y: below).opacity(done)
                Sphere(elongation: gap, arrives: true).frame(width: moon, height: moon)
                    .scaleEffect(size).offset(x: own.x * home, y: own.y * home)
            }
            .offset(y: -height * 0.07)
            VStack(spacing: 8) {
                Text(chart.details.name.isEmpty ? "The Moon you were born under." : "\(chart.details.name), this was your Moon.").font(.system(size: 44, weight: .bold)).tracking(-0.8)
                Text(birthLine(chart.details)).font(.system(size: 18, weight: .medium)).foregroundStyle(Ink.soft)
                Image(systemName: "chevron.compact.down").font(.system(size: 30)).foregroundStyle(Ink.soft).symbolEffect(.pulse).padding(.top, 14)
            }
            .multilineTextAlignment(.center).opacity(left).blur(radius: (1 - left) * 8).offset(y: -(1 - left) * 50)
            .frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, height * 0.09)
            VStack(spacing: 8) {
                Text("And this was the sky around it.").font(.system(size: 34, weight: .bold)).tracking(-0.6)
                Text([chart.lagnaSign.map { "\(words.signLatin($0)) rising" }, "Moon in \(words.signLatin(chart.moonSign))", "\(words.starLatin(chart.nakshatra)) star"].compactMap { $0 }.joined(separator: "   ·   "))
                    .font(.system(size: 17, weight: .medium)).foregroundStyle(Ink.soft)
            }
            .opacity(done).offset(y: (1 - done) * 26).frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, height * 0.115)
        }
    }

    /// Where a planet comes to rest, from the middle of the ring.
    private func spot(_ graha: Graha, _ longitudes: [Graha: Double], _ start: Double, _ ring: CGFloat, turn: Double = 0) -> CGPoint {
        let p = SkyRing.point(longitudes[graha]! - turn, start), r = ring * (0.405 - CGFloat(SkyRing.steps(longitudes, 15)[graha]!) * 0.098)
        return CGPoint(x: p.x * r, y: p.y * r)
    }

    private func planet(_ graha: Graha, _ longitudes: [Graha: Double], _ start: Double, _ ring: CGFloat, _ out: Double) -> some View {
        // Each leaves a moment after the one before, on a curve that unwinds as it goes.
        let own = min(max(out * 1.45 - Double(graha.rawValue) * 0.055, 0), 1), p = spot(graha, longitudes, start, ring, turn: (1 - own) * 130), r = pow(own, 0.7)
        return ZStack {
            SmallSphere(graha: graha, size: ring * 0.072)
            Text(graha.english).font(.system(size: 11, weight: .medium)).foregroundStyle(Ink.soft).fixedSize().offset(y: ring * 0.052).opacity(max(0, own * 4 - 3))
        }
        .offset(x: p.x * r, y: p.y * r).opacity(min(own * 5, 1))
    }

    private func wheel(_ ring: CGFloat) -> some View {
        let start = analysis.chart.ascendant ?? Double(analysis.chart.moonSign * 30)
        return ZStack {
            Circle().stroke(.white.opacity(0.34), lineWidth: 1).frame(width: ring * 0.92, height: ring * 0.92)
            ForEach(0..<27, id: \.self) { i in
                let p = SkyRing.point((Double(i) + 0.5) * 360 / 27, start), own = i == analysis.chart.nakshatra
                Circle().fill(own ? Color.white : .white.opacity(0.5)).frame(width: own ? 8 : 3).bloom(.white, own ? 8 : 0, own ? 1 : 0).offset(x: p.x * ring * 0.46, y: p.y * ring * 0.46)
            }
            ForEach(0..<12, id: \.self) { sign in
                let p = SkyRing.point(Double(sign) * 30 + 15, start)
                Text(Names.signsEnglish[sign]).font(.system(size: 12, weight: .semibold)).foregroundStyle(sign == analysis.chart.lagnaSign ? Ink.words : Ink.soft).fixedSize().offset(x: p.x * ring * 0.535, y: p.y * ring * 0.505)
            }
        }
    }

    private func birthLine(_ birth: BirthDetails) -> String {
        let day = Calendar(identifier: .gregorian).date(from: DateComponents(year: birth.year, month: birth.month, day: birth.day, hour: birth.hour, minute: birth.minute)) ?? Date()
        return day.formatted(date: .long, time: birth.timeKnown ? .shortened : .omitted) + ", " + birth.place.name
    }
}

// MARK: - Shared pieces

/// Gives a little under the finger.
struct Press: ButtonStyle {
    @State private var over = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.brightness(over ? 0.04 : 0).scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 1), value: configuration.isPressed).animation(.easeOut(duration: 0.12), value: over).onHover { over = $0 }
    }
}

/// A chapter opens with what it found, said plainly, then what you are looking at.
struct Heading: View {
    let title: String
    let line: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.system(size: 46, weight: .bold)).tracking(-1).fixedSize(horizontal: false, vertical: true)
            Text(line).font(.system(size: 19)).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true).frame(maxWidth: 620, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 40)
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader).rises()
    }
}

/// A passage: the words, then the book and verse in small.
struct PassageView: View {
    let label: String
    var icon: String?
    var graha: Graha?
    var colour = Ink.words
    var bare = false
    let passage: Passage?

    var body: some View {
        if let passage {
            let content = VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 9) {
                    if let graha { SmallSphere(graha: graha, size: 22) } else if let icon { Image(systemName: icon).font(.system(size: 14, weight: .semibold)).foregroundStyle(colour) }
                    Text(label).font(.system(size: 14, weight: .semibold)).foregroundStyle(colour)
                }
                Text(passage.text).font(.system(size: 18)).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
                if let remedy = passage.remedy {
                    Label(remedy, systemImage: "leaf.fill").font(.system(size: 15)).foregroundStyle(Ink.good).fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 6) {
                    Text(passage.source)
                    if !passage.isChecked { Text("· not checked on the page").help("Written from general knowledge of the book. The page itself wasn't opened.") }
                    if passage.isTrimmed { Text("· part left out").help("The verse also speaks of death, illness, caste or someone's character. Those lines are left out of this app.") }
                }
                .font(.system(size: 12, weight: .medium)).foregroundStyle(Ink.soft)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if bare { content } else { content.panel(22) }
        }
    }
}

struct Fact: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.system(size: 13, weight: .medium)).foregroundStyle(Ink.soft)
            Text(value).font(.system(size: 18, weight: .semibold)).lineLimit(2).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct Row3<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View { HStack(alignment: .top, spacing: 18) { content }.panel(22) }
}

struct Section2: View {
    let title: String
    var line: String?
    init(_ title: String, _ line: String? = nil) { (self.title, self.line) = (title, line) }
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.system(size: 26, weight: .bold)).tracking(-0.4).accessibilityAddTraits(.isHeader)
            if let line { Text(line).font(.system(size: 16)).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true) }
        }
        .padding(.top, 52).padding(.bottom, 20).frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The one line under a drawing that says where it comes from.
struct Small: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).font(.system(size: 13)).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 14) }
}

extension Int {
    var ordinal: String {
        let tens = self % 100, ones = self % 10
        return "\(self)" + ((11...13).contains(tens) ? "th" : ones == 1 ? "st" : ones == 2 ? "nd" : ones == 3 ? "rd" : "th")
    }
}
