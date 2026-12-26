//
//  ReportView.swift
//  NaadiUI
//
//  The in-depth report, in its own window. Two dials on the cover, twelve houses
//  and the life periods, then ten steps that go through the whole chart one page
//  at a time. Every passage names its book and verse.
//

import NaadiKit
import SwiftUI

public enum ReportPage: Hashable, Sendable {
    case cover, house(Int), step(Step)

    public enum Step: Int, CaseIterable, Identifiable, Sendable {
        case chart, birthday, you, planets, houses, combinations, life, now, lalKitab, sources
        public var id: Int { rawValue }

        var title: String {
            ["Your chart", "The panchangam", "Rising sign, Moon and star", "Nine planets", "Twelve houses", "Combinations", "Life periods", "The sky now", "Lal Kitab", "Sources"][rawValue]
        }
        var line: String {
            ["The same sky, drawn the southern and the northern way.", "The day you were born, and today, in the Tamil and the Hindi calendar.", "The three things people ask for first.", "Where each one sits, and how strong it is there.",
             "Twelve parts of a life, and what holds each one up.", "Named patterns that are really in your chart.", "Which planet has the floor, and when.", "Where the slow planets are today, counted from your Moon.",
             "The red book reads the same chart its own way.", "Every book used, what was left out, and where they disagree."][rawValue]
        }
        var icon: String {
            ["square.grid.3x3.square", "calendar", "sunrise.fill", "circle.hexagongrid.fill", "chart.pie.fill", "link", "timeline.selection", "moon.stars.fill", "book.closed.fill", "books.vertical.fill"][rawValue]
        }
        func word(_ tradition: Tradition) -> String {
            (tradition == .tamil ? ["ராசி", "பஞ்சாங்கம்", "லக்னம்", "நவகிரகம்", "பாவம்", "யோகம்", "தசை", "கோசாரம்", "லால் கிதாப்", "நூல்கள்"]
                : ["कुंडली", "पंचांग", "लग्न", "नवग्रह", "भाव", "योग", "दशा", "गोचर", "लाल किताब", "ग्रन्थ"])[rawValue]
        }
    }
}

public struct ReportView: View {
    @ObservedObject var store: NaadiStore
    @State private var page: ReportPage
    @State private var forward = true
    @State private var life = false
    @State private var looking = Graha.moon
    let openSetup: () -> Void

    public init(store: NaadiStore = .shared, page: ReportPage = .cover, openSetup: @escaping () -> Void = {}) {
        (self.store, self.openSetup) = (store, openSetup)
        _page = State(initialValue: page)
    }

    public var body: some View {
        ZStack {
            background.ignoresSafeArea().animation(.smooth(duration: 0.5), value: page)
            if let reading = store.reading {
                let analysis = store.analysis ?? ChartAnalysis(reading.chart)
                ScrollView {
                    content(reading, analysis)
                        .frame(maxWidth: 780).padding(.horizontal, 44).padding(.top, 104).padding(.bottom, 60)
                        .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.never)
                .id(page)
                .transition(.asymmetric(insertion: .offset(x: forward ? 90 : -90).combined(with: .opacity), removal: .opacity))
                bar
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
    }

    private var background: Color {
        if case .house(let n) = page { return House.hue(n, saturation: 0.42, brightness: 0.125) }
        return Ink.page
    }

    private func go(_ next: ReportPage) {
        forward = order(next) >= order(page)
        withAnimation(.smooth(duration: 0.42)) { page = next }
    }
    private func order(_ page: ReportPage) -> Double {
        switch page {
        case .cover: return -1
        case .step(let step): return Double(step.rawValue)
        case .house(let n): return 4 + Double(n) / 100
        }
    }

    // MARK: Bar

    private var bar: some View {
        VStack {
            HStack {
                if page != .cover {
                    Button { if case .house = page { go(.step(.houses)) } else { go(.cover) } } label: {
                        Image(systemName: "chevron.left").font(.system(size: 15, weight: .semibold)).frame(width: 38, height: 38).background(Ink.card, in: Circle()).glass(Circle()).contentShape(Circle())
                    }
                    .buttonStyle(.plain).keyboardShortcut(.cancelAction).accessibilityLabel("Back")
                }
                Spacer()
                Picker("Script", selection: Binding(get: { store.tradition }, set: { one in withAnimation(.smooth) { store.use(one) } })) {
                    ForEach(Tradition.allCases) { Text($0.native).tag($0) }
                }
                .pickerStyle(.segmented).labelsHidden().fixedSize().controlSize(.large)
            }
            .overlay { if case .step(let step) = page { ticks(step) } }
            Spacer()
        }
        .padding(.horizontal, 28).padding(.top, 38).ignoresSafeArea()
    }

    private func ticks(_ step: ReportPage.Step) -> some View {
        HStack(spacing: 4) {
            ForEach(ReportPage.Step.allCases) { one in
                Button { go(.step(one)) } label: {
                    Capsule().fill(one == step ? Ink.accent : .white.opacity(one.rawValue < step.rawValue ? 0.42 : 0.16)).frame(width: one == step ? 24 : 9, height: 5)
                        .padding(.vertical, 10).contentShape(Rectangle())
                }
                .buttonStyle(.plain).help(one.title)
            }
        }
        .accessibilityLabel("Step \(step.rawValue + 1) of \(ReportPage.Step.allCases.count)")
    }

    // MARK: Pages

    @ViewBuilder private func content(_ reading: DayReading, _ analysis: ChartAnalysis) -> some View {
        switch page {
        case .cover: cover(reading, analysis)
        case .house(let n): HousePage(analysis: analysis, house: analysis.houses[n - 1], pick: { go(.house($0)) }, look: { looking = $0; go(.step(.planets)) })
        case .step(let step):
            VStack(alignment: .leading, spacing: 0) {
                if step != .houses, step != .life { heading(step) }
                switch step {
                case .chart: ChartStep(analysis: analysis)
                case .birthday: BirthdayStep(chart: reading.chart, ayanamsa: store.ayanamsa, today: reading.panchang, now: store.now)
                case .you: YouStep(analysis: analysis)
                case .planets: PlanetsStep(analysis: analysis, reading: reading, looking: $looking)
                case .houses: housesStep(analysis)
                case .combinations: CombinationsStep(analysis: analysis)
                case .life: LifeStep(chart: reading.chart, periods: analysis.periods, now: store.now)
                case .now: NowStep(reading: reading)
                case .lalKitab: LalKitabStep(analysis: analysis)
                case .sources: SourcesStep()
                }
                next(step)
            }
        }
    }

    private func heading(_ step: ReportPage.Step) -> some View {
        Heading(word: step.word(store.tradition), title: step.title, line: step.line)
    }

    private func cover(_ reading: DayReading, _ analysis: ChartAnalysis) -> some View {
        let best = analysis.houses.max { $0.fill < $1.fill }!, care = analysis.houses.filter { $0.level == .care }.count
        let here = analysis.periods.first { $0.window.contains(store.now) } ?? analysis.periods[0]
        return VStack(spacing: 0) {
            HStack(spacing: 14) {
                dial("chart.pie.fill", "Twelve houses", "\(analysis.houses.filter { $0.level.rawValue >= 2 }.count) well placed", picked: !life) { life = false }
                dial("timeline.selection", "Life period", here.lord.english, picked: life) { life = true }
            }
            .padding(.bottom, 30)
            ZStack {
                if life { LifeRing(periods: analysis.periods, now: store.now).transition(.scale(scale: 0.9).combined(with: .opacity)) } else {
                    PetalWheel(houses: analysis.houses, picked: Binding(get: { nil }, set: { if let n = $0 { go(.house(n)) } })).transition(.scale(scale: 0.9).combined(with: .opacity))
                }
            }
            .frame(height: 430)
            VStack(alignment: .leading, spacing: 10) {
                Text(life ? "\(here.lord.english) has the floor until \(here.window.end.formatted(.dateTime.year()))." : "\(best.name.title) is your best supported house.")
                    .font(.system(size: 34, weight: .bold)).fixedSize(horizontal: false, vertical: true)
                Text(life ? "It runs from age \(Int(here.ageFrom)) to \(Int(here.ageTo)). Nine planets take turns, 120 years in all." : care == 0 ? "None of the twelve is badly held. Tap a petal to open it." : "\(care) of the twelve \(care == 1 ? "asks" : "ask") for care. Tap a petal to open it.")
                    .font(.system(size: 17)).foregroundStyle(Ink.soft)
                if !life {
                    HStack(spacing: 3) {
                        ForEach(analysis.houses.sorted { $0.fill > $1.fill }) { Capsule().fill($0.colour).frame(width: nil, height: 7).frame(maxWidth: .infinity).opacity(0.35 + 0.65 * $0.fill) }
                    }
                    .padding(.top, 8).accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 34)

            Text("Step by step").font(.system(size: 22, weight: .bold)).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 56).padding(.bottom, 16)
            VStack(spacing: 10) {
                ForEach(ReportPage.Step.allCases) { step in
                    Button { go(.step(step)) } label: {
                        HStack(spacing: 18) {
                            Text("\(step.rawValue + 1)").font(.system(size: 15, weight: .semibold)).foregroundStyle(Ink.soft).monospacedDigit().frame(width: 22, alignment: .trailing)
                            Image(systemName: step.icon).font(.system(size: 19, weight: .medium)).frame(width: 30)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(step.title).font(.system(size: 17, weight: .semibold))
                                Text(step.line).font(.system(size: 14)).foregroundStyle(Ink.soft)
                            }
                            Spacer(minLength: 12)
                            Text(step.word(store.tradition)).font(.system(size: 16, weight: .medium)).foregroundStyle(Ink.soft)
                            Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(Ink.line)
                        }
                        .padding(.horizontal, 20).frame(minHeight: 74)
                        .background(Ink.wash, in: .rect(cornerRadius: 22, style: .continuous)).contentShape(.rect(cornerRadius: 22))
                    }
                    .buttonStyle(Press())
                }
            }
            Text("The positions are astronomy. The meanings are tradition, kept here with their sources, and there is no scientific evidence that they predict a life.")
                .font(.system(size: 13)).foregroundStyle(Ink.soft).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 34)
        }
    }

    private func dial(_ icon: String, _ label: String, _ value: String, picked: Bool, _ act: @escaping () -> Void) -> some View {
        Button { withAnimation(.smooth(duration: 0.5)) { act() } } label: {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.system(size: 21, weight: .medium)).frame(width: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text(label).font(.system(size: 13, weight: .medium)).foregroundStyle(Ink.soft)
                    Text(value).font(.system(size: 19, weight: .bold))
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20).frame(height: 78)
            .background(.white.opacity(picked ? 0.13 : 0.05), in: .rect(cornerRadius: 24, style: .continuous))
            .contentShape(.rect(cornerRadius: 24))
        }
        .buttonStyle(Press()).accessibilityAddTraits(picked ? .isSelected : [])
    }

    private func housesStep(_ analysis: ChartAnalysis) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            PetalWheel(houses: analysis.houses, picked: Binding(get: { nil }, set: { if let n = $0 { go(.house(n)) } })).frame(height: 380).padding(.bottom, 30)
            heading(.houses)
            VStack(spacing: 10) {
                ForEach(analysis.houses) { house in
                    Button { go(.house(house.number)) } label: {
                        HStack(spacing: 16) {
                            Image(systemName: house.name.icon).font(.system(size: 17, weight: .semibold)).foregroundStyle(.black.opacity(0.78)).frame(width: 40, height: 40).background(house.colour, in: Circle())
                            VStack(alignment: .leading, spacing: 2) {
                                Text(house.name.title).font(.system(size: 17, weight: .semibold))
                                Text(house.name.covers).font(.system(size: 14)).foregroundStyle(Ink.soft)
                            }
                            Spacer(minLength: 12)
                            Text(house.level.label).font(.system(size: 14, weight: .semibold)).foregroundStyle(house.colour)
                        }
                        .padding(.horizontal, 18).frame(minHeight: 70).background(Ink.wash, in: .rect(cornerRadius: 22, style: .continuous)).contentShape(.rect(cornerRadius: 22))
                    }
                    .buttonStyle(Press())
                }
            }
        }
    }

    @ViewBuilder private func next(_ step: ReportPage.Step) -> some View {
        let following = ReportPage.Step(rawValue: step.rawValue + 1)
        Button { go(following.map { .step($0) } ?? .cover) } label: {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(following == nil ? "That is all of it" : "Next").font(.system(size: 14, weight: .medium)).foregroundStyle(Ink.soft)
                    Text(following?.title ?? "Back to the start").font(.system(size: 24, weight: .bold))
                }
                Spacer()
                Image(systemName: following == nil ? "arrow.uturn.left" : "arrow.right").font(.system(size: 20, weight: .semibold)).foregroundStyle(.black.opacity(0.85)).frame(width: 52, height: 52).background(Ink.accent, in: Circle()).bloom(Ink.accent, 8, 0.5)
            }
            .padding(24).background(Ink.wash, in: .rect(cornerRadius: 28, style: .continuous)).contentShape(.rect(cornerRadius: 28))
        }
        .buttonStyle(Press()).keyboardShortcut(.rightArrow, modifiers: []).padding(.top, 56)
    }
}

// MARK: - Shared pieces

/// Gives a little under the finger.
struct Press: ButtonStyle {
    @State private var over = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.brightness(over ? 0.04 : 0).scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed).animation(.easeOut(duration: 0.12), value: over).onHover { over = $0 }
    }
}

struct Heading: View {
    let word: String
    let title: String
    let line: String
    var colour = Ink.words

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Word(word, 84).foregroundStyle(colour).padding(.bottom, 2).accessibilityHidden(true)
            Text(title).font(.system(size: 34, weight: .bold)).fixedSize(horizontal: false, vertical: true)
            Text(line).font(.system(size: 17)).foregroundStyle(Ink.soft).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 34)
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }
}

/// A passage: the words, then the book and verse in small.
struct PassageView: View {
    let label: String
    var icon: String?
    var graha: Graha?
    var colour = Ink.accent
    let passage: Passage?

    var body: some View {
        if let passage {
            VStack(alignment: .leading, spacing: 10) {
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
            .frame(maxWidth: .infinity, alignment: .leading).padding(22)
            .background(Ink.wash, in: .rect(cornerRadius: 24, style: .continuous))
        }
    }
}

struct Fact: View {
    let label: String
    let value: String
    var word: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label).font(.system(size: 13, weight: .medium)).foregroundStyle(Ink.soft)
            if let word { Word(word, 34).frame(height: 38) }
            Text(value).font(.system(size: word == nil ? 19 : 15, weight: .semibold)).lineLimit(2).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct Row3<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        HStack(alignment: .top, spacing: 18) { content }.padding(22).background(Ink.wash, in: .rect(cornerRadius: 24, style: .continuous))
    }
}

struct Section2: View {
    let title: String
    init(_ title: String) { self.title = title }
    var body: some View { Text(title).font(.system(size: 22, weight: .bold)).padding(.top, 40).padding(.bottom, 14).frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader) }
}

extension Int {
    var ordinal: String {
        let tens = self % 100, ones = self % 10
        return "\(self)" + ((11...13).contains(tens) ? "th" : ones == 1 ? "st" : ones == 2 ? "nd" : ones == 3 ? "rd" : "th")
    }
}
